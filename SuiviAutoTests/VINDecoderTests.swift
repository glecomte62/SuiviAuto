import XCTest
@testable import SuiviAuto

/// Réponses réseau simulées (aucun appel réel pendant les tests).
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            guard let handler = Self.handler else { throw URLError(.resourceUnavailable) }
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}

final class VINDecoderTests: XCTestCase {
    var session: URLSession!
    override func setUp() {
        StubURLProtocol.handler = nil
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        session = URLSession(configuration: config)
    }
    override func tearDown() {
        StubURLProtocol.handler = nil
        session.invalidateAndCancel()
        session = nil
    }

    /// Extrait d'une réponse vPIC (VIN inventé).
    let sample = Data(#"{"Count":1,"Results":[{"Make":"RENAULT","Model":"","ModelYear":"2018","Manufacturer":"RENAULT S.A.","PlantCountry":"FRANCE","ErrorCode":"0"}]}"#.utf8)

    func testParseCleansEmptyValues() throws {
        let info = try VINInfo.parse(sample)
        XCTAssertEqual(info.make, "Renault")
        XCTAssertNil(info.model)
        XCTAssertEqual(info.modelYear, "2018")
        XCTAssertEqual(info.manufacturer, "RENAULT S.A.")
        XCTAssertEqual(info.plantCountry, "France")
        XCTAssertEqual(info.detectedValues.map(\.label), ["Marque", "Année", "Constructeur", "Pays de l'usine"])
    }

    func testParseNotApplicable() throws {
        let data = Data(#"{"Results":[{"Make":"Not Applicable","Model":null,"ModelYear":"0"}]}"#.utf8)
        XCTAssertTrue(try VINInfo.parse(data).isEmpty)
    }

    func testDecodeSendsOnlyTheVIN() async throws {
        StubURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.absoluteString,
                           "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/VF1AAAAA012345678?format=json")
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, self.sample)
        }
        let info = try await VINDecoder.decode("VF1AAAAA012345678", session: session)
        XCTAssertEqual(info.make, "Renault")
    }

    func testOfflineError() async {
        StubURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        do { _ = try await VINDecoder.decode("VF1AAAAA012345678", session: session); XCTFail() }
        catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .offline) }
    }

    func testServerErrorAndEmptyAnswer() async {
        StubURLProtocol.handler = { r in (HTTPURLResponse(url: r.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!, Data()) }
        do { _ = try await VINDecoder.decode("VF1AAAAA012345678", session: session); XCTFail() }
        catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .failed) }

        StubURLProtocol.handler = { r in
            (HTTPURLResponse(url: r.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(#"{"Results":[{"Make":""}]}"#.utf8))
        }
        do { _ = try await VINDecoder.decode("VF1AAAAA012345678", session: session); XCTFail() }
        catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .noInformation) }
    }

    func testTimeoutMapsToFailed() async {
        StubURLProtocol.handler = { _ in throw URLError(.timedOut) }
        do { _ = try await VINDecoder.decode("VF1AAAAA012345678", session: session); XCTFail() }
        catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .failed) }
    }

    func testInvalidVINIsRejectedWithoutRequest() async {
        StubURLProtocol.handler = { _ in XCTFail("aucune requête attendue"); throw URLError(.badURL) }
        for vin in ["", "ABC", "VF1AAAAAO12345678", "VF1AAAAA012345678/../x"] {
            do { _ = try await VINDecoder.decode(vin, session: session); XCTFail(vin) }
            catch { XCTAssertEqual(error as? VINDecoder.DecodeError, .invalid, vin) }
        }
        XCTAssertEqual(VINDecoder.DecodeError.invalid.errorDescription, "Ce numéro VIN n'est pas valide.")
    }
}

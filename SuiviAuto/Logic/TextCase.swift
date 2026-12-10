import Foundation

enum TextCase {
    /// « RENAULT » → « Renault » ; mots de 3 lettres ou moins et mots avec chiffres gardés en majuscules (GT, SW, C3, 308).
    static func title(_ raw: String) -> String {
        raw.split(whereSeparator: \.isWhitespace).map { word in
            word.split(separator: "-", omittingEmptySubsequences: false).map { part -> String in
                let p = String(part)
                if p.contains(where: \.isNumber) || p.count <= 3 { return p.uppercased() }
                return p.prefix(1).uppercased() + p.dropFirst().lowercased()
            }.joined(separator: "-")
        }.joined(separator: " ")
    }
}

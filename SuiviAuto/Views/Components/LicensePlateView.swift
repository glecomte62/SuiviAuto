import SwiftUI

/// Plaque d'immatriculation dessinée : France (bande bleue « F », noir) ou Belgique (bande bleue « B », rouge).
struct LicensePlateView: View {
    let plate: String
    let country: Country

    private var ink: Color { country == .be ? Color(red: 0.72, green: 0.04, blue: 0.06) : .black }
    private static let euroBlue = Color(red: 0.04, green: 0.25, blue: 0.66)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        HStack(spacing: 0) {
            VStack(spacing: 1) {
                Image(systemName: "star.circle").font(.system(size: 9, weight: .bold)).foregroundStyle(.yellow)
                Text(country == .be ? "B" : "F").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
            }
            .frame(width: 18)
            .frame(maxHeight: .infinity)
            .background(Self.euroBlue)
            Text(plate.uppercased())
                .font(.system(size: 17, weight: .bold, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(ink)
                .padding(.horizontal, 10).padding(.vertical, 4)
        }
        .fixedSize()
        .background(shape.fill(.white))
        .clipShape(shape)
        .overlay(shape.strokeBorder(ink, lineWidth: 2))
        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
        .textSelection(.enabled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Immatriculation \(plate)")
    }
}

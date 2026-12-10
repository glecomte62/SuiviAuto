import SwiftUI

/// Logo de marque ou d'assureur dans une pastille blanche en relief.
struct LogoImage: View {
    let asset: String
    var size: CGFloat = 24

    var body: some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .padding(size * 0.14)
            .frame(width: size, height: size)
            .background(Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 1.5, y: 1))
            .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
            .accessibilityHidden(true)
    }
}

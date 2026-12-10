import SwiftUI

/// Grand logo en relief (marque ou assureur). Sans logo : initiales sur fond `tint`, ou pictogramme si pas de nom.
struct LogoMedallion: View {
    enum Outline { case circle, rounded }

    let asset: String?
    let fallbackText: String
    var fallbackSymbol: String = "car.fill"
    let tint: Color
    let size: CGFloat
    var outline: Outline = .circle

    private var shape: AnyShape {
        outline == .circle ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }

    var body: some View {
        ZStack {
            if let asset {
                shape.fill(LinearGradient(colors: [.white, Color(white: 0.9)], startPoint: .top, endPoint: .bottom))
                Image(asset).resizable().scaledToFit().padding(size * 0.11)
            } else {
                shape.fill(tint.gradient)
                if fallbackText.isEmpty {
                    Image(systemName: fallbackSymbol).font(.system(size: size * 0.4)).foregroundStyle(.white)
                } else {
                    Text(fallbackText)
                        .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                }
            }
        }
        .frame(width: size, height: size)
        .overlay(shape.stroke(.black.opacity(0.1), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.28), radius: 4, y: 2)
        .accessibilityHidden(true)
    }
}

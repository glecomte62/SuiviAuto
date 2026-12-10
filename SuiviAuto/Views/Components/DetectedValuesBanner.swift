import SwiftUI

/// Encadré « Valeurs détectées » : rien n'est appliqué sans clic sur « Appliquer ».
struct DetectedValuesBanner: View {
    var title = "Valeurs détectées"
    /// nil pendant la lecture.
    let values: [DetectedValue]?
    /// Avertissements (ex. document d'une autre voiture), affichés en orange au-dessus des valeurs.
    var warnings: [String] = []
    var readingText = "Lecture du document…"
    /// Fichier illisible (distinct de « rien de reconnu »).
    var failureMessage: String? = nil
    /// Action supplémentaire facultative (ex. « Créer le garage “…” »).
    var extraActionTitle: String? = nil
    var onExtraAction: (() -> Void)? = nil
    let onApply: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "text.viewfinder")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 9).fill(Color.purple.gradient)
                    .shadow(color: .purple.opacity(0.4), radius: 3, y: 2))
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                if let failureMessage {
                    Label(failureMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                ForEach(warnings, id: \.self) {
                    Label($0, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                if failureMessage == nil {
                    if let values {
                        if values.isEmpty {
                            Text("Aucune information reconnue dans ce document").foregroundStyle(.secondary)
                        } else {
                            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 3) {
                                ForEach(values) { line($0.label, $0.value) }
                            }
                            .font(.callout)
                        }
                    } else {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(readingText).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                if values?.isEmpty == false {
                    Button("Appliquer", action: onApply).buttonStyle(.borderedProminent).tint(.purple)
                }
                if let extraActionTitle, let onExtraAction {
                    Button(extraActionTitle, action: onExtraAction)
                }
                Button("Ignorer", action: onDismiss)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.purple.opacity(0.1))
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.background))
                .shadow(color: .purple.opacity(0.25), radius: 6, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.purple.opacity(0.7), .purple.opacity(0.15)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
        )
    }

    private func line(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
            Text(value)
        }
    }
}

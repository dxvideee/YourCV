import SwiftUI

struct VistaBolla: View {
    let bolla: Bolla
    let azione: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(bolla.testo).font(.callout)
            if let a = bolla.azione {
                Button(a, action: azione)
                    .buttonStyle(.link)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.separator))
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
    }
}

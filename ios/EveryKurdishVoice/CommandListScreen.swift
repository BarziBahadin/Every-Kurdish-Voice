import SwiftUI

/// «هەموو فەرمانەکان پیشان بدە»: every fixed command, in the words that work.
struct CommandListScreen: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            CalmList {
                ForEach(VoiceCommandCatalog.all.map(\.title), id: \.self) { title in
                    Text.said(title, .title3).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                }
            }
            .calmList()
            .toolbar { Button { dismiss() } label: { Text(verbatim: "داخستن").kurdish(.body, arabic: true) } }
        }
        .environment(\.layoutDirection, .rightToLeft)  // the sentences are Sorani
    }
}

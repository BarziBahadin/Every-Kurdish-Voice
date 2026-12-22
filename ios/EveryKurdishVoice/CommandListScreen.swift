import SwiftUI

/// "What can I say?": the most useful commands first, then every command in groups that open with a tap,
/// in the words that work, in the language of the interface.
struct CommandListScreen: View {
    let goHome: () -> Void
    private let latin = KurdishText.interfaceIsKurmanji

    var body: some View {
        NavigationStack {
            CalmList {
                Section { commands(VoiceCommandCatalog.useful) }
                ForEach(VoiceCommandCatalog.groups, id: \.title) { group in
                    DisclosureGroup { commands(group.specs) } label: {
                        Text.said(latin ? group.kurmanji : group.title, .title3, .bold).frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                    }
                }
            }
            .calmList()
            .navigationTitle("What can I say?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { HomeToolbar(goHome: goHome) }
        }
    }

    private func commands(_ specs: [CommandSpec]) -> some View {
        ForEach(specs.map { $0.title(kurmanji: latin) }, id: \.self) { title in
            Text.said(title, .title3).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        }
    }
}

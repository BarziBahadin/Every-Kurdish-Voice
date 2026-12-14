import Contacts
import SwiftUI
import UIKit

/// A family member shown as a big round photo on the main screen.
struct FamilyMember: Identifiable {
    let id: String
    let person: Person
    let photo: UIImage?
}

/// Loads up to six family members from Contacts, only on this iPhone.
/// shortcut: contacts whose name or nickname is a family word (دایکم، باوکم، کوڕەکەم…), in the order of
/// `CallMatcher.relations`; if none, contacts that have a photo. Switch to the family roles linked at setup
/// once `claude/calling-420690` is merged. iOS gives apps no access to Phone favourites.
@MainActor
final class FamilyPhotos: ObservableObject {
    @Published private(set) var members: [FamilyMember] = []
    @Published private(set) var status = CNContactStore.authorizationStatus(for: .contacts)

    func load() async {
        status = CNContactStore.authorizationStatus(for: .contacts)
        var allowed = status == .authorized
        if #available(iOS 18, *) { allowed = allowed || status == .limited }
        guard allowed else { members = []; return }
        members = await Task.detached(priority: .utility) { Self.fetch() }.value
    }

    func askAccess() async {
        _ = try? await CNContactStore().requestAccess(for: .contacts)
        await load()
    }

    private nonisolated static func fetch() -> [FamilyMember] {
        let keys = [CNContactIdentifierKey, CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey,
                    CNContactPhoneNumbersKey, CNContactThumbnailImageDataKey] as [CNKeyDescriptor]
        var family: [(rank: Int, member: FamilyMember)] = []
        var withPhoto: [FamilyMember] = []
        try? CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
            guard let phone = contact.phoneNumbers.first?.value.stringValue else { return }
            let name = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
            // The nickname is usually the family word a helper typed, such as «دایکە»: show that.
            let label = contact.nickname.isEmpty ? name : contact.nickname
            guard !label.isEmpty else { return }
            let member = FamilyMember(id: contact.identifier, person: Person(name: label, phone: phone),
                                      photo: contact.thumbnailImageData.flatMap(UIImage.init(data:)))
            if let forms = CallMatcher.relation(in: [contact.nickname, name].joined(separator: " ")),
               let rank = CallMatcher.relations.firstIndex(of: forms) {
                family.append((rank, member))
            } else if member.photo != nil {
                withPhoto.append(member)
            }
        }
        let picked = family.isEmpty ? withPhoto : family.sorted { $0.rank < $1.rank }.map(\.member)
        return Array(picked.prefix(6))
    }
}

/// Big round contact photos. One tap asks «پەیوەندی بە … بکەم؟»; «بەڵێ» calls.
struct FamilyGrid: View {
    @ObservedObject var family: FamilyPhotos
    let call: (Person) -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var size = 96.0

    var body: some View {
        Group {
            if !family.members.isEmpty {
                VStack(spacing: 16) {
                    Text("Family")
                        .font(.title2.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: size + 16), spacing: 16)], spacing: 20) {
                        ForEach(family.members) { member in
                            Button { call(member.person) } label: { tile(member) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(verbatim: member.person.name))
                                .accessibilityHint(Text("Asks before calling"))
                        }
                    }
                }
            } else if family.status == .notDetermined {
                Button { Task { await family.askAccess() } } label: {
                    Label("Show family photos", systemImage: "person.2.circle")
                        .font(.title3)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding(.horizontal)
        .task { await family.load() }
    }

    private func tile(_ member: FamilyMember) -> some View {
        VStack(spacing: 8) {
            Group {
                if let photo = member.photo {
                    Image(uiImage: photo).resizable().scaledToFill()
                } else {
                    // No photo: the first letter on a soft tint, like Contacts.
                    Text(verbatim: String(member.person.name.prefix(1)))
                        .font(.system(size: size * 0.42, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.kurdishGreen.gradient)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color(.separator), lineWidth: 1))
            Text(verbatim: member.person.name)
                .font(.title3.weight(.medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .contentShape(Rectangle())
    }
}

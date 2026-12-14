import Contacts
import SwiftUI
import UIKit

/// A family member shown as a big round photo on the main screen.
struct FamilyMember: Identifiable {
    let id: String
    let person: Person
    let photo: UIImage?
}

/// Up to six family members, only on this iPhone. First the roles a family member linked at setup
/// (`FamilyBook`), labelled with the family word and shown with their Contacts photo when allowed.
/// With no roles linked: contacts whose name or nickname is a family word (`FamilyPicker`), never strangers.
/// iOS gives apps no access to Phone favourites.
@MainActor
final class FamilyPhotos: ObservableObject {
    @Published private(set) var members: [FamilyMember] = []
    @Published private(set) var status = CNContactStore.authorizationStatus(for: .contacts)

    private(set) var loadedBook: FamilyBook?

    func load(book: FamilyBook) async {
        loadedBook = book
        status = CNContactStore.authorizationStatus(for: .contacts)
        var allowed = status == .authorized
        if #available(iOS 18, *) { allowed = allowed || status == .limited }
        let linked = Role.allCases.flatMap { role in (book.roles[role] ?? []).map { (role, $0) } }
        if !linked.isEmpty {
            let photos = allowed ? await Task.detached(priority: .utility) { Self.photos() }.value : [:]
            members = linked.prefix(6).map { role, person in
                // One person in a role: show the family word («دایک»), which is what the user says.
                let label = book.roles[role]?.count == 1 ? role.title : person.name
                return FamilyMember(id: role.rawValue + person.phone, person: Person(name: label, phone: person.phone),
                                    photo: photos[Self.key(person.phone)])
            }
            return
        }
        guard allowed else { members = []; return }
        members = await Task.detached(priority: .utility) { Self.fetch() }.value
    }

    func askAccess(book: FamilyBook) async {
        _ = try? await CNContactStore().requestAccess(for: .contacts)
        await load(book: book)
    }

    /// The last 9 digits, so 0750…, +964750… and 750… match.
    private nonisolated static func key(_ phone: String) -> String {
        String(phone.filter(\.isNumber).suffix(9))
    }

    private nonisolated static func photos() -> [String: UIImage] {
        let keys = [CNContactPhoneNumbersKey, CNContactThumbnailImageDataKey] as [CNKeyDescriptor]
        var photos: [String: UIImage] = [:]
        try? CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
            guard let photo = contact.thumbnailImageData.flatMap(UIImage.init(data:)) else { return }
            for number in contact.phoneNumbers { photos[key(number.value.stringValue)] = photo }
        }
        return photos
    }

    private nonisolated static func fetch() -> [FamilyMember] {
        let keys = [CNContactIdentifierKey, CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey,
                    CNContactPhoneNumbersKey, CNContactThumbnailImageDataKey] as [CNKeyDescriptor]
        var all: [(words: String, member: FamilyMember)] = []
        try? CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
            guard let phone = contact.phoneNumbers.first?.value.stringValue else { return }
            let name = [contact.givenName, contact.familyName].filter { !$0.isEmpty }.joined(separator: " ")
            // The nickname is usually the family word a helper typed, such as «دایکە»: show that.
            let label = contact.nickname.isEmpty ? name : contact.nickname
            guard !label.isEmpty else { return }
            let member = FamilyMember(id: contact.identifier, person: Person(name: label, phone: phone),
                                      photo: contact.thumbnailImageData.flatMap(UIImage.init(data:)))
            all.append(([contact.nickname, name].joined(separator: " "), member))
        }
        return FamilyPicker.pick(all) { $0.words }.map(\.member)
    }
}

/// Big round contact photos. One tap asks «پەیوەندی بە … بکەم؟»; «بەڵێ» calls.
struct FamilyGrid: View {
    @ObservedObject var family: FamilyPhotos
    let book: FamilyBook
    let call: (Person) -> Void
    /// The red Help tile, shown once an emergency contact is set: asks «بەڵێ» first, like saying «یارمەتی».
    let help: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var size = 96.0

    var body: some View {
        Group {
            if !family.members.isEmpty || book.emergency != nil {
                VStack(spacing: 16) {
                    Text("Family")
                        .font(.title2.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: size + 16), spacing: 16)], spacing: 20) {
                        if book.emergency != nil {
                            Button(action: help) { helpTile }
                                .buttonStyle(.plain)
                                .accessibilityHint(Text("Asks before calling"))
                        }
                        ForEach(family.members) { member in
                            Button { call(member.person) } label: { tile(member) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(verbatim: member.person.name))
                                .accessibilityHint(Text("Asks before calling"))
                        }
                    }
                }
            } else if family.status == .notDetermined {
                Button { Task { await family.askAccess(book: book) } } label: {
                    Label("Show family photos", systemImage: "person.2.circle")
                        .font(.title3)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding(.horizontal)
        .task(id: book) { if family.loadedBook != book { await family.load(book: book) } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task { await family.load(book: book) }  // contacts or photos may have changed meanwhile
        }
    }

    private var helpTile: some View {
        VStack(spacing: 8) {
            Image(systemName: "sos")
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(Color.red.gradient, in: Circle())  // white on system red: the colour of help
            Text("Help")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.red)
        }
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
                        // A fixed dark green: white stays readable (about 7:1) in light, dark and high contrast.
                        .background(Color(red: 0x14 / 255, green: 0x5A / 255, blue: 0x26 / 255).gradient)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color(.separator), lineWidth: 1))
            Text(verbatim: member.person.name)
                .font(.title3.weight(.medium))
                .multilineTextAlignment(.center)
        }
        .contentShape(Rectangle())
    }
}

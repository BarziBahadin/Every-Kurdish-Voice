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

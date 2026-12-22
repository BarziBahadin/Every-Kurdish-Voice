import Contacts
import SwiftUI
import UIKit

/// A family member shown as a big photo on the main screen.
struct FamilyMember: Identifiable {
    let id: String
    let person: Person
    let photo: UIImage?
}

/// The family, only on this iPhone; the main screen shows the first two. First the roles a family member linked at setup
/// (`FamilyBook`), labelled with the family word and shown with their Contacts photo when allowed.
/// With no roles linked, nobody: people the owner didn't choose must not appear (2026-12-22).
/// iOS gives apps no access to Phone favourites.
@MainActor
final class FamilyPhotos: ObservableObject {
    @Published private(set) var members: [FamilyMember] = []

    private(set) var loadedBook: FamilyBook?

    private let newest = Newest()

    func load(book: FamilyBook) async {
        let changed = loadedBook != nil && loadedBook != book
        loadedBook = book
        let status = CNContactStore.authorizationStatus(for: .contacts)
        var allowed = status == .authorized
        if #available(iOS 18, *) { allowed = allowed || status == .limited }
        let linked = book.people
        func family(_ photos: [String: UIImage]) -> [FamilyMember] {
            linked.map { role, person in
                // One person in a role: show the family word («دایک»), which is what the user says.
                let label = book.roles[role]?.count == 1 ? role.title(kurmanji: KurdishText.interfaceIsKurmanji) : person.name
                return FamilyMember(id: role.rawValue + person.phone, person: Person(name: label, phone: person.phone),
                                    photo: photos[Self.key(person.phone)])
            }
        }
        if changed {  // an old number must not be callable while the photos load
            members = family(Dictionary(members.compactMap { member in member.photo.map { (Self.key(member.person.phone), $0) } }, uniquingKeysWith: { $1 }))
        }
        let found = await newest.run {
            guard allowed, !linked.isEmpty else { return family([:]) }
            return family(await Task.detached(priority: .utility) { [phones = linked.map(\.person.phone)] in Self.photos(of: phones) }.value)
        }
        if let found { members = found }
    }

    /// The last 9 digits, so 0750…, +964750… and 750… match.
    private nonisolated static func key(_ phone: String) -> String {
        String(phone.filter(\.isNumber).suffix(9))
    }

    private nonisolated static func photos(of phones: [String]) -> [String: UIImage] {
        let keys = [CNContactPhoneNumbersKey, CNContactImageDataAvailableKey] as [CNKeyDescriptor]
        var photos: [String: UIImage] = [:]
        let wanted = Set(phones.map(key))
        try? CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { contact, _ in
            let numbers = contact.phoneNumbers.map { key($0.value.stringValue) }.filter(wanted.contains)
            guard !numbers.isEmpty, contact.imageDataAvailable, let photo = picture(contact.identifier) else { return }
            for number in numbers { photos[number] = photo }
        }
        return photos
    }

    /// The contact's own picture, made small enough to keep: the thumbnail is blurry at the size of the main screen.
    private nonisolated static func picture(_ id: String) -> UIImage? {
        let contact = try? CNContactStore().unifiedContact(withIdentifier: id, keysToFetch: [CNContactImageDataKey as CNKeyDescriptor])
        guard let image = contact?.imageData.flatMap(UIImage.init(data:)) else { return nil }
        let scale = min(1, 800 / max(image.size.width, image.size.height))
        return image.preparingThumbnail(of: CGSize(width: image.size.width * scale, height: image.size.height * scale)) ?? image
    }
}

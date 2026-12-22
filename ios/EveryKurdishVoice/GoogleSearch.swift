import Foundation

/// What Google is asked when the app doesn't understand. The page is Google's own, so it needs no key or account.
struct GoogleSearch: Identifiable {
    let url: URL
    var id: URL { url }

    /// nil when there is nothing to search for.
    init?(_ text: String) {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=?#"))
        guard !words.isEmpty, let query = words.addingPercentEncoding(withAllowedCharacters: allowed),
              let url = URL(string: "https://www.google.com/search?q=" + query) else { return nil }
        self.url = url
    }
}

#if canImport(SafariServices) && canImport(UIKit)
import SafariServices
import SwiftUI

/// A web page inside the app, with Safari's own Done button. The app can't read what is on it.
struct WebPage: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
#endif

// Mac-only stand-in for Theme.swift (which needs UIKit), so the Mac self-checks can compile Reminders.swift.
import SwiftUI
extension View { func secondaryText() -> some View { foregroundStyle(.secondary) } }

// Mac-only stand-in for what Reminders.swift uses from EveryKurdishVoiceApp.swift (iOS only).
// Theme.swift and DesignA.swift are compiled for real; `.insetGrouped` doesn't exist on the Mac.
import SwiftUI
extension View {
    func calmList() -> some View { scrollContentBackground(.hidden).background(Color.calmBackground) }
}

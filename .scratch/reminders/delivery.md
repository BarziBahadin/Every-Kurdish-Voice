# Can a reminder fail to reach the person?

22 December 2026. From the code, Apple's pages and Mac tests. **Nothing here has been seen on the iPhone yet.** The owner's decision stands: normal notifications, no alarm-style ringing.

"Fixed" means in the code on this branch. Tests: [DeliveryTests.swift](DeliveryTests.swift). `R` is `Reminders.swift`, `App` is `EveryKurdishVoiceApp.swift`.

| Risk | Real? | Likely | Smallest fix |
|---|---|---|---|
| **The app stops opening after 7 days.** It is signed with a free Apple account; this profile ends on **24 December 2026, 10:06 UTC**. | Yes: read from the profile on the Mac. Not known: whether waiting reminders still ring after that. | Certain, every week | Reinstall every week over the old app (don't delete it: that removes the reminders). The lasting fix is a paid membership: owner's choice. |
| **«برادەر» listening mutes the reminder's sound.** iOS keeps system sounds off while an app records, unless told otherwise. | Default is off: [Apple][haptics]. That page doesn't name notification sounds, so the phone must confirm. | High: listening can last all day | **Fixed**, `App` `startWakeListening`. No Mac test is possible. |
| Speak is recording when a reminder is due | Same rule; at most 29 seconds. The banner still shows. | Low | Left muted, so the start buzz stays out of the recording. |
| The app is speaking when a reminder is due | Not found: playback doesn't have that rule | Low | None. Check on the phone. |
| The app hears the reminder's sound | It can start a listening pass, but only «برادەر», or a strict yes or no to an open question, does anything | Very low | None |
| **Banners, Lock Screen or sound off, but notifications "allowed".** The app said "I won't forget". | Yes: `save` only looked at the yes/no answer. Apple says to [read the settings][auth]. | Medium | **Fixed**: it saves, and says what is off, with an Open Settings button |
| **Permission removed later** | Yes: nothing looked when the app opened | Medium | **Fixed**: the app says so on opening, if reminders are waiting and the screen is free |
| **Scheduled Summary** holds reminders back | Yes: [setting][summary] | Low to medium | **Fixed**: the same warning, with its own words |
| **Focus or Do Not Disturb** hides it | Yes: [Apple][focus]. The app has no simple way to see this. | High at night | Family allows the app in each Focus. See Time Sensitive below. |
| Silent mode | Yes: no sound. Known and accepted by the owner. | High | None |
| **A banner missed while the app is open leaves no trace** | Yes: `willPresent` left out [`.list`][list] | High | **Fixed** |
| **A tap opens the app and says nothing**, and the notification is gone | Yes: there was no tap handler. The delegate was also set by the first screen; Apple wants it [before launch ends][delegate]. | High | **Fixed**: Home shows the reminder and its time |
| **New time zone**: it rings at 8:00 local time, but the app lists another time, and changing its name moves it | Yes: `refresh` read the saved moment in the new zone (failing test) | Low; high for travellers | **Fixed**. Reminders saved before this version aren't corrected. |
| "In 2 hours", then a new time zone or a changed clock | Yes: it is saved as a clock time, `R` `trigger` | Very low | None |
| Summer time; a changed clock | Repeats follow the clock on the wall. A time that is skipped rings at the next one (tried with Foundation only). | Low | None |
| Restart, app update | iOS keeps and delivers them itself: [Apple][local]. The page doesn't name restarts. | Low | Check on the phone |
| "For N days" stops after 30 times | Yes, on purpose; the app says "only 30 times, until…" when it is set | Medium for long courses | Owner's choice: remind on the last day |
| More than 64 waiting | Already handled: the app refuses and says so, `R` `save` | Low | None |
| iPhone set to a non-Gregorian calendar | The time is right (tried on the Mac). The month's name read back is wrong, `R` `fullDate`. | Low; Iran | For the agent on the time code |
| **No "done" and no "again in 10 minutes"** | Yes: no buttons on the notification | High | Owner's choice: [two buttons][actions] |
| **Missed reminders aren't shown when the app opens** | Yes. They stay in Notification Centre until cleared. | High | Owner's choice: list them on Home, from [what is still there][delivered] |

What the person sees is clear: the title «بیرخستنەوە» and their own words.

## Time Sensitive

It suits medicine: Apple's own example is a medicine reminder that [comes through a Work Focus][wwdc]. It is still a normal notification, so it doesn't ring like an alarm. It [breaks through Focus and the summary][ts], unless the person turns that off. It doesn't get past silent mode; only critical alerts do.

It needs the Time Sensitive Notifications capability in Xcode, which adds an entitlement to the signature, and one line per notification. **A free account can't have it**: [Apple's table][caps] gives it only to paid memberships. So it conflicts with "no spending".

**Recommendation:** use it for all reminders if the owner ever pays for a membership. Until then, allow the app in each Focus during family setup. It is not switched on.

[haptics]: https://developer.apple.com/documentation/avfaudio/avaudiosession/allowhapticsandsystemsoundsduringrecording
[auth]: https://developer.apple.com/documentation/usernotifications/unusernotificationcenter/requestauthorization(options:completionhandler:)
[summary]: https://developer.apple.com/documentation/usernotifications/unnotificationsettings/scheduleddeliverysetting
[focus]: https://developer.apple.com/design/human-interface-guidelines/managing-notifications
[list]: https://developer.apple.com/documentation/usernotifications/unnotificationpresentationoptions/list
[delegate]: https://developer.apple.com/documentation/usernotifications/unusernotificationcenter/delegate
[local]: https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app
[actions]: https://developer.apple.com/documentation/usernotifications/declaring-your-actionable-notification-types
[delivered]: https://developer.apple.com/documentation/usernotifications/unusernotificationcenter/getdeliverednotifications(completionhandler:)
[wwdc]: https://developer.apple.com/videos/play/wwdc2021/10091/
[ts]: https://developer.apple.com/documentation/usernotifications/unnotificationinterruptionlevel/timesensitive
[caps]: https://developer.apple.com/help/account/reference/supported-capabilities-ios/

## Phone test

1. Set a one-minute reminder and lock the phone: banner and sound.
2. The same while «برادەر» listens, locked: the sound must play. Then once while the app speaks.
3. Tap it with the app fully closed: Home shows the reminder.
4. App open, ignore the banner: it is in Notification Centre.
5. Turn off Sounds, then Banners, then Allow Notifications. Open the app each time: it warns, and the button opens the right page.
6. Set a reminder for 10 minutes ahead, restart, don't unlock: does it come? The same after installing an update.

## Android must copy

- Warn when a reminder is set and when the app opens: notifications off, or the reminder channel off or silent (`areNotificationsEnabled` misses the channel).
- A tap shows the reminder's words and time.
- Keep the clock time in a new time zone: the app listens for a restart and an update, but not for `TIMEZONE_CHANGED` or `TIME_SET`.
- A one-off that came due while the phone was off is deleted without a word at restart (`AlarmReminderStore.schedule`); show it instead.
- The two new sentences, `Phrase.quiet` and `Phrase.late`. They need a native speaker's check.

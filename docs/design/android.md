# Every Kurdish Voice for Android

**Design proposal · 13 December 2026 · No implementation yet**

Keep the violet waves, gold sun and one-handed recording flow from the [iPhone design](iphone-preview.png). Use [Material 3](https://developer.android.com/develop/ui/compose/designsystems/material3) for the app bar, buttons, menus, dialogs and feedback. The screen should feel familiar before the first tap and unmistakably Android after it.

One screen covers the whole session. **Start recording → Stop recording → Transcript → Record again.** The main button stays in the same place. The middle of the screen changes from artwork to live input to readable text.

## 1. Set the visual language

| Element | Design direction |
| --- | --- |
| Light theme | Fade pale lavender **#F1EEFA** into **#FDFCFF**. Use deep ink **#21183E** for headings and violet **#5032B5** for primary actions with white text. |
| Dark theme | Use **#171225** for the surface, **#F3EFFF** for text and lavender **#D4BFFF** for primary actions with deep ink labels. |
| Recording | In both themes, fill the screen with a violet gradient from **#5938C3** to **#321B80**. Use white for the timer and gold **#FFD46C** for the meter and Stop button. Use deep ink on gold. |
| Type | Use Android system fonts with Kurdish glyph support. Set the app title at 22 sp, headings at 32 sp, body at 16 sp and button labels at 16 sp medium. Use aligned digits for the 64 sp timer so it stays still as seconds change. |
| Shape and icons | Use a full-width pill for the main action, connected segments for model choice and Material Symbols for microphone, stop, copy, share and overflow. Keep the rest of the surface open. |
| Spacing | Start with 20 dp side margins, 8 dp between related items and 24 dp between groups. Make the main button at least 56 dp tall. Give every action a [48 × 48 dp touch target](https://developer.android.com/develop/ui/compose/accessibility/api-defaults). |

## 2. Lay out the ready screen

Design the first frame at **360 × 800 dp**. Work from the top down.

1. **Small top app bar.** Align “Every Kurdish Voice” to the start. Place a vertical three-dot menu at the end with “Transcribe sample” and “Transcribe comparison sample” under “Hawrami samples”. Both should work without microphone permission.
2. **Model choice.** For parity with the [current iPhone demo](../../ios/EveryKurdishVoice/EveryKurdishVoiceApp.swift), show Hawrami, Sorani and Kurmanji in a [single-choice segmented row](https://developer.android.com/develop/ui/compose/components/segmented-button). Start with Hawrami selected and show a checkmark. If the labels crowd, use one selection button that opens a radio list in a bottom sheet.
3. **Artwork.** Draw 16 fine violet contours across the full width. Let them dip in the middle and rise near the right edge. Place a gold sun just above the rising ridge. Fade the lower lines into the background. Keep the illustration still while the microphone is off.
4. **Prompt.** Center **Ready to record** above “Speak for up to 29 seconds.” Leave space around this pair so the instruction reads first.
5. **Action.** Anchor a filled violet **Start recording** button with a microphone icon above a small lock and “Processed on this device”. Extend the background behind the system bars, keeping actions clear of [gesture and navigation insets](https://developer.android.com/develop/ui/compose/system/insets).

The selector is a demo control. The [product plan](../../docs/design.md#confirmed-requirements) calls for automatic variety detection. Once validated on Android, remove the required choice and show the detected variety with the result. Only offer models available on the device. Android recognition and offline operation remain unverified.

## 3. Design the recording states

| State | What the person sees | What a tap does |
| --- | --- | --- |
| First use | Request [microphone access](https://developer.android.com/training/permissions/requesting) after the first Start tap. Keep the screen steady while the system dialog is open. | Grant starts one recording. Dismiss returns to Ready. Repeated taps never start a second session. |
| Recording | Replace the illustration with **Recording**, a timer such as **00:03.6**, “29-second limit” and a gold waveform driven by actual input. Lock model changes and hide sample actions. | The gold **Stop recording** button has a square stop symbol. Stop and the 29-second limit both finish the clip once and begin transcription. |
| Transcribing | Return to the normal surface. Show an indeterminate circular progress indicator and **Transcribing…**. Keep the model fixed. | **Cancel** returns to Ready. A late result from the cancelled session must never replace a newer one. |
| Transcript | Replace the picker with a heading, variety label, selectable text and Copy and Share actions. | **Record again** starts a new take. Keep the previous text available if the new take fails or is cancelled. |

Use the native press ripple. Show **Recording** only when audio capture begins. With reduced motion, keep the label and timer and replace the scrolling waveform with a simple level indicator.

## 4. Make the transcript easy to use

Use **Transcript** as the heading, a smaller variety label and a quiet divider. Give the text the full column width at 24 sp with a 38 sp line height. Let long results scroll above the fixed action.

| Sample for the design | Reading direction |
| --- | --- |
| ئاسایەن من وینو کە هۆششا هەن تۆوە | Hawrami and Sorani use right-aligned, right-to-left paragraphs. |
| Ez îro li Hewlêrê me. | Latin-script Kurmanji uses left-aligned, left-to-right paragraphs. |

Keep the interface direction tied to the app language. Check mixed text such as **کاتژمێر 10:30 لە Zoom** for correct number and word order. Copy and share the original text exactly as displayed.

- **Copy** uses a tonal button under the text. Let [Android 13 and later confirm copying](https://developer.android.com/develop/ui/views/touch-and-input/copy-paste). On earlier versions, show a short “Copied” snackbar.
- **Share** opens the [Android Sharesheet](https://developer.android.com/develop/ui/compose/sharing/send) with the transcript alone. Dismissing it keeps the result visible.
- **Clear transcript** lives in the overflow menu. Ask “Clear this transcript?” with **Cancel** and **Clear**. Cancelling keeps the text and scroll position.

## 5. Plan recovery and Back behavior

- **Permission denied.** Show “Microphone access is off. You can still try a sample.” Offer **Try again** when Android can ask again, or **Open settings** when access must be restored there. Returning from Settings must never start recording automatically.
- **Silence or interruption.** Stop the meter immediately. Show “No speech detected” or “Recording interrupted” with **Try again**. Keep the selected variety.
- **Back.** Close the open menu, sheet or dialog first. During capture, stop the microphone before asking whether to **Transcribe** or **Discard** the clip. During processing, Back behaves like Cancel. From a result, return to Ready and show **View last transcript** beneath the prompt until the result is cleared or replaced in this session. From Ready, use normal Android system navigation.
- **Accessibility.** Have TalkBack announce state changes once, without reading each meter update. At large text sizes, shrink the illustration first, let labels wrap and keep Stop reachable. In landscape, keep the controls above the navigation area. On wide screens, center the content in a column up to 600 dp wide.

## 6. Adapt the launcher icon

Use the [Violet artwork](icon-violet.svg) as the main reference and [Night](icon-night.svg) for the dark palette. Plan an [Android adaptive icon](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive) with a solid violet background layer, three cream wave strokes and a gold dot on the foreground layer. Prepare a single-color silhouette for themed icons. Let the launcher choose the mask. Check that the dot and wave tips survive circle, rounded-square and squircle crops.

## 7. Review the design before coding

1. Place Ready, Recording, Transcribing and Transcript side by side. Check that the main action stays under the same thumb position and each state is clear without color.
2. Walk through permission denial, an interruption, auto-stop at 29 seconds, cancellation, retry and clearing a result. Verify that each path offers a way back.
3. Review both themes at 320 dp and 360 dp widths, landscape and 200% text size. Check both writing directions, a long transcript and mixed Kurdish-English text.
4. Before approving an Android release, verify the waveform, offline claim, model availability and microphone behavior on a physical Android phone. The iPhone results do not establish Android performance.

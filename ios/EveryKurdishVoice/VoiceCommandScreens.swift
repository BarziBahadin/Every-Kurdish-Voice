// The iPhone side of VoiceCommands: opening apps, permissions, alarms, our own camera screen and the "find my phone" sound.
#if os(iOS)
import AlarmKit
@preconcurrency import AVFoundation
import CoreLocation
import Network
import Photos
import SwiftUI
import UIKit

extension VoiceCommands {
    /// The real phone. `contacts` is `Calling.contacts`, so there is one Contacts reader.
    convenience init(match: @escaping @Sendable (String) -> CommandResult, contacts: @escaping @MainActor () async -> [Person]?) {
        self.init(match: match, opener: { await UIApplication.shared.open($0) }, device: .live(contacts: contacts))
    }
}

extension VoiceCommands.Device {
    static func live(contacts: @escaping @MainActor () async -> [Person]?) -> Self {
        Self(unlocked: { UIApplication.shared.applicationState == .active },
             wouldAsk: { permission in
                 switch permission {
                 case .location: return CLLocationManager().authorizationStatus == .notDetermined
                 case .alarm:
                     guard #available(iOS 26.1, *) else { return false }
                     return AlarmManager.shared.authorizationState == .notDetermined
                 }
             },
             allowCamera: { await AVCaptureDevice.requestAccess(for: .video) },
             locate: { await LocationOnce().locate() },
             schedule: { id, date, title in
                 guard #available(iOS 26.1, *) else { return .unsupported }
                 return await PhoneAlarm.schedule(id, at: date, title: title)
             },
             cancelAlarm: { id in
                 guard #available(iOS 26.1, *) else { return }
                 do {
                     if PhoneAlarm.isRinging(id) { try AlarmManager.shared.stop(id: id) } else { try AlarmManager.shared.cancel(id: id) }
                 } catch { print("Alarm not cancelled: \(error)") }
             },
             cancelAllAlarms: {
                 guard #available(iOS 26.1, *) else { return true }
                 return PhoneAlarm.cancelAll()
             },
             isRinging: { id in
                 if #available(iOS 26.1, *) { PhoneAlarm.isRinging(id) } else { false }
             },
             contacts: contacts,
             battery: {
                 UIDevice.current.isBatteryMonitoringEnabled = true
                 let level = UIDevice.current.batteryLevel, state = UIDevice.current.batteryState
                 guard level >= 0, state != .unknown else { return nil }
                 return (Int((level * 100).rounded()), state != .unplugged)
             },
             online: {
                 // Reads the phone's own network state; sends nothing.
                 for await path in NWPathMonitor() { return path.status == .satisfied }
                 return false
             },
             freeSpace: {
                 (try? URL.homeDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
                     .volumeAvailableCapacityForImportantUsage
             },
             volume: { Int((AVAudioSession.sharedInstance().outputVolume * 100).rounded()) })
    }
}

/// A fixed-date alarm with only the ringing screen: a countdown would need its own widget.
@available(iOS 26.1, *)
private enum PhoneAlarm {
    nonisolated struct Nothing: AlarmMetadata {}

    static func isRinging(_ id: UUID) -> Bool {
        (try? AlarmManager.shared.alarms)?.contains { $0.id == id && $0.state == .alerting } ?? false
    }

    static func cancelAll() -> Bool {
        guard AlarmManager.shared.authorizationState == .authorized else { return true }  // never allowed: none set
        do {
            for alarm in try AlarmManager.shared.alarms {
                if alarm.state == .alerting { try AlarmManager.shared.stop(id: alarm.id) } else { try AlarmManager.shared.cancel(id: alarm.id) }
            }
            return true
        } catch {
            print("Alarms not cancelled: \(error)")
            return false
        }
    }

    static func schedule(_ id: UUID, at date: Date, title: String) async -> VoiceCommands.Scheduled {
        do {
            guard try await AlarmManager.shared.requestAuthorization() == .authorized else { return .denied }
            let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title))
            let attributes = AlarmAttributes<Nothing>(presentation: AlarmPresentation(alert: alert), tintColor: .brandFill)
            _ = try await AlarmManager.shared.schedule(id: id, configuration: .alarm(schedule: .fixed(date), attributes: attributes))
            return .done
        } catch {
            print("Alarm not set: \(error)")
            return .failed
        }
    }
}

/// Asks for the place once. The permission question appears the first time only.
@MainActor
private final class LocationOnce: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var answer: CheckedContinuation<VoiceCommands.Located, Never>?
    private var timeout: Task<Void, Never>?

    func locate() async -> VoiceCommands.Located {
        await withCheckedContinuation { continuation in
            answer = continuation
            limit(10)
            manager.delegate = self  // calls locationManagerDidChangeAuthorization at once
        }
    }

    /// Only the first result counts, so the continuation resumes exactly once.
    private func finish(_ result: VoiceCommands.Located) {
        timeout?.cancel()
        manager.delegate = nil
        answer?.resume(returning: result)
        answer = nil
    }

    private func limit(_ seconds: Int) {
        timeout?.cancel()
        timeout = Task {
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { finish(.failed) }
        }
    }

    // The manager was made on the main thread, so its calls arrive there.
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            switch self.manager.authorizationStatus {
            case .notDetermined:
                limit(60)  // the person is reading the permission question
                self.manager.requestWhenInUseAuthorization()
            case .authorizedWhenInUse, .authorizedAlways:
                limit(10)
                self.manager.requestLocation()
            default: finish(.denied)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let place = locations.last?.coordinate
        MainActor.assumeIsolated { finish(place.map { .at(($0.latitude, $0.longitude)) } ?? .failed) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { finish(.failed) }
    }
}

// MARK: - Camera

/// Our own camera, so every word on it is Kurdish: a photo, a selfie, or a magnifier with light.
/// Show it with `.fullScreenCover(item: $commands.camera) { CommandCamera(use: $0) }`.
struct CommandCamera: View {
    let use: VoiceCommands.CameraUse
    @StateObject private var camera = CameraSession()
    @Environment(\.dismiss) private var dismiss
    @State private var zoom = 3.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreview(session: camera.session).ignoresSafeArea()
                .accessibilityLabel(Text("Camera picture"))
            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    Button { dismiss() } label: { Label("Close", systemImage: "xmark").font(.title2.bold()).padding(16) }
                        .background(.black.opacity(0.6), in: .capsule)
                }
                Spacer()
                if !camera.note.isEmpty {
                    Text(LocalizedStringKey(camera.note)).font(.title2.bold()).multilineTextAlignment(.center)
                        .padding(16).background(.black.opacity(0.6), in: .rect(cornerRadius: 16))
                }
                if use == .magnify {
                    Slider(value: $zoom, in: 1...8) { Text("Magnify") }
                        minimumValueLabel: { Image(systemName: "minus.magnifyingglass").font(.largeTitle) }
                        maximumValueLabel: { Image(systemName: "plus.magnifyingglass").font(.largeTitle) }
                        .onChange(of: zoom) { _, value in camera.zoom(value) }
                        .padding(16).background(.black.opacity(0.6), in: .capsule)
                    Button { camera.toggleLight() } label: {
                        Label("Lamp", systemImage: "flashlight.on.fill").font(.title.bold()).padding(20)
                    }
                    .background(.black.opacity(0.6), in: .capsule)
                } else {
                    Button { camera.takePhoto() } label: {
                        Circle().fill(.white).frame(width: 88, height: 88)
                            .overlay(Circle().stroke(.white, lineWidth: 4).padding(-8))
                    }
                    .accessibilityLabel(Text("Take a photo"))
                    .padding(.bottom, 24)
                }
            }
            .foregroundStyle(.white)
            .padding()
        }
        .task { await camera.start(use, zoom: zoom) }
        .onDisappear { camera.stop() }
    }
}

private struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class Screen: UIView {
        override static var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }

    func makeUIView(context: Context) -> Screen {
        let view = Screen()
        let layer = view.layer as! AVCaptureVideoPreviewLayer
        layer.session = session
        layer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: Screen, context: Context) {}
}

@MainActor
private final class CameraSession: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    /// A key of the string catalog, or a Kurdish sentence.
    @Published var note = ""
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private var device: AVCaptureDevice?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    /// Starting and stopping the camera blocks, so it happens off the main thread, in order.
    private let queue = DispatchQueue(label: "command-camera")

    func start(_ use: VoiceCommands.CameraUse, zoom: Double) async {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: use == .selfie ? .front : .back),
              let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input), session.canAddOutput(output) else {
            note = "The camera isn’t working."
            return
        }
        self.device = device
        rotation = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        session.beginConfiguration()
        session.sessionPreset = .photo
        session.addInput(input)
        session.addOutput(output)
        session.commitConfiguration()
        if use == .magnify { self.zoom(zoom) }
        queue.async { [session] in session.startRunning() }
    }

    func stop() {
        queue.async { [session] in session.stopRunning() }  // also turns the light off
    }

    func zoom(_ factor: Double) {
        guard let device, (try? device.lockForConfiguration()) != nil else { return }
        device.videoZoomFactor = min(max(factor, device.minAvailableVideoZoomFactor), device.maxAvailableVideoZoomFactor)
        device.unlockForConfiguration()
    }

    func toggleLight() {
        guard let device else { return }
        note = QuickAnswer.Action.setTorch(on: device.torchMode != .on, camera: device, kurmanji: KurdishText.interfaceIsKurmanji) ?? ""
    }

    func takePhoto() {
        guard session.isRunning else { return }
        if let angle = rotation?.videoRotationAngleForHorizonLevelCapture, let connection = output.connection(with: .video),
           connection.isVideoRotationAngleSupported(angle) { connection.videoRotationAngle = angle }
        output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
    }

    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        Task { @MainActor in await save(data) }
    }

    /// Into the phone's Photos, where the family will look for it. Add-only permission, asked at the first photo.
    private func save(_ data: Data?) async {
        guard let data else { note = "No photo was taken. Try again."; return }
        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else {
            note = "To save photos, allow Photos in Settings."
            return
        }
        do {
            try await Self.add(data)
            note = "The photo is saved."
        } catch {
            note = "The photo wasn’t saved."
            print("Photo not saved: \(error)")
        }
    }

    /// Outside the main actor: Photos runs the change block on its own queue.
    private nonisolated static func add(_ data: Data) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
        }
    }
}

// MARK: - Screens for the app's own commands

struct SharedText: Identifiable {
    let text: String
    var id: String { text }
}

/// The iPhone's share sheet.
struct ShareScreen: UIViewControllerRepresentable {
    let text: String
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// «ژمارەکان پیشان بدە»: a phone keypad with very large digits. The iPhone asks once more before it calls.
struct DialPadScreen: View {
    @State private var number = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Spacer()
                Button { dismiss() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "xmark").font(.system(size: 24, weight: .bold)).accessibilityHidden(true)
                        Text("Close").big(22).lineLimit(1)
                    }
                    .frame(minWidth: 60, minHeight: 60)
                    .foregroundStyle(Color.brand)
                    .contentShape(Rectangle())
                }
            }
            VStack(spacing: 12) {
                HStack {
                    Text(verbatim: number.isEmpty ? " " : number).font(.system(size: 44, weight: .bold)).minimumScaleFactor(0.5).lineLimit(1)
                        .frame(maxWidth: .infinity)
                    Button { if !number.isEmpty { number.removeLast() } } label: {
                        Image(systemName: "delete.left").font(.system(size: 32, weight: .semibold)).foregroundStyle(Color.brand)
                            .frame(width: 64, height: 64).contentShape(Rectangle())
                    }
                    .accessibilityLabel(Text("Delete a digit"))
                }
                .padding(.leading, 12)
                .card(24)
                LazyVGrid(columns: Array(repeating: GridItem(spacing: 12), count: 3), spacing: 12) {
                    ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"], id: \.self) { key in
                        Button { number += key } label: {
                            Text(verbatim: key).font(.system(size: 48, weight: .bold)).frame(maxWidth: .infinity, minHeight: 88)
                                .background(Color.calmCard, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                        }
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)  // digits read left to right
            Button {
                var link = URLComponents()
                link.scheme = "tel"
                link.path = number
                if let url = link.url { openURL(url) }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "phone.fill").font(.system(size: 36)).accessibilityHidden(true)
                    Text("Call").big(30, .bold).lineLimit(1).minimumScaleFactor(0.5)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 84)
                .foregroundStyle(.white)
                .background(Color.callGreen, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            }
            .disabled(number.isEmpty)
            .opacity(number.isEmpty ? 0.4 : 1)
            Spacer(minLength: 0)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .foregroundStyle(Color.ink)
        .background(Color.calmBackground.ignoresSafeArea())
    }
}

// MARK: - Find my phone

/// Loud beeps for 20 seconds, also with the silent switch on. iOS doesn't let an app raise the volume.
/// It takes the audio session: start it only when the app isn't listening.
@MainActor
enum FindPhoneSound {
    private static var player: AVAudioPlayer?

    static func play() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback)
        try? session.setActive(true)
        player = try? AVAudioPlayer(data: beep)
        player?.numberOfLoops = 19
        player?.volume = 1
        player?.play()
    }

    static func stop() { player?.stop(); player = nil }

    /// One second of sound as a WAV file: a 2 kHz tone for 0.6 s, then silence.
    private static var beep: Data {
        let rate = 16_000, samples = (0..<rate).map { i -> Int16 in
            i < rate * 6 / 10 ? Int16(30_000 * sin(2 * Double.pi * 2000 * Double(i) / Double(rate))) : 0
        }
        var data = Data()
        func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); add(UInt32(36 + rate * 2))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); add(UInt32(16)); add(UInt16(1)); add(UInt16(1))
        add(UInt32(rate)); add(UInt32(rate * 2)); add(UInt16(2)); add(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); add(UInt32(rate * 2))
        samples.forEach { add($0) }
        return data
    }
}
#endif

import AppKit
import LiveListening
import LockCore
import Observation

/// Everything the interface needs: one state, a few facts, and what can be done. It knows nothing about views.
@Observable
final class Dictation {
    enum State: Equatable {
        case loading
        case needsVoice
        case startingMicrophone
        case recordingVoice(since: Date)
        case checkingVoice
        case ready
        case listening
        case transcribing
        case failed
    }

    static let enrollmentSeconds = 10.0

    private(set) var state = State.loading
    private(set) var problem: String?
    /// What to copy when it could not be typed.
    private(set) var untypedText: String?
    /// How loud the microphone is right now, from 0 to 1.
    private(set) var level = 0.0
    private(set) var canType = Typing.isAllowed
    /// Saves audio and text of every dictation, including anyone else's voice. Off by default.
    var keepsAudio = UserDefaults.standard.bool(forKey: "keepsAudio") {
        didSet { UserDefaults.standard.set(keepsAudio, forKey: "keepsAudio") }
    }

    private let project: URL
    private let folder: URL
    private let transcriber: Transcriber
    private let microphone = Microphone()
    private var session: ListeningSession?
    private let launched = Date.now
    private var heldSince: ContinuousClock.Instant?
    /// Too short to be speech, such as a deep press meant for something else.
    private var wasTap = false
    /// Keeps macOS from slowing the app down while it works behind other apps.
    private var activity: (any NSObjectProtocol)?

    init(project: URL, folder: URL) {
        self.project = project
        self.folder = folder
        transcriber = Transcriber(project: project)
    }

    var canRecordVoice: Bool { state == .ready || state == .needsVoice }

    func load() async {
        do {
            async let engine: Void = transcriber.start()
            let session = try await ListeningSession(folder: folder, models: project.appending(path: "models"))
            try await engine
            self.session = session
            state = await session.isEnrolled ? .ready : .needsVoice
        } catch {
            problem = "\(error)"
            state = .failed
        }
    }

    /// The shortcut: starts a dictation, or stops it and types.
    func toggle() {
        switch state {
        case .ready: Task { await start() }
        case .listening: Task { await stop() }
        default: break
        }
    }

    /// Push to talk: listens while held, and types on release.
    func hold() {
        guard state == .ready else { return }
        heldSince = .now
        Task {
            await start()
            // Let go before the microphone was on.
            if heldSince == nil { await stop(discarding: wasTap) }
        }
    }

    func release() {
        guard let since = heldSince else { return }
        heldSince = nil
        wasTap = ContinuousClock.now - since < .milliseconds(500)
        if state == .listening { Task { await stop(discarding: wasTap) } }
    }

    func recordVoice() async -> Bool {
        guard canRecordVoice, let session else { return false }
        let before = state
        problem = nil
        state = .startingMicrophone
        do {
            let clip = try await microphone.record(seconds: Self.enrollmentSeconds) {
                await MainActor.run { self.state = .recordingVoice(since: .now) }
            }
            state = .checkingVoice
            try await session.enroll(clip)
            state = .ready
            return true
        } catch {
            problem = "\(error)"
            state = before
            return false
        }
    }

    /// Notices when the permission is given, however that happens.
    func watchPermission() async {
        while !Typing.isAllowed { try? await Task.sleep(for: .seconds(1)) }
        canType = true
    }

    func copyUntypedText() {
        guard let untypedText else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(untypedText, forType: .string)
        self.untypedText = nil
        problem = nil
    }

    private func start() async {
        guard let session else { return }
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Dictating")
        problem = nil
        state = .startingMicrophone
        do {
            try await session.listen(to: microphone.start()) { loudness in
                Task { @MainActor in self.level = min(max(Double(loudness + 55) / 30, 0), 1) }
            }
            state = .listening
        } catch { await recover(from: error) }
    }

    private func stop(discarding: Bool = false) async {
        guard state == .listening, let session else { return }
        defer { endActivity() }
        let stopped = ContinuousClock.now
        let target = NSWorkspace.shared.frontmostApplication?.processIdentifier
        state = .transcribing
        await microphone.stop()
        do {
            if discarding {
                _ = try await session.finish()
                await session.recover()
                state = .ready
                return
            }
            let text = try await transcribe(session, since: stopped)
            if !text.isEmpty { await deliver(text, to: target) }
            _ = try await session.settle()
            state = .ready
        } catch { await recover(from: error) }
    }

    private func transcribe(_ session: ListeningSession, since stopped: ContinuousClock.Instant) async throws -> String {
        let heard = try await session.finish()
        guard heard.speakers.contains(where: \.isMe) else {
            problem = "Did not hear you."
            try keep(heard, text: "", wait: 0)
            return ""
        }
        let audio = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: audio) }
        try heard.clip.write(to: audio)
        let text = try await transcriber.transcribe(audio, labels: heard.labels)
        try keep(heard, text: text, wait: (ContinuousClock.now - stopped) / .seconds(1))
        return text
    }

    private func deliver(_ text: String, to target: pid_t?) async {
        untypedText = text
        canType = Typing.isAllowed
        if !canType {
            problem = "Typing is not allowed yet."
        } else if NSWorkspace.shared.frontmostApplication?.processIdentifier != target {
            problem = "You switched apps, so nothing was typed."
        } else {
            await Typing.type(text + " ")
            untypedText = nil
        }
    }

    private func endActivity() {
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        level = 0
    }

    private func recover(from error: any Error) async {
        endActivity()
        await microphone.stop()
        await session?.recover()
        problem = "\(error)"
        state = .ready
    }

    /// Same layout as `live/run.sh --keep`, so `--review` works on it.
    private func keep(_ heard: Heard, text: String, wait: Double) throws {
        guard keepsAudio, let session, !heard.clip.samples.isEmpty else { return }
        let files = FileManager.default
        let name = launched.formatted(.verbatim(
            "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: Calendar(identifier: .gregorian)))
        let kept = project.appending(path: "recordings/sessions/\(name)")
        try files.createDirectory(at: kept, withIntermediateDirectories: true)
        let enrollment = kept.appending(path: "enroll.wav")
        try? files.removeItem(at: enrollment)
        try files.copyItem(at: session.enrollmentFile, to: enrollment)
        let count = try files.contentsOfDirectory(atPath: kept.path).count { $0.hasSuffix(".json") }
        let item = kept.appending(path: String(format: "%03d", count + 1))
        try heard.clip.write(to: item.appendingPathExtension("wav"))
        let entry: [String: Any] = [
            "at": Date.now.ISO8601Format(), "spoke": heard.clip.duration, "wait": wait,
            "loudness": heard.clip.loudness, "speakers": heard.matches, "labels": heard.labels, "text": text,
        ]
        try JSONSerialization.data(withJSONObject: entry).write(to: item.appendingPathExtension("json"))
    }
}

extension Dictation {
    /// Runs recordings through the same steps as a dictation, without the microphone or typing.
    func check(_ clips: [URL], enrollment: URL?) async throws {
        if let enrollment, let session {
            let clip = try AudioClip(contentsOf: enrollment)
            try await session.enroll(clip[0..<Int(Self.enrollmentSeconds) * AudioClip.sampleRate])
            state = .ready
        }
        guard let session else { throw TranscriberError(description: problem ?? "Not loaded.") }
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Checking")
        defer { endActivity() }
        for clip in clips {
            try await session.listen(to: play(clip))
            state = .transcribing
            try await Task.sleep(for: .seconds(AudioClip(contentsOf: clip).duration))
            let stopped = ContinuousClock.now
            let text = try await transcribe(session, since: stopped)
            let wait = (ContinuousClock.now - stopped) / .seconds(1)
            _ = try await session.settle()
            state = .ready
            print("\(clip.lastPathComponent)\t\(wait.formatted(.number.precision(.fractionLength(2)))) s\t\(text)")
        }
    }
}

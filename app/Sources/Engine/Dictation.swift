import AppKit
import DiCoW
import LiveListening
import LockCore
import Observation
import os

struct DictationError: Error, CustomStringConvertible {
    var description: String
}

/// What a click on a message does.
nonisolated enum Remedy {
    case getModels, setUpVoice, allowTyping, copyText, tryAgain

    var label: String {
        switch self {
        case .getModels: "Download…"
        case .setUpVoice: "Set Up My Voice…"
        case .allowTyping: "Allow Typing…"
        case .copyText: "Copy Text"
        case .tryAgain: "Try Again"
        }
    }
}

/// Everything the interface needs: one state, a few facts, and what can be done. It knows nothing about views.
@Observable
final class Dictation {
    nonisolated enum State: Equatable {
        case needsModels
        case loading
        case needsVoice
        case startingMicrophone
        case recordingVoice
        case checkingVoice
        case ready
        case listening
        case transcribing
        case failed
    }

    /// About 17 s at a normal pace, in the kind of words I dictate.
    static let script = """
        Look at the login page and find out why the button stays disabled after I enter my password. Fix the bug, then \
        write a test for it, and run the whole suite before you tell me it works. If anything else looks broken, make a \
        short list and ask me first.
        """

    private(set) var state = State.loading
    private(set) var problem: String?
    /// The last dictation, whether it could be typed or not. Only kept while Dibs is open.
    private(set) var lastText: String?
    /// How loud the microphone is right now, from 0 to 1.
    private(set) var level = 0.0
    /// Rough words while I talk. May hold someone else's, and is never typed.
    private(set) var liveText = ""
    var showsLiveText = false
    /// A rough guess while I talk, only made when `tellsVoicesApart`.
    private(set) var hearsSomeoneElse = false
    var tellsVoicesApart = false
    private(set) var reading = ReadAlong(script: script)
    private(set) var canType = Typing.isAllowed
    /// Saves audio and text of every dictation, including anyone else's voice. Off by default.
    var keepsAudio = UserDefaults.standard.bool(forKey: "keepsAudio") {
        didSet { UserDefaults.standard.set(keepsAudio, forKey: "keepsAudio") }
    }

    /// Shows a short message on screen, whatever the display style is.
    @ObservationIgnored var notify: (String, Remedy?) -> Void = { _, _ in }
    /// A recording to play in place of the microphone, for trying the whole app without anyone talking.
    @ObservationIgnored var playsInstead: URL?

    private let log = Logger(subsystem: "com.lookastraybug.dibs", category: "dictation")
    private let project: URL
    private let folder: URL
    let download: ModelDownload
    private(set) var precision = UserDefaults.standard.string(forKey: "precision").flatMap(Precision.init) ?? .standard
    private var recognizer: Recognizer?
    private let microphone = Microphone()
    private var session: ListeningSession?
    private let launched = Date.now
    private var heldSince: ContinuousClock.Instant?
    /// Too short to be speech, such as a press meant for something else.
    private var wasTap = false
    private var settingUp: Task<Bool, Never>?
    /// Keeps macOS from slowing the app down while it works behind other apps.
    private var activity: (any NSObjectProtocol)?

    init(project: URL, folder: URL) {
        self.project = project
        self.folder = folder
        download = ModelDownload(folder: project.appending(path: "models"))
        if !download.hasFull { precision = .standard }
    }

    var canRecordVoice: Bool { state == .ready || state == .needsVoice }

    func load() async {
        guard download.isDone else {
            state = .needsModels
            return
        }
        state = .loading
        do {
            let models = project.appending(path: "models")
            let recognizer: Recognizer, session: ListeningSession
            if UserDefaults.standard.bool(forKey: "onlyDiCoW") {  // A test: no Parakeet.
                recognizer = try await loadRecognizer()
                session = try await ListeningSession(folder: folder, models: models) { clip, speakers in
                    let rate = Double(AudioClip.sampleRate)
                    return await recognizer.text(of: clip.samples, speakers: speakers.map {
                        Speech(isMe: $0.isMe, start: Double($0.range.lowerBound) / rate, end: Double($0.range.upperBound) / rate)
                    })
                }
            } else {
                async let loading = loadRecognizer()
                session = try await ListeningSession(folder: folder, models: models)
                recognizer = try await loading
            }
            self.recognizer = recognizer
            self.session = session
            log.notice("loaded in \(Date.now.timeIntervalSince(self.launched), format: .fixed(precision: 1)) s")
            state = await session.isEnrolled ? .ready : .needsVoice
        } catch {
            log.error("load failed: \(error, privacy: .public)")
            say("\(error)", remedy: .tryAgain)
            state = .failed
        }
    }

    func getModels() async {
        guard state == .needsModels else { return }
        problem = nil
        do {
            try await download.get()
            await load()
        } catch is CancellationError {
        } catch {
            problem = explain(error)
        }
    }

    private func explain(_ error: any Error) -> String {
        log.error("download failed: \(error, privacy: .public)")
        return error is URLError ? "The download stopped. Check the internet connection." : "\(error)"
    }

    private func loadRecognizer() async throws -> Recognizer {
        let folder = try await download.dicow(precision)
        let recognizer = try await Task.detached { try Recognizer(folder: folder) }.value
        await recognizer.warmUp()
        return recognizer
    }

    /// Downloads the full model first if it is not here. Dictating goes on meanwhile, and choosing standard again cancels.
    func use(_ precision: Precision) async {
        if precision == .standard, precision == self.precision { return download.cancel() }
        if precision == .full, !download.hasFull {
            do {
                try await download.getFull()
            } catch is CancellationError {
                return
            } catch {
                return say(explain(error))
            }
            while state == .listening || state == .transcribing { try? await Task.sleep(for: .milliseconds(300)) }
        }
        guard canRecordVoice, precision != self.precision else { return }
        let before = (state: state, precision: self.precision)
        state = .loading
        recognizer = nil  // Before the next one loads, so they are never both in memory.
        self.precision = precision
        do {
            recognizer = try await loadRecognizer()
        } catch {
            log.error("switching failed: \(error, privacy: .public)")
            self.precision = before.precision
            recognizer = try? await loadRecognizer()
            say("\(error)")
        }
        UserDefaults.standard.set(self.precision.rawValue, forKey: "precision")
        state = recognizer == nil ? .failed : before.state
    }

    /// The shortcut: starts a dictation, or stops it and types.
    func toggle() {
        switch state {
        case .ready: Task { await start() }
        case .listening: Task { await stop() }
        default: explainWhyNot()
        }
    }

    private func explainWhyNot() {
        log.notice("asked to start while \(String(describing: self.state), privacy: .public)")
        switch state {
        case .loading: notify("Still loading.", nil)
        case .failed: notify(problem ?? "Not working.", .tryAgain)
        default: break  // Needs setting up, and then that window opens.
        }
    }

    private func say(_ problem: String, remedy: Remedy? = nil) {
        self.problem = problem
        notify(problem, remedy)
    }

    /// Push to talk: listens while held, and types on release.
    func hold() {
        guard state == .ready else { return explainWhyNot() }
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

    /// Listens while I read the script, until it has heard enough. Returns whether my voice is set up.
    func setUpVoice() async -> Bool {
        guard canRecordVoice, let session else { return false }
        let task = Task { await setUpVoice(session) }
        settingUp = task
        return await task.value
    }

    func cancelVoice() {
        guard state == .startingMicrophone || state == .recordingVoice, let settingUp else { return }
        settingUp.cancel()
        Task { await microphone.stop() }
    }

    private func setUpVoice(_ session: ListeningSession) async -> Bool {
        let before = state
        problem = nil
        state = .startingMicrophone
        do {
            let sound = try await sound()
            reading = ReadAlong(script: Self.script)
            state = .recordingVoice
            let clip = try await session.readAloud(Self.script, from: sound) { reading in
                Task { @MainActor in self.reading = reading }
            }
            if playsInstead == nil { await microphone.stop() }
            state = .checkingVoice
            try await session.enroll(clip)
            state = .ready
            log.notice("voice set up: \(clip.duration, format: .fixed(precision: 1)) s, \(self.reading.read) of \(self.reading.words.count) words")
            return true
        } catch {
            if !(error is CancellationError) {
                log.error("voice setup: \(error, privacy: .public)")
                problem = "\(error)"
            }
            await microphone.stop()
            reading = ReadAlong(script: Self.script)
            state = before
            return false
        }
    }

    /// When my voice was set up.
    var voiceDate: Date? {
        _ = state  // It can be set up again.
        return try? folder.appending(path: "voice.json").resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    /// Notices when the permission is given, however that happens.
    func watchPermission() async {
        while !Typing.isAllowed { try? await Task.sleep(for: .seconds(1)) }
        canType = true
    }

    func copyLastText() {
        guard let lastText else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lastText, forType: .string)
        problem = nil
    }

    private func start() async {
        guard let session else { return }
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Dictating")
        problem = nil
        state = .startingMicrophone
        do {
            liveText = ""
            hearsSomeoneElse = false
            let show: @Sendable (LiveText.Update) -> Void = { update in
                Task { @MainActor in
                    self.liveText = update.text
                    self.hearsSomeoneElse = update.isSomeoneElse
                }
            }
            try await session.listen(to: sound(), level: { loudness in
                Task { @MainActor in self.level = min(max(Double(loudness + 55) / 30, 0), 1) }
            }, live: showsLiveText || tellsVoicesApart ? show : nil, words: showsLiveText)
            state = .listening
        } catch { await recover(from: error) }
    }

    private func sound() async throws -> AsyncStream<[Float]> {
        if let playsInstead { return try play(playsInstead) }
        return try await microphone.start()
    }

    private func stop(discarding: Bool = false) async {
        guard state == .listening, let session else { return }
        defer { endActivity() }
        let stopped = ContinuousClock.now
        let target = NSWorkspace.shared.frontmostApplication?.processIdentifier
        state = .transcribing
        if playsInstead == nil { await microphone.stop() }
        do {
            if discarding {
                _ = try await session.finish()
                await session.recover()
                notify("Hold to talk.", nil)
                state = .ready
                return
            }
            let text = try await transcribe(session, since: stopped)
            if !text.isEmpty { await deliver(text, to: target) }
            log.notice("outcome: \(self.problem ?? "typed", privacy: .public)")
            _ = try await session.settle()
            state = .ready
        } catch { await recover(from: error) }
    }

    private func transcribe(_ session: ListeningSession, since stopped: ContinuousClock.Instant) async throws -> String {
        let heard = try await session.finish()
        let voices = heard.speakers.map { "\($0.isMe ? "me" : "other") \($0.match.map { String(format: "%.2f", $0) } ?? "too short")" }
        log.notice("""
            heard \(heard.clip.duration, format: .fixed(precision: 1)) s at \(heard.clip.loudness, format: .fixed(precision: 0)) dB, \
            voices: \(voices.joined(separator: ", "), privacy: .public)
            """)
        guard heard.speakers.contains(where: \.isMe) else {
            if heard.speakers.isEmpty { say("Heard nothing.") } else { say("Did not recognize your voice.", remedy: .setUpVoice) }
            try keep(heard, text: "", wait: 0)
            return ""
        }
        guard let recognizer else { throw DictationError(description: "Not loaded.") }
        let rate = Double(AudioClip.sampleRate)
        let speakers = heard.speakers.flatMap { speaker in
            speaker.ranges.map { Speech(isMe: speaker.isMe, start: Double($0.lowerBound) / rate, end: Double($0.upperBound) / rate) }
        }
        // DiCoW writes no capitals or punctuation. Parakeet does, and runs beside it on the Neural Engine.
        async let rough = try? session.roughText(of: heard)
        let words = await recognizer.text(of: heard.clip.samples, speakers: speakers)
        let text = punctuate(words, like: await rough ?? "")
        if text.isEmpty { say("Could not make out any words.") }
        try keep(heard, text: text, wait: (ContinuousClock.now - stopped) / .seconds(1))
        return text
    }

    private func deliver(_ text: String, to target: pid_t?) async {
        lastText = text
        canType = Typing.isAllowed
        if !canType {
            say("Typing is not allowed yet.", remedy: .allowTyping)
        } else if let front = NSWorkspace.shared.frontmostApplication?.processIdentifier,
            front != target || (playsInstead != nil && front != getpid())  // A rehearsal only types into itself.
        {
            say("You switched apps.", remedy: .copyText)
        } else {
            await Typing.type(text + " ")
        }
    }

    /// Reads a recording as if someone were setting up their voice. Returns how many words lit up, over time.
    func rehearseVoice(_ clip: URL) async -> (isSetUp: Bool, steps: [Int], progress: Double) {
        playsInstead = clip
        defer { playsInstead = nil }
        var steps: [Int] = []
        let watching = Task {
            while !Task.isCancelled {
                if state == .recordingVoice, steps.last != reading.read { steps.append(reading.read) }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        let isSetUp = await setUpVoice()
        watching.cancel()
        return (isSetUp, steps, reading.progress)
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
        log.error("stopped: \(error, privacy: .public)")
        say("\(error)")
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
    /// Looks like this, for taking pictures of the screens. Nothing is listening.
    func pretend(_ state: State, level: Double = 0, liveText: String = "", wordsRead: Int = 0) {
        self.state = state
        self.level = level
        self.liveText = liveText
        showsLiveText = !liveText.isEmpty
        reading = ReadAlong(script: Self.script)
        reading.hear(reading.words.prefix(wordsRead).joined(separator: " "), speech: Double(wordsRead) / 3, quiet: 0)
    }

    /// Runs recordings through the same steps as a dictation, without the microphone or typing.
    func check(_ clips: [URL], enrollment: URL?) async throws {
        if let enrollment, let session {
            let clip = try AudioClip(contentsOf: enrollment)
            try await session.enroll(clip[0..<10 * AudioClip.sampleRate])
            state = .ready
        }
        guard let session else { throw DictationError(description: problem ?? "Not loaded.") }
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Checking")
        defer { endActivity() }
        for clip in clips {
            liveText = ""
            let began = ContinuousClock.now
            let show: @Sendable (LiveText.Update) -> Void = { update in
                Task { @MainActor in
                    if update.text != self.liveText { print("  live \(ContinuousClock.now - began) took \(update.took): \(update.text)") }
                    if update.isSomeoneElse != self.hearsSomeoneElse {
                        print("  \(update.isSomeoneElse ? "someone else" : "me") from \(ContinuousClock.now - began)")
                    }
                    self.liveText = update.text
                    self.hearsSomeoneElse = update.isSomeoneElse
                }
            }
            try await session.listen(
                to: play(clip), live: showsLiveText || tellsVoicesApart ? show : nil, words: showsLiveText)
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

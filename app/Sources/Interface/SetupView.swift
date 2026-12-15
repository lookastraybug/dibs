import LiveListening
import SwiftUI

/// The steps of the setup window, one decision each.
@Observable
final class Setup {
    enum Step: Int, CaseIterable { case welcome, download, shortcut, talking, indicator, voice, tryIt }

    let dictation: Dictation
    /// One step on its own: the voice from Settings, or trying Dibs once the download is done.
    private(set) var only: Step?
    var isOnlyVoice: Bool { only != nil }
    var step = Step.welcome {
        didSet { dictation.isTrying = step == .tryIt }
    }
    private(set) var isVoiceDone = false
    @ObservationIgnored var close: () -> Void = {}

    init(dictation: Dictation) { self.dictation = dictation }

    func open(only: Step?) {
        if let only {
            step = only
        } else if self.only != nil {
            step = .welcome
        }
        self.only = only
        dictation.isTrying = step == .tryIt
    }

    /// A step that is already done is passed over.
    private func applies(_ step: Step) -> Bool {
        switch step {
        case .download: !dictation.download.isDone || dictation.download.progress != nil
        case .voice: dictation.voiceDate == nil || isVoiceDone
        default: true
        }
    }

    func next() {
        guard !isOnlyVoice else { return close() }
        guard let later = Step.allCases.first(where: { $0.rawValue > step.rawValue && applies($0) }) else { return close() }
        step = later
    }

    func back() {
        dictation.cancelVoice()
        if let earlier = Step.allCases.last(where: { $0.rawValue < step.rawValue && ($0 == .voice || applies($0)) }) { step = earlier }
    }

    func readAloud() async {
        guard await dictation.setUpVoice() else { return }
        isVoiceDone = true
        try? await Task.sleep(for: .seconds(1.2))
        if step == .voice { next() }
    }

    /// The choice before or after the chosen one, for the arrow keys.
    func move(by steps: Int, in preferences: Preferences) {
        func moved<Choice: CaseIterable & Equatable>(_ choice: Choice) -> Choice {
            let all = Array(Choice.allCases)
            guard let index = all.firstIndex(of: choice), all.indices.contains(index + steps) else { return choice }
            return all[index + steps]
        }
        switch step {
        case .shortcut: preferences.trigger = moved(preferences.trigger)
        case .talking: preferences.talking = moved(preferences.talking)
        case .indicator: preferences.display = moved(preferences.display)
        default: break
        }
    }

    /// Looks like the voice is set up, for taking pictures.
    func pretend(voiceDone: Bool) { isVoiceDone = voiceDone }
}

extension Dictation {
    /// The models are not here and not on their way, so the download has to be started (again).
    fileprivate var needsDownload: Bool { state == .needsModels && download.progress == nil && !download.isDone }
    fileprivate var isHearingVoice: Bool { [.startingMicrophone, .recordingVoice, .checkingVoice].contains(state) }
    fileprivate var downloadLabel: String { "Download \(ModelDownload.size.formatted(.byteCount(style: .file)))" }
}

extension Preferences {
    /// The chosen shortcut as keys to draw. None for the trackpad.
    fileprivate var keycaps: [String]? {
        guard trigger != .trackpad, let key = keys.last else { return nil }
        return key == .optionSpace ? ["⌥", "Space"] : [key.label]
    }
}

struct SetupView: View {
    let setup: Setup
    @Bindable var preferences: Preferences

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch setup.step {
                case .welcome: Welcome()
                case .download: DownloadStep(dictation: setup.dictation)
                case .shortcut: ShortcutStep(preferences: preferences)
                case .talking: TalkingStep(preferences: preferences)
                case .indicator: IndicatorStep(preferences: preferences)
                case .voice: VoiceStep(setup: setup)
                case .tryIt: TryStep(dictation: setup.dictation, preferences: preferences)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            buttons
        }
        .controlSize(.large)
        .padding(24)
        .frame(width: 560, height: 400)
        .modifier(WindowBackground())
        .themed(preferences.theme)
        .animation(.easeInOut(duration: 0.2), value: setup.step)
    }

    /// The same row on every step: Back on the left, the one main button on the right. Return presses it, Escape goes back.
    private var buttons: some View {
        HStack {
            if setup.step != .welcome, !setup.isOnlyVoice {
                Button("Back", action: setup.back).themedButton().keyboardShortcut(.cancelAction)
            }
            Spacer()
            if let main {
                Button(main.title, action: main.action).themedButton(isMain: main.title != "Start Over").keyboardShortcut(main.title == "Start Over" ? nil : .defaultAction).disabled(!main.isOn)
            }
            if setup.step == .welcome { Spacer() }  // Nothing to go back to, so it sits in the middle.
        }
        .frame(height: 32)
    }

    private var main: (title: String, isOn: Bool, action: () -> Void)? {
        let dictation = setup.dictation
        let download: (String, Bool, () -> Void) = (dictation.downloadLabel, true, { Task { await dictation.getModels() } })
        switch setup.step {
        case .welcome: return ("Get Started", true, setup.next)
        case .download:
            if dictation.download.progress != nil { return ("Continue in Background", true, setup.next) }
            return dictation.download.isDone ? ("Next", true, setup.next) : download
        case .shortcut, .talking, .indicator: return ("Next", true, setup.next)
        case .voice:
            if setup.isVoiceDone || dictation.state == .checkingVoice { return nil }
            // Starting again: the words come back, and listening starts by itself.
            if dictation.isHearingVoice { return ("Start Over", true, dictation.cancelVoice) }
            if !dictation.canSetUpVoice {
                if dictation.needsDownload { return download }
                if dictation.state == .failed { return ("Try Again", true, { Task { await dictation.load() } }) }
                if dictation.listeningFailed { return ("Try Again", true, { Task { await dictation.loadListeningAgain() } }) }
                return nil
            }
            if dictation.problem == ListeningError.microphoneDenied.description || dictation.problem == nil { return nil }
            return ("Try Again", true, { Task { await setup.readAloud() } })
        case .tryIt:
            if !dictation.canType { return ("Allow…", true, Typing.askPermission) }
            if dictation.needsDownload { return download }
            if dictation.state == .needsModels || dictation.state == .loading { return ("Continue in Background", true, setup.close) }
            return ("Done", true, setup.close)
        }
    }
}

/// A step: its title, at the same height on every step, and below it one area of a fixed size for what the step holds.
private struct Page<Title: View, Content: View>: View {
    let title: Title
    let content: Content
    @Environment(\.theme) private var theme

    init(@ViewBuilder title: () -> Title, @ViewBuilder content: () -> Content) {
        self.title = title()
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 24) {
            title
                .font(theme.font(.heading).weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(height: 30)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 12) { content }
                .frame(maxWidth: .infinity)
                .frame(height: 144, alignment: .top)
        }
    }
}

extension Page where Title == Text {
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(title: { Text(title) }, content: content)
    }
}

private struct Welcome: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 24) {
            Mark(size: 120).accessibilityHidden(true)
            Text("Dibs").font(theme.font(.hero).weight(.bold)).accessibilityAddTraits(.isHeader)
        }
    }
}

private struct DownloadStep: View {
    let dictation: Dictation

    var body: some View {
        Page("Speech models") { DownloadBar(dictation: dictation) }
    }
}

/// Empty before the download, so nothing moves when it starts. Under it how far it is, or what went wrong.
private struct DownloadBar: View {
    let dictation: Dictation

    var body: some View {
        let progress = dictation.download.progress
        ThemedProgress(value: progress ?? (dictation.needsDownload ? 0 : 1)).frame(width: 300).padding(.top, 8)
        if let progress {
            Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit().foregroundStyle(.secondary)
        } else if dictation.needsDownload, let problem = dictation.problem {
            Problem(text: problem)
        }
    }
}

/// Something went wrong, and what to do about it.
private struct Problem: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: Choices

private struct ShortcutStep: View {
    @Bindable var preferences: Preferences
    @State private var isGlobeFree = GlobeKey.isFree

    var body: some View {
        Page("Shortcut") {
            Cards(Trigger.allCases, selection: $preferences.trigger) { trigger in
                switch trigger {
                case .keyboard: Keys(["⌥", "Space"])
                case .fn: Keys(["🌐 fn"])
                case .custom: Keys(preferences.customKey.map { [$0.label] } ?? ["?"])
                case .trackpad: Image(systemName: "rectangle.and.hand.point.up.left.filled").font(.system(size: 24)).foregroundStyle(.tint)
                }
            } label: {
                switch $0 {
                case .keyboard: "Option Space"
                case .fn: "Globe key"
                case .custom: "Your keys"
                case .trackpad: "Trackpad press"
                }
            }
            HStack(spacing: 10) {
                if preferences.trigger == .custom {
                    KeyRecorder(preferences: preferences)
                } else if preferences.trigger == .trackpad {
                    Switch("Only in text fields", $preferences.onlyInTextFields)
                } else if preferences.trigger == .fn, !isGlobeFree {
                    Text("macOS uses 🌐 too")
                    Button("Keyboard Settings…", action: GlobeKey.openSettings).themedButton()
                }
            }
            .controlSize(.regular)
            .frame(height: 24)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in isGlobeFree = GlobeKey.isFree }
    }
}

private struct TalkingStep: View {
    @Bindable var preferences: Preferences

    var body: some View {
        Page("Talk mode") {
            Cards(Talking.allCases, selection: $preferences.talking) { TalkPreview(talking: $0, keys: preferences.keycaps) } label: { $0.label }
        }
    }
}

private struct IndicatorStep: View {
    @Bindable var preferences: Preferences

    var body: some View {
        Page("Listening indicator") {
            Cards(Display.allCases, selection: $preferences.display) { IndicatorPreview(display: $0).scaleEffect(1.5) } label: { $0.label }
        }
    }
}

/// A row of choices as cards, each showing what it does. Every card is as wide as the next, on every step.
private struct Cards<Value: Hashable, Preview: View>: View {
    let values: [Value]
    @Binding var selection: Value
    @ViewBuilder let preview: (Value) -> Preview
    let label: (Value) -> String
    @Environment(\.theme) private var theme

    init(_ values: [Value], selection: Binding<Value>, @ViewBuilder preview: @escaping (Value) -> Preview, label: @escaping (Value) -> String) {
        self.values = values
        _selection = selection
        self.preview = preview
        self.label = label
    }

    var body: some View {
        HStack(spacing: 10) {
            ForEach(values, id: \.self) { value in
                let isChosen = value == selection, accent = Color(theme.colors.accent)
                let shape = RoundedRectangle(cornerRadius: theme == .sky ? 8 : 12)
                Button { selection = value } label: {
                    VStack(spacing: 8) {
                        preview(value).frame(height: 52)
                        Text(label(value)).font(.callout).fontWeight(isChosen ? .semibold : .regular).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .padding(.vertical, 12)
                    .frame(width: 120)
                    .background {
                        shape.fill(Color(theme.colors.surface).opacity(theme == .native ? 0.6 : 1))
                        if isChosen { shape.fill(accent.opacity(0.1)) }
                    }
                    .overlay { shape.strokeBorder(isChosen ? accent : Color(theme.colors.hairline), lineWidth: isChosen ? 2 : 1) }
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label(value))
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
    }
}

private struct Keys: View {
    let keys: [String]
    var isDown = false
    @Environment(\.theme) private var theme

    init(_ keys: [String], isDown: Bool = false) {
        self.keys = keys
        self.isDown = isDown
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .frame(minWidth: 30, minHeight: 28)
                    .background {
                        shape.fill(Color(theme.colors.background))
                            .overlay { if isDown { shape.fill(Color(theme.colors.accent).opacity(0.35)) } }
                            .overlay { shape.strokeBorder(Color(theme.colors.hairline)) }
                            .shadow(color: .black.opacity(0.12), radius: 0, y: isDown ? 0 : 1)
                    }
                    .offset(y: isDown ? 1 : 0)
            }
        }
    }
}

/// My shortcut held down for as long as I talk, or tapped once to start and once to stop. The bars move while Dibs listens.
private struct TalkPreview: View {
    let talking: Talking
    let keys: [String]?
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { time in
            let seconds = time.date.timeIntervalSinceReferenceDate
            let phase = still ? 0.3 : seconds.truncatingRemainder(dividingBy: 3) / 3
            let isDown = talking == .hold ? phase < 0.7 : phase < 0.06 || (phase > 0.6 && phase < 0.66)
            let isListening = talking == .hold ? isDown : phase < 0.63
            VStack(spacing: 8) {
                if let keys {
                    Keys(keys, isDown: isDown).minimumScaleFactor(0.7).frame(maxWidth: 104)
                } else {
                    Image(systemName: "rectangle.and.hand.point.up.left\(isDown ? ".filled" : "")")
                        .font(.system(size: 22))
                        .foregroundStyle(isDown ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .frame(height: 28)
                }
                HStack(spacing: 3) {
                    ForEach(0..<5, id: \.self) { bar in
                        let height = isListening ? 5 + 7 * (still ? 0.6 : 0.5 + 0.5 * sin(seconds * 9 + Double(bar) * 1.7)) : 3
                        Capsule().fill(isListening ? Color(theme.colors.accent) : Color(theme.colors.secondary).opacity(0.4)).frame(width: 3, height: height)
                    }
                }
                .frame(height: 12)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Voice, typing, trying

/// Waits until Dibs can hear, counts down, then shows the words. Listening is already on by then.
struct VoiceStep: View {
    let setup: Setup
    /// Pictures of the screens catch one number of the countdown.
    static var pictureCount: Int?
    @State private var phase = Phase.waiting
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    enum Phase: Equatable { case waiting, title, count(Int), reading }

    var body: some View {
        let dictation = setup.dictation
        let isReady = dictation.canSetUpVoice || setup.isVoiceDone
        let isRefused = dictation.problem == ListeningError.microphoneDenied.description
        let isListening = dictation.state == .recordingVoice && dictation.hearsSound
        // After a take, the words stay to read again.
        let isAfter = setup.isVoiceDone || dictation.state == .checkingVoice
            || (dictation.canSetUpVoice && dictation.problem != nil && !isRefused && !dictation.listeningFailed)
        let shown: Phase = isAfter ? .reading : isListening ? phase : .waiting
        ZStack {
            switch shown {
            case .waiting: Page("Getting ready to hear you") { waiting }
            case .title: countdown(nil)
            case .count(let number): countdown(number)
            case .reading: words
            }
        }
        .transition(.opacity)
        .animation(still ? nil : .easeInOut(duration: 0.3), value: shown)
        .task { await dictation.askForMicrophone() }
        .task(id: isListening) {
            guard isListening else { return phase = .waiting }
            if let number = Self.pictureCount { return phase = .count(number) }
            if dictation.isPretend { return phase = .reading }
            phase = .title
            try? await Task.sleep(for: .seconds(1.2))
            for number in [3, 2, 1] where !Task.isCancelled {
                phase = .count(number)
                try? await Task.sleep(for: .seconds(0.8))
            }
            if !Task.isCancelled { phase = .reading }
        }
        // Listening starts by itself whenever Dibs is ready and nothing is wrong.
        .task(id: isReady && !setup.isVoiceDone && !dictation.isHearingVoice && dictation.state != .checkingVoice && dictation.problem == nil) {
            guard dictation.canSetUpVoice, !setup.isVoiceDone, !dictation.isHearingVoice, dictation.state != .checkingVoice, dictation.problem == nil else { return }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            Task { await setup.readAloud() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            dictation.microphoneMayBeAllowed()
        }
    }

    private func countdown(_ number: Int?) -> some View {
        VStack(spacing: 20) {
            Text("Read this out loud").font(theme.font(.heading).weight(.semibold)).accessibilityAddTraits(.isHeader)
            ZStack {
                if let number {
                    Text("\(number)")
                        .font(theme.font(.count).weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color(theme.colors.accent))
                        .id(number)
                        .transition(still ? .opacity : .opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .frame(height: 70)
            .animation(still ? nil : .easeOut(duration: 0.25), value: number)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var words: some View {
        let dictation = setup.dictation
        return VStack(spacing: 24) {
            script
                .font(theme.font(.script))
                .lineSpacing(theme == .native ? 8 : 6)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeOut(duration: 0.2), value: dictation.reading.read)
                .accessibilityLabel(Dictation.script)
            ZStack { below }.frame(maxWidth: .infinity).frame(height: 36)  // Keeps its room while it is empty.
        }
        .frame(maxHeight: .infinity)
    }

    /// How far the models for the voice are, or what stopped them.
    @ViewBuilder private var waiting: some View {
        let dictation = setup.dictation
        if dictation.problem == ListeningError.microphoneDenied.description {
            Problem(text: "No access to the microphone.")
            Button("Open System Settings…") {
                if let page = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") { NSWorkspace.shared.open(page) }
            }
            .themedButton()
        } else if let problem = dictation.problem {
            Problem(text: problem)
        } else if let progress = dictation.download.listeningProgress, progress < 1 {
            ThemedProgress(value: progress).frame(width: 300).padding(.top, 8)
            Text(progress.formatted(.percent.precision(.fractionLength(0)))).foregroundStyle(.secondary).monospacedDigit()
        } else if !dictation.needsDownload {
            ProgressView().controlSize(.small).padding(.top, 8)
        }
    }

    /// The sound while listening. The words show how far the reading is. A problem shows in its place.
    @ViewBuilder private var below: some View {
        let dictation = setup.dictation
        if setup.isVoiceDone {
            Label("Got it", systemImage: "checkmark").font(theme.font(.headline))
        } else if dictation.isHearingVoice {
            Waveform(level: dictation.level).accessibilityLabel("Listening")
        } else if let problem = dictation.problem {
            Problem(text: problem).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Each word turns dark once it is heard.
    private var script: Text {
        let reading = setup.dictation.reading
        var text = AttributedString()
        for (index, word) in reading.words.enumerated() {
            var part = AttributedString(word + " ")
            part.foregroundColor = index < reading.read || setup.isVoiceDone ? Color(theme.colors.text) : Color(theme.colors.secondary).opacity(0.7)
            text += part
        }
        return Text(text)
    }
}

/// The last few moments of sound, newest on the right.
private struct Waveform: View {
    let level: Double
    @State private var levels = Array(repeating: 0.0, count: 36)
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 3) {
            ForEach(levels.indices, id: \.self) { index in
                Capsule().fill(Color(theme.colors.accent)).frame(width: 3, height: 3 + 25 * levels[index])
            }
        }
        .frame(height: 28)
        .animation(.linear(duration: 0.08), value: levels)
        .onChange(of: level) { _, new in
            levels.removeFirst()
            levels.append(new)
        }
        .onAppear {
            // A picture of the screen has one steady level. It looks like speech instead.
            if level > 0 { levels = levels.indices.map { level * (0.3 + 0.7 * abs(sin(Double($0) * 0.9))) } }
        }
    }
}

/// First the permission, then a try. What Dibs hears shows here instead of being typed.
private struct TryStep: View {
    let dictation: Dictation
    let preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        if !dictation.canType {
            Page("Let Dibs type for you") {}
        } else if dictation.needsDownload {
            DownloadStep(dictation: dictation)
        } else if dictation.state == .needsModels || dictation.state == .loading {
            Page("Finishing download") { DownloadBar(dictation: dictation) }
        } else {
            Page {
                HStack(spacing: 8) {
                    if let keys = preferences.keycaps {
                        Text(preferences.talking == .hold ? "Hold" : "Press")
                        Keys(keys)
                    } else {
                        Text("Press and hold the trackpad")
                    }
                    Text("and say something")
                }
            } content: {
                heard
            }
        }
    }

    @ViewBuilder private var heard: some View {
        switch dictation.state {
        case .startingMicrophone, .listening:
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { bar in
                    Capsule().fill(.tint).frame(width: 4, height: 6 + 24 * dictation.level * (bar.isMultiple(of: 2) ? 1 : 0.6))
                }
            }
            .frame(height: 32)
            .animation(.easeOut(duration: 0.1), value: dictation.level)
        case .transcribing: ProgressView().controlSize(.small).frame(height: 32)
        default:
            if let text = dictation.lastText {
                Text(text).font(theme.font(.script)).multilineTextAlignment(.center).lineLimit(3)
            } else if let problem = dictation.problem {
                Problem(text: problem)
            }
        }
    }
}

import SwiftUI

/// The steps of the setup window, one decision each.
@Observable
final class Setup {
    enum Step: Int, CaseIterable { case welcome, download, shortcut, talking, indicator, voice, tryIt }

    let dictation: Dictation
    /// Only the voice, from Settings.
    private(set) var isOnlyVoice = false
    var step = Step.welcome {
        didSet { dictation.isTrying = step == .tryIt }
    }
    private(set) var isVoiceDone = false
    @ObservationIgnored var close: () -> Void = {}

    init(dictation: Dictation) { self.dictation = dictation }

    func open(onlyVoice: Bool) {
        if onlyVoice {
            step = .voice
        } else if isOnlyVoice {
            step = .welcome
        }
        isOnlyVoice = onlyVoice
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
}

struct SetupView: View {
    let setup: Setup
    @Bindable var preferences: Preferences

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 20) {
                switch setup.step {
                case .welcome: Welcome(setup: setup)
                case .download: DownloadStep(setup: setup)
                case .shortcut: ShortcutStep(preferences: preferences)
                case .talking: TalkingStep(preferences: preferences)
                case .indicator: IndicatorStep(preferences: preferences)
                case .voice: VoiceStep(setup: setup)
                case .tryIt: TryStep(dictation: setup.dictation, preferences: preferences)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if setup.step != .welcome { buttons }
        }
        .controlSize(.large)
        .padding(24)
        .frame(width: 560, height: 400)
        .modifier(WindowBackground())
        .themed(preferences.theme)
        .animation(.easeInOut(duration: 0.2), value: setup.step)
    }

    private var buttons: some View {
        HStack {
            if !setup.isOnlyVoice { Button("Back", action: setup.back).themedButton().keyboardShortcut(.cancelAction) }
            Spacer()
            switch setup.step {
            case .shortcut, .talking, .indicator: Button("Next", action: setup.next).themedButton(isMain: true).keyboardShortcut(.defaultAction)
            case .download:
                let dictation = setup.dictation
                if dictation.download.progress != nil {
                    Button("Continue in Background", action: setup.next).themedButton()
                } else if dictation.download.isDone {
                    Button("Next", action: setup.next).themedButton(isMain: true).keyboardShortcut(.defaultAction)
                }
            case .tryIt where setup.dictation.canType && setup.dictation.state != .needsModels && setup.dictation.state != .loading:
                Button("Done", action: setup.close).themedButton(isMain: true).keyboardShortcut(.defaultAction)
            default: EmptyView()
            }
        }
        .frame(height: 32)
    }
}

private struct Welcome: View {
    let setup: Setup
    @Environment(\.theme) private var theme

    var body: some View {
        AppIcon().frame(width: 128, height: 128).accessibilityHidden(true)
        Text("Dibs").font(theme.font(.title).weight(.semibold)).accessibilityAddTraits(.isHeader)
        Button("Get Started", action: setup.next).themedButton(isMain: true).keyboardShortcut(.defaultAction).padding(.top, 8)
    }
}

private struct DownloadStep: View {
    let setup: Setup
    @Environment(\.theme) private var theme

    var body: some View {
        let dictation = setup.dictation, download = dictation.download
        Text("Speech models").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
        Group {
            if let progress = download.progress {
                VStack(spacing: 8) {
                    ThemedProgress(value: progress).frame(width: 300, height: 6)
                    Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit().foregroundStyle(.secondary)
                }
            } else if download.isDone {
                Label("Downloaded", systemImage: "checkmark").font(theme.font(.headline))
            } else {
                VStack(spacing: 12) {
                    Button("Download \(ModelDownload.size.formatted(.byteCount(style: .file)))") { Task { await dictation.getModels() } }
                        .themedButton(isMain: true)
                        .keyboardShortcut(.defaultAction)
                    if let problem = dictation.problem { Text(problem).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                }
            }
        }
        .frame(height: 70)
    }
}

// MARK: Choices

private struct ShortcutStep: View {
    @Bindable var preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Shortcut").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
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
        Group {
            if preferences.trigger == .custom {
                KeyRecorder(preferences: preferences)
            } else if preferences.trigger == .fn, !GlobeKey.isFree {
                Button("Keyboard Settings…", action: GlobeKey.openSettings).themedButton()
            }
        }
        .controlSize(.regular)
        .frame(height: 24)
    }
}

private struct TalkingStep: View {
    @Bindable var preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Talk mode").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
        Cards(Talking.allCases, selection: $preferences.talking) { TalkPreview(talking: $0) } label: { $0.label }.frame(width: 360)
    }
}

private struct IndicatorStep: View {
    @Bindable var preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Listening indicator").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
        Cards(Display.allCases, selection: $preferences.display) { IndicatorPreview(display: $0).scaleEffect(1.5) } label: { $0.label }
    }
}

/// A row of choices as cards, each showing what it does.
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
                let isChosen = value == selection
                let shape = RoundedRectangle(cornerRadius: theme == .sky ? 8 : 12)
                Button { selection = value } label: {
                    VStack(spacing: 8) {
                        preview(value).frame(height: 52)
                        Text(label(value)).font(.callout).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(shape.fill(Color(theme.colors.surface).opacity(theme == .native ? 0.6 : 1)))
                    .overlay { shape.strokeBorder(isChosen ? Color(theme.colors.accent) : Color(theme.colors.hairline), lineWidth: isChosen ? 2 : 1) }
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
    @Environment(\.theme) private var theme
    init(_ keys: [String]) { self.keys = keys }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 8)
                    .frame(minWidth: 30, minHeight: 28)
                    .background(RoundedRectangle(cornerRadius: 6).fill(Color(theme.colors.background)))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(theme.colors.hairline)) }
                    .shadow(color: .black.opacity(0.12), radius: 0, y: 1)
            }
        }
    }
}

/// A key held down for as long as I talk, or tapped once to start and once to stop.
private struct TalkPreview: View {
    let talking: Talking
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: still)) { time in
            let phase = still ? 0.3 : time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3
            let isDown = talking == .hold ? phase < 0.7 : phase < 0.06 || (phase > 0.6 && phase < 0.66)
            let isListening = talking == .hold ? isDown : phase < 0.63
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(isDown ? Color(theme.colors.accent).opacity(0.4) : Color(theme.colors.background))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(theme.colors.hairline)) }
                    .frame(width: 56, height: 24)
                    .offset(y: isDown ? 1.5 : 0)
                Capsule().fill(isListening ? Color(theme.colors.accent) : Color(theme.colors.hairline)).frame(width: 40, height: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Voice, typing, trying

/// Laid out like the first version: the script large, and below it the one thing to do.
private struct VoiceStep: View {
    let setup: Setup
    @Environment(\.theme) private var theme

    var body: some View {
        let dictation = setup.dictation
        VStack(alignment: .leading, spacing: 20) {
            Text("Read this out loud, alone").font(theme.font(.body).weight(.medium)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).accessibilityAddTraits(.isHeader)
            script
                .font(theme.font(.script))
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
                .animation(.easeOut(duration: 0.2), value: dictation.reading.read)
                .accessibilityLabel(Dictation.script)
            if let problem = dictation.problem, dictation.download.progress == nil || dictation.state != .needsModels {
                Text(problem).fixedSize(horizontal: false, vertical: true)
            }
            bottom.frame(maxWidth: .infinity).frame(height: 44)
        }
    }

    @ViewBuilder private var bottom: some View {
        let dictation = setup.dictation
        if setup.isVoiceDone {
            Label("Got it", systemImage: "checkmark").font(theme.font(.headline))
        } else {
            switch dictation.state {
            case .recordingVoice, .checkingVoice: ThemedProgress(value: dictation.reading.progress).frame(height: 6)  // Fills with speech, not time.
            case .startingMicrophone: ProgressView().controlSize(.small)
            default:
                if dictation.canSetUpVoice {
                    Button("Start") { Task { await setup.readAloud() } }.themedButton(isMain: true).keyboardShortcut(.defaultAction)
                } else {
                    ProgressView().controlSize(.small)  // Its models are still on their way.
                }
            }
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

/// First the permission, then a try. What Dibs hears shows here instead of being typed.
private struct TryStep: View {
    let dictation: Dictation
    let preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        if !dictation.canType {
            Text("Let Dibs type for you").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
            Button("Allow…") { Typing.askPermission() }.themedButton(isMain: true).keyboardShortcut(.defaultAction)
        } else if dictation.state == .needsModels || dictation.state == .loading {
            Text("Finishing download").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
            VStack(spacing: 8) {
                ThemedProgress(value: dictation.download.progress ?? 1).frame(width: 300, height: 6)
                if let progress = dictation.download.progress {
                    Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit().foregroundStyle(.secondary)
                }
            }
        } else {
            HStack(spacing: 8) {
                if preferences.trigger == .trackpad {
                    Text("Press and hold the trackpad")
                } else {
                    Text(preferences.talking == .hold ? "Hold" : "Press")
                    Keys(keys)
                }
                Text("and say something")
            }
            .font(theme.font(.title))
            heard.frame(height: 80)
        }
    }

    private var keys: [String] {
        let key = preferences.keys.last ?? .optionSpace
        return key == .optionSpace ? ["⌥", "Space"] : [key.label]
    }

    @ViewBuilder private var heard: some View {
        switch dictation.state {
        case .startingMicrophone, .listening:
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { bar in
                    Capsule().fill(.tint).frame(width: 4, height: 6 + 24 * dictation.level * (bar.isMultiple(of: 2) ? 1 : 0.6))
                }
            }
            .animation(.easeOut(duration: 0.1), value: dictation.level)
        case .transcribing: ProgressView().controlSize(.small)
        default:
            if let text = dictation.lastText {
                Text(text).font(theme.font(.script)).multilineTextAlignment(.center).lineLimit(3)
            } else if let problem = dictation.problem {
                Text(problem).foregroundStyle(.secondary)
            }
        }
    }
}

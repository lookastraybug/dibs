import SwiftUI

/// The steps of the setup window. The models download in the background from the first one on.
@Observable
final class Setup {
    enum Step: Int, CaseIterable { case welcome, talk, look, voice, typing, tryIt }

    let dictation: Dictation
    /// Only the voice, from Settings.
    private(set) var isOnlyVoice = false
    var step = Step.welcome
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
    }

    func begin() {
        if dictation.state == .needsModels { Task { await dictation.getModels() } }
        next()
    }

    /// A step that is already done is passed over.
    private func applies(_ step: Step) -> Bool {
        switch step {
        case .voice: dictation.voiceDate == nil || isVoiceDone
        case .typing: !dictation.canType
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

    /// For pictures of the screens.
    func pretend(voiceDone: Bool) { isVoiceDone = voiceDone }
}

struct SetupView: View {
    let setup: Setup
    @Bindable var preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 0) {
            if setup.step != .welcome, !setup.isOnlyVoice { DownloadBar(dictation: setup.dictation).padding(.bottom, 16) }
            VStack(spacing: 20) {
                switch setup.step {
                case .welcome: Welcome(setup: setup)
                case .talk: TalkStep(preferences: preferences)
                case .look: LookStep(preferences: preferences)
                case .voice: VoiceStep(setup: setup)
                case .typing: TypingStep()
                case .tryIt: TryStep(dictation: setup.dictation, preferences: preferences)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if setup.step != .welcome { buttons }
        }
        .controlSize(.large)
        .padding(24)
        .frame(width: 540, height: 470)
        .modifier(WindowBackground())
        .themed(preferences.theme)
        .animation(.easeInOut(duration: 0.2), value: setup.step)
    }

    private var buttons: some View {
        HStack {
            if !setup.isOnlyVoice { Button("Back", action: setup.back).themedButton().keyboardShortcut(.cancelAction) }
            Spacer()
            switch setup.step {
            case .talk, .look: Button("Continue", action: setup.next).themedButton(isMain: true).keyboardShortcut(.defaultAction)
            case .tryIt: Button("Done", action: setup.close).themedButton(isMain: true).keyboardShortcut(.defaultAction)
            default: EmptyView()
            }
        }
    }
}

private struct Welcome: View {
    let setup: Setup
    @Environment(\.theme) private var theme

    var body: some View {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 112, height: 112).accessibilityHidden(true)
        Text("Dibs").font(theme.font(.title).weight(.semibold)).accessibilityAddTraits(.isHeader)
        Button("Get Started", action: setup.begin).themedButton(isMain: true).keyboardShortcut(.defaultAction).padding(.top, 12)
    }
}

/// How far the models are, on every step. They are needed only to dictate.
private struct DownloadBar: View {
    let dictation: Dictation
    @State private var isHovered = false

    var body: some View {
        let download = dictation.download
        HStack(spacing: 10) {
            if let progress = download.progress {
                ThemedProgress(value: progress).frame(height: 5)
                Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit().foregroundStyle(.secondary)
                Button("Cancel", systemImage: "xmark.circle.fill") { download.cancel() }
                    .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                    .opacity(isHovered ? 1 : 0).disabled(download.isPreparing)
            } else if dictation.state == .needsModels || dictation.state == .failed {
                if let problem = dictation.problem { Text(problem).foregroundStyle(.secondary).lineLimit(2) }
                Spacer()
                Button(dictation.problem == nil ? "Download \(ModelDownload.size.formatted(.byteCount(style: .file)))" : "Try Again") {
                    Task { if dictation.state == .failed { await dictation.load() } else { await dictation.getModels() } }
                }
                .themedButton().controlSize(.regular)
            } else if dictation.state == .loading {
                ProgressView().controlSize(.small)
            }
        }
        .font(.callout)
        .frame(height: 24)
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Speech models")
    }
}

// MARK: Choices

private struct TalkStep: View {
    @Bindable var preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        Text("How you talk").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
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
        Cards(Talking.allCases, selection: $preferences.talking) { TalkPreview(talking: $0) } label: { $0.label }
    }
}

private struct LookStep: View {
    @Bindable var preferences: Preferences
    @Environment(\.theme) private var theme

    var body: some View {
        Text("How it looks").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
        Cards(preferences.displays, selection: $preferences.display) { IndicatorPreview(display: $0).scaleEffect(1.5) } label: { $0.label }
        Cards(Theme.allCases, selection: $preferences.theme) { ThemePreview(look: $0) } label: { $0.label }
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

/// A small window in each theme's colors.
private struct ThemePreview: View {
    let look: Theme

    var body: some View {
        let colors = look.colors, shape = RoundedRectangle(cornerRadius: look == .sky ? 4 : 7)
        VStack(alignment: .leading, spacing: 5) {
            ForEach(0..<2, id: \.self) { _ in Capsule().fill(Color(colors.surface)).frame(height: 6) }
            Capsule().fill(look == .aqua ? AnyShapeStyle(LinearGradient(colors: [Color(colors.accent).mix(with: .white, by: 0.5), Color(colors.accent)], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color(colors.accent)))
                .frame(width: 30, height: 10)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(8)
        .frame(width: 76, height: 48)
        .background(shape.fill(Color(colors.background)))
        .overlay { shape.strokeBorder(Color(colors.hairline)) }
        .accessibilityHidden(true)
    }
}

// MARK: Voice, typing, trying

private struct VoiceStep: View {
    let setup: Setup
    @Environment(\.theme) private var theme

    var body: some View {
        let dictation = setup.dictation
        Text("Read this out loud, alone").font(theme.font(.headline))
        script
            .font(theme.font(.script))
            .lineSpacing(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .animation(.easeOut(duration: 0.2), value: dictation.reading.read)
            .accessibilityLabel(Dictation.script)
        if dictation.state != .needsModels || dictation.download.progress != nil, let problem = dictation.problem {
            Text(problem).fixedSize(horizontal: false, vertical: true)
        }
        Group {
            if setup.isVoiceDone {
                Label("Got it", systemImage: "checkmark").font(theme.font(.headline))
            } else {
                switch dictation.state {
                case .recordingVoice, .checkingVoice: ThemedProgress(value: dictation.reading.progress)  // Fills with speech, not time.
                case .startingMicrophone: ProgressView().controlSize(.small)
                default:
                    Button("Start") { Task { await setup.readAloud() } }
                        .themedButton(isMain: true)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!dictation.canSetUpVoice)
                }
            }
        }
        .frame(height: 32)
    }

    /// Each word turns dark once it is heard.
    private var script: Text {
        let reading = setup.dictation.reading
        var text = AttributedString()
        for (index, word) in reading.words.enumerated() {
            var part = AttributedString(word + " ")
            part.foregroundColor = index < reading.read || setup.isVoiceDone ? Color(theme.colors.text) : Color(theme.colors.secondary)
            text += part
        }
        return Text(text)
    }
}

private struct TypingStep: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Let Dibs type for you").font(theme.font(.title))
        Button("Open System Settings…") { Typing.askPermission() }.themedButton(isMain: true).keyboardShortcut(.defaultAction)
    }
}

/// Dibs types into this box like into any other.
private struct TryStep: View {
    let dictation: Dictation
    let preferences: Preferences
    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.theme) private var theme

    private var hint: String {
        if preferences.trigger == .trackpad { return "Press and hold the trackpad and say something" }
        let key = preferences.keys.last?.label ?? TalkKey.optionSpace.label
        return preferences.talking == .hold ? "Hold \(key) and say something" : "Press \(key) and say something"
    }

    var body: some View {
        Text("Try it").font(theme.font(.title)).accessibilityAddTraits(.isHeader)
        TextField(hint, text: $text, axis: .vertical)
            .lineLimit(5, reservesSpace: true)
            .textFieldStyle(.plain)
            .font(theme.font(.script))
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(theme.colors.surface)))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(isFocused ? Color(theme.colors.accent) : Color(theme.colors.hairline)) }
            .focused($isFocused)
            .disabled(!dictation.canType)
            .onAppear { isFocused = true }
    }
}

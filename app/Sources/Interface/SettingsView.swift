import SwiftUI

struct SettingsView: View {
    @Bindable var dictation: Dictation
    @Bindable var preferences: Preferences
    let login: LoginItem
    let setUpVoice: () -> Void
    let resize: (CGFloat) -> Void
    @State private var isGlobeFree = GlobeKey.isFree
    @State private var showsAbout = false
    @Environment(\.accessibilityReduceMotion) private var still

    private var theme: Theme { preferences.theme }

    var body: some View {
        VStack(spacing: 0) {
            Header(level: dictation.state == .listening ? dictation.level : 0)
            Group {
                if showsAbout { cards { SettingsGroup { About() } } } else { cards { groups } }
            }
            .transition(still ? .opacity : .opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            AboutLine(showsAbout: showsAbout) { show(about: !showsAbout) }
                .padding(.bottom, 14).padding(.top, theme == .native ? -6 : -8)
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { resize($0 + (theme == .sky ? 8 : 0)) }
        // The top stays in place while the window grows or shrinks.
        .frame(width: theme == .sky ? 424 : 440)
        .frame(maxHeight: .infinity, alignment: .top)
        .clipped()
        .modifier(WindowBackground())
        .themed(theme)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
            isGlobeFree = GlobeKey.isFree
        }
        .onReceive(NotificationCenter.default.publisher(for: .showAbout)) { show(about: $0.object as? Bool ?? true) }
    }

    private func show(about: Bool) {
        guard about != showsAbout else { return }
        withAnimation(still ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35)) { showsAbout = about }
    }

    @ViewBuilder private func cards(@ViewBuilder _ content: () -> some View) -> some View {
        if theme == .native {
            Form { content() }.formStyle(.grouped).scrollDisabled(true)
        } else {
            VStack(spacing: 16) { content() }.labeledContentStyle(ThemedRow()).padding(20)
        }
    }

    @ViewBuilder private var groups: some View {
        SettingsGroup {
            LabeledContent("Listening indicator") {
                HStack(spacing: 10) {
                    IndicatorPreview(display: preferences.display)
                    Choice("Listening indicator", $preferences.display, of: Display.allCases, hidesTitle: true, \.label)
                }
            }
            Choice("Shortcut", $preferences.trigger, \.label)
            if preferences.trigger == .custom { LabeledContent("Keys") { KeyRecorder(preferences: preferences) } }
            if preferences.trigger == .trackpad { Switch("Only in text fields", $preferences.onlyInTextFields) }
            if preferences.trigger == .fn, !isGlobeFree {
                LabeledContent("macOS uses 🌐 too") { Button("Keyboard Settings…", action: GlobeKey.openSettings).themedButton() }
            }
            Choice("Talk mode", $preferences.talking, \.label)
            Choice("Typing", $preferences.textAppears, \.label)
        }
        SettingsGroup {
            Choice("Theme", $preferences.theme, \.label)
            Switch("Show in menu bar", $preferences.showsInMenuBar)
            Switch("Open at login", Binding { login.isOn } set: { login.set($0) })
        }
        SettingsGroup {
            LabeledContent("My voice") {
                HStack(spacing: 10) {
                    if let date = dictation.voiceDate {
                        Text(date, format: .dateTime.day().month().year()).foregroundStyle(.secondary)
                    }
                    Button("Set Up Again…", action: setUpVoice).themedButton().disabled(!dictation.canRecordVoice)
                }
            }
            model
        }
    }

    @ViewBuilder private var model: some View {
        let download = dictation.download
        if let progress = download.progress {
            LabeledContent("Model") {
                HStack {
                    ThemedProgress(value: progress).frame(width: 120)
                    Button("Cancel") { download.cancel() }.themedButton().disabled(download.isPreparing)
                }
            }
        } else {
            let choice = Binding { dictation.precision } set: { new in Task { await dictation.use(new) } }
            Choice("Model", choice) { precision in
                guard precision == .full, !download.hasFull else { return precision.label }
                return "Full precision (slower, \(ModelDownload.fullSize.formatted(.byteCount(style: .file))) download)"
            }
            .disabled(!dictation.canRecordVoice)
        }
    }
}

/// Click it, then press the keys. Escape keeps the old ones.
struct KeyRecorder: View {
    @Bindable var preferences: Preferences
    @State private var watching: Any?
    /// A modifier that was pressed and may be meant alone.
    @State private var lone: TalkKey?

    var body: some View {
        Button(preferences.isChoosingKey ? "Press keys…" : preferences.customKey?.label ?? "Choose…") {
            if preferences.isChoosingKey { stop() } else { start() }
        }
        .themedButton()
        .accessibilityLabel("Keys")
        .accessibilityValue(preferences.isChoosingKey ? "Press keys" : preferences.customKey?.label ?? "None")
        .onAppear { if preferences.customKey == nil { start() } }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func start() {
        guard watching == nil else { return }
        preferences.isChoosingKey = true
        watching = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            MainActor.assumeIsolated { take(event) }
            return nil
        }
    }

    private func stop() {
        if let watching { NSEvent.removeMonitor(watching) }
        watching = nil
        lone = nil
        preferences.isChoosingKey = false
    }

    private func take(_ event: NSEvent) {
        let key = TalkKey(
            code: Int(event.keyCode), modifiers: event.modifierFlags.intersection(TalkKey.kinds).rawValue,
            letter: event.type == .keyDown ? event.charactersIgnoringModifiers?.lowercased().filter { !$0.isNewline && $0.isASCII } ?? "" : "")
        if event.type == .flagsChanged {
            // Alone only if it goes up again without another key.
            if let lone, lone.code == key.code, !event.modifierFlags.contains(lone.flag) { return choose(lone) }
            lone = key.isLone && event.modifierFlags.intersection(TalkKey.kinds.union(.function)) == key.flag
                ? TalkKey(code: key.code, modifiers: 0) : nil
        } else if event.keyCode == 53 {
            stop()
        } else if key.isUsable {
            choose(key)
        } else {
            NSSound.beep()
        }
    }

    private func choose(_ key: TalkKey) {
        preferences.customKey = key
        stop()
    }
}

/// The app's icon and name. The gel lights up with my voice while I dictate.
private struct Header: View {
    let level: Double
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        VStack(spacing: 4) {
            Mark(size: 52).padding(6)
                .brightness(0.12 * level)
                .shadow(color: Color(theme.colors.accent).opacity(0.7 * level), radius: 10)
                .scaleEffect(still ? 1 : 1 + 0.06 * level)
                .animation(.easeOut(duration: 0.15), value: level)
                .accessibilityHidden(true)
            Text("Dibs").font(theme.font(.title).weight(.semibold)).accessibilityAddTraits(.isHeader)
        }
        .padding(.top, theme == .sky ? 16 : 0)
        .frame(maxWidth: .infinity)
    }
}

extension Notification.Name {
    /// Turns Settings to the About card, or back when the object is false.
    static let showAbout = Notification.Name("showAbout")
}

/// Who made Dibs and what is inside it, in place of the settings.
private struct About: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text(Credits.text)
            .font(theme.font(.small))
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
    }
}

/// The version, and the way to the credits the model licenses ask for, or back from them.
private struct AboutLine: View {
    let showsAbout: Bool
    let action: () -> Void
    @Environment(\.theme) private var theme
    @State private var isHovered = false

    var body: some View {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        HStack(spacing: 4) {
            Text("Dibs \(version) ·")
            Button(showsAbout ? "Back" : "About", action: action)
                .buttonStyle(.plain)
                .underline(isHovered)
                .onHover { isHovered = $0 }
                .keyboardShortcut(showsAbout ? .cancelAction : nil)
        }
        .font(theme.font(.body).weight(.regular))
        .foregroundStyle(.secondary)
    }
}

/// A tiny screen that shows the chosen indicator at work.
struct IndicatorPreview: View {
    let display: Display
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.controlActiveState) private var window

    var body: some View {
        let accent = Color(theme.colors.accent), shape = RoundedRectangle(cornerRadius: 5)
        TimelineView(.animation(minimumInterval: 1 / 24, paused: still || window == .inactive)) { time in
            let beat = still ? 0.8 : 0.5 + 0.5 * sin(time.date.timeIntervalSinceReferenceDate * 4)
            ZStack {
                shape.fill(scheme == .dark ? Color(white: 0.28) : Color(white: 0.87))
                switch display {
                case .icon:
                    Rectangle().fill(.primary.opacity(0.15)).frame(height: 7).frame(maxHeight: .infinity, alignment: .top)
                    Circle().fill(accent).frame(width: 5, height: 5).opacity(0.5 + 0.5 * beat)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(.top, 1).padding(.trailing, 6)
                case .pill:
                    HStack(spacing: 1.5) {
                        ForEach(0..<4) { bar in
                            Capsule().fill(.white).frame(width: 1.5, height: 2 + 4 * (bar.isMultiple(of: 2) ? beat : 1 - beat))
                        }
                    }
                    .frame(width: 22, height: 9).background(accent, in: .capsule)
                    .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 3)
                case .glow:
                    shape.stroke(accent, lineWidth: 7).blur(radius: 3).opacity(0.6 + 0.4 * beat)
                    shape.strokeBorder(accent.opacity(0.6))
                }
            }
            .clipShape(shape)
        }
        .frame(width: 42, height: 26)
        .accessibilityHidden(true)
    }
}

private struct SettingsGroup<Rows: View>: View {
    @ViewBuilder let rows: Rows
    @Environment(\.theme) private var theme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if theme == .native {
            Section { rows }
        } else {
            let colors = theme.colors, shape = RoundedRectangle(cornerRadius: theme == .aqua ? 6 : 5)
            let line = Color(contrast == .increased ? colors.secondary : colors.hairline)
            VStack(spacing: 0) {
                Group(subviews: rows) { rows in
                    ForEach(rows) { row in
                        if row.id != rows.first?.id { line.opacity(0.6).frame(height: 1) }
                        row.frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(Color(colors.surface), in: shape)
            .overlay { shape.strokeBorder(line) }
        }
    }
}

/// A pop-up button with its label.
private struct Choice<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let values: [Value]
    let hidesTitle: Bool
    let label: (Value) -> String
    @Environment(\.theme) private var theme

    init(_ title: String, _ selection: Binding<Value>, of values: [Value], hidesTitle: Bool = false, _ label: @escaping (Value) -> String) {
        self.title = title
        _selection = selection
        self.values = values
        self.hidesTitle = hidesTitle
        self.label = label
    }

    init(_ title: String, _ selection: Binding<Value>, _ label: @escaping (Value) -> String) where Value: CaseIterable {
        self.init(title, selection, of: Array(Value.allCases), label)
    }

    var body: some View {
        let picker = Picker(title, selection: $selection) {
            ForEach(values, id: \.self) { Text(label($0)) }
        }
        if theme == .native {
            if hidesTitle { picker.pickerStyle(.menu).tint(nil).labelsHidden().fixedSize() } else { picker.pickerStyle(.menu).tint(nil) }
        } else if hidesTitle {
            popUp(picker)
        } else {
            LabeledContent(title) { popUp(picker) }
        }
    }

    private func popUp(_ picker: some View) -> some View {
        Menu { picker.pickerStyle(.inline).labelsHidden() } label: { Text(label(selection)) }
            .menuStyle(.button)
            .buttonStyle(PopUpStyle())
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(title)
            .accessibilityValue(label(selection))
    }
}

struct Switch: View {
    let title: String
    @Binding var isOn: Bool
    @Environment(\.theme) private var theme

    init(_ title: String, _ isOn: Binding<Bool>) {
        self.title = title
        _isOn = isOn
    }

    var body: some View {
        if theme == .native {
            Toggle(title, isOn: $isOn).toggleStyle(.switch).controlSize(.mini)
        } else {
            LabeledContent(title) { Toggle(title, isOn: $isOn).toggleStyle(RaisedCheckbox()) }
        }
    }
}

private struct ThemedRow: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            configuration.content
        }
    }
}

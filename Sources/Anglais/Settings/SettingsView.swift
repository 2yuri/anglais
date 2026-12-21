import AnglaisCore
import Combine
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @State private var key: String
    @State private var draft = ""
    @State private var isEditingKey: Bool
    @State private var keyProblem: String?
    @FocusState private var keyIsFocused: Bool
    @State private var language = Settings.language
    @State private var appLanguage = Settings.appLanguage
    @State private var showsIcon = Settings.showsIcon
    @State private var showsTypingIcon = Settings.showsTypingIcon
    @State private var highlights = Settings.highlightsWhileTyping
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var isTrusted: Bool
    @State private var blocked: [String]
    private let clock = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    init(key: String, isEditingKey: Bool = false, isTrusted: Bool = AXIsProcessTrusted(), blocked: [String] = Settings.blockedApps) {
        _blocked = State(initialValue: blocked)
        _key = State(initialValue: key)
        _isEditingKey = State(initialValue: isEditingKey || key.isEmpty)
        _isTrusted = State(initialValue: isTrusted)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                MarkView(size: 44)
                Text(Phrase.settings.text).font(.system(size: 20, weight: .semibold)).foregroundStyle(Color(\.text))
            }
            .padding(EdgeInsets(top: 34, leading: 20, bottom: 22, trailing: 20))
            VStack(spacing: 12) {
                if !isTrusted {
                    group {
                        row(.accessibility, Phrase.accessibilityHelp.text) {
                            Button(Phrase.allow.text) { Permission.open() }.buttonStyle(AppButtonStyle(primary: true))
                        }
                    }
                }
                group {
                    if isEditingKey { keyEditor } else {
                        row(.openAIKey, Phrase.keyEndsIn.text(String(key.suffix(4)))) {
                            Button(Phrase.change.text) { isEditingKey = true }.buttonStyle(AppButtonStyle())
                        }
                    }
                }
                group {
                    row(.translateTo, Phrase.translateToHelp.text) {
                        LanguageMenu(language: language) {
                            language = $0
                            Settings.language = $0
                        }
                    }
                    line
                    row(.appLanguage, Phrase.appLanguageHelp.text) {
                        Dropdown(current: (nil, appLanguage.map(Language.ownName) ?? Phrase.automatic.text),
                                 options: [("", Phrase.automatic.text)] + Phrase.languages.map { ($0, Language.ownName($0)) }) {
                            Settings.appLanguage = $0.isEmpty ? nil : $0
                            appLanguage = Settings.appLanguage
                        }
                        .accessibilityLabel(Phrase.appLanguage.text)
                    }
                    line
                    row(.iconOnSelect, Phrase.iconOnSelectHelp.text) {
                        Toggle(Phrase.iconOnSelect.text, isOn: $showsIcon).toggleStyle(AppToggleStyle())
                            .onChange(of: showsIcon) { Settings.showsIcon = showsIcon }
                    }
                    line
                    row(.iconOnType, Phrase.iconOnTypeHelp.text) {
                        Toggle(Phrase.iconOnType.text, isOn: $showsTypingIcon).toggleStyle(AppToggleStyle())
                            .onChange(of: showsTypingIcon) {
                                Settings.showsTypingIcon = showsTypingIcon
                                SelectionReader.disableGeometryIfUnused()
                            }
                    }
                    line
                    row(.highlight, Phrase.highlightHelp.text) {
                        Toggle(Phrase.highlight.text, isOn: $highlights).toggleStyle(AppToggleStyle())
                            .onChange(of: highlights) {
                                Settings.highlightsWhileTyping = highlights
                                SelectionReader.disableGeometryIfUnused()
                            }
                    }
                    line
                    row(.openAtLogin, Phrase.openAtLoginHelp.text) {
                        Toggle(Phrase.openAtLogin.text, isOn: $opensAtLogin).toggleStyle(AppToggleStyle())
                            .onChange(of: opensAtLogin) {
                                try? opensAtLogin ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                                opensAtLogin = SMAppService.mainApp.status == .enabled
                            }
                    }
                }
                blockedApps
            }
            .padding(EdgeInsets(top: 0, leading: 20, bottom: 20, trailing: 20))
        }
        .frame(width: 460)
        .fixedSize()
        .background(Color(\.surface))
        .onReceive(clock) { _ in isTrusted = AXIsProcessTrusted() }
    }

    private var blockedApps: some View {
        group {
            row(.blockedApps, Phrase.blockedAppsHelp.text) {
                let other = "other"
                Dropdown(current: (nil, Phrase.add.text), options: BlockedApps.candidates().map { ($0.id, $0.name) } + [(other, Phrase.otherApp.text)]) {
                    if let id = $0 == other ? BlockedApps.choose() : $0 { BlockedApps.add(id) }
                    blocked = Settings.blockedApps
                }
            }
            if !blocked.isEmpty {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(blocked.map(BlockedApps.App.init)) { app in
                            line
                            HStack(spacing: 10) {
                                Image(nsImage: app.icon).resizable().frame(width: 20, height: 20)
                                Text(app.name).font(.system(size: 13)).foregroundStyle(Color(\.text)).lineLimit(1)
                                Spacer(minLength: 0)
                                Button {
                                    BlockedApps.remove(app.id)
                                    blocked = Settings.blockedApps
                                } label: {
                                    Image(systemName: "xmark").font(.system(size: 11, weight: .medium)).foregroundStyle(Color(\.muted))
                                        .frame(width: Metrics.control, height: Metrics.control).contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .help(Phrase.removeApp.text(app.name))
                                .accessibilityLabel(Phrase.removeApp.text(app.name))
                                .padding(.trailing, -8)
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 39)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: CGFloat(min(blocked.count, 4)) * 40)
            }
        }
    }

    private var keyEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(Phrase.openAIKey.text).font(.system(size: 14, weight: .medium)).foregroundStyle(Color(\.text))
            HStack(spacing: 8) {
                SecureField(Phrase.openAIKey.text, text: $draft, prompt: Text(Phrase.pasteKey.text).foregroundStyle(Color(\.muted)))
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(\.text))
                    .focused($keyIsFocused)
                    .onSubmit(saveKey)
                    .padding(.horizontal, 10)
                    .frame(height: Metrics.control)
                    .background(Color(\.surface), in: .rect(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(keyIsFocused ? \.blue : \.border), lineWidth: keyIsFocused ? 1.5 : 1))
                Button(Phrase.save.text, action: saveKey).buttonStyle(AppButtonStyle(primary: true))
                if !key.isEmpty {
                    Button(Phrase.cancel.text, action: stopEditing).buttonStyle(AppButtonStyle())
                }
            }
            if let keyProblem { Text(keyProblem).font(.system(size: 12)).foregroundStyle(Color(\.redText)) }
        }
        .padding(16)
        .onAppear { keyIsFocused = true }
    }

    private func saveKey() {
        let new = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard new.hasPrefix("sk-") else {
            keyProblem = Phrase.keyPrefix.text
            return
        }
        guard KeyStore.save(new) else {
            keyProblem = Phrase.keyNotSaved.text
            return
        }
        key = new
        stopEditing()
    }

    private func stopEditing() {
        draft = ""
        keyProblem = nil
        isEditingKey = false
    }

    private var line: some View { Rectangle().fill(Color(\.border)).frame(height: 1) }

    private func group(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(\.subtle), in: .rect(cornerRadius: 12))
    }

    private func row(_ name: Phrase, _ help: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name.text).font(.system(size: 14, weight: .medium)).foregroundStyle(Color(\.text))
                Text(help).font(.system(size: 12)).foregroundStyle(Color(\.muted))
            }
            Spacer(minLength: 0)
            control()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

/// The settings content runs up under a transparent title bar, leaving only the close button.
@MainActor
enum SettingsWindow {
    static func make(_ view: SettingsView) -> NSWindow {
        let host = NSHostingView(rootView: view)
        host.safeAreaRegions = []
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.contentView = host
        window.title = "anglais"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = Theme.surface
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        return window
    }
}

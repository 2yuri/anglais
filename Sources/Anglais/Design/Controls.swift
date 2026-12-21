import AnglaisCore
import SwiftUI

enum Metrics {
    /// Every button, tab bar, menu and field has this height.
    static let control: CGFloat = 28
    /// Side margin shared by every row of the popover.
    static let margin: CGFloat = 14
}

struct AppButtonStyle: ButtonStyle {
    var primary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: primary ? .semibold : .medium))
            .foregroundStyle(Color(primary ? \.onBlue : \.text))
            .padding(.horizontal, 12)
            .frame(height: Metrics.control)
            .background(Color(primary ? \.blue : \.surface), in: .rect(cornerRadius: 8))
            .overlay { if !primary { RoundedRectangle(cornerRadius: 8).strokeBorder(Color(\.border)) } }
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct AppToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule()
                .fill(Color(configuration.isOn ? \.blue : \.trackOff))
                .frame(width: 40, height: 24)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(Color(configuration.isOn ? \.onBlue : \.knobOff)).frame(width: 18, height: 18).padding(3)
                }
                .contentShape(.capsule)
                .animation(.easeOut(duration: 0.15), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

struct LanguageMenu: View {
    let language: Language
    let onSelect: (Language) -> Void

    var body: some View {
        Dropdown(current: (language.flag, language.name), options: Language.all.map { ($0.id, "\($0.flag)  \($0.name)") }) { onSelect(.with(id: $0)) }
            .accessibilityLabel(Phrase.translateTo.text + " " + language.name)
    }
}

struct Dropdown: View {
    let current: (symbol: String?, name: String)
    let options: [(id: String, name: String)]
    let onSelect: (String) -> Void

    var body: some View {
        Menu {
            ForEach(options, id: \.id) { option in
                Button(option.name) { onSelect(option.id) }
            }
        } label: {
            HStack(spacing: 8) {
                if let symbol = current.symbol { Text(symbol) }
                Text(current.name).fontWeight(.medium).foregroundStyle(Color(\.text))
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(Color(\.muted))
            }
            .font(.system(size: 13))
            .padding(.horizontal, 10)
            .frame(height: Metrics.control)
            .background(Color(\.surface), in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(\.border)))
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

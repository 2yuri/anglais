import AnglaisCore
import SwiftUI

struct SuggestionText: View {
    let edit: Edit

    var body: some View {
        let isError = edit.kind == .error
        VStack(alignment: .leading, spacing: 4) {
            Text(isError ? Phrase.error.text : Phrase.improvement.text).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color(isError ? \.redText : \.amberText))
            (Text(edit.before).foregroundStyle(Color(\.muted))
                + Text("  →  ").foregroundStyle(Color(\.muted))
                + Text(edit.after.isEmpty ? Phrase.remove.text : edit.after).fontWeight(.semibold).foregroundStyle(Color(\.text)))
                .font(.system(size: 14))
                .lineLimit(6)
            Text(edit.why).font(.system(size: 12)).foregroundStyle(Color(\.muted))
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Just the correction for the underlined word that was clicked.
struct WordCard: View {
    let edit: Edit
    let accept: () async -> Bool
    let ignore: () -> Void
    let copy: () -> Void
    @State var failed = false
    @State private var isWorking = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SuggestionText(edit: edit)
            if failed { Text(Phrase.wordRefused.text).font(.system(size: 12)).foregroundStyle(Color(\.redText)) }
            HStack(spacing: 8) {
                if failed {
                    Button(copied ? "✓ " + Phrase.copied.text : Phrase.copy.text) {
                        copied = true
                        copy()
                    }.buttonStyle(AppButtonStyle(primary: true))
                } else {
                    Button(Phrase.accept.text) {
                        isWorking = true
                        Task {
                            failed = await !accept()
                            isWorking = false
                        }
                    }
                    .buttonStyle(AppButtonStyle(primary: true))
                    .disabled(isWorking)
                }
                Button(Phrase.ignore.text, action: ignore).buttonStyle(AppButtonStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .frame(width: 280)
        .background(Color(\.surface))
        .clipShape(.rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(\.border)))
        .fixedSize()
    }
}

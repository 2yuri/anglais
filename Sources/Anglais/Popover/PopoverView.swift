import AnglaisCore
import SwiftUI

struct PopoverView: View {
    @ObservedObject var model: PopoverModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            switch model.tab {
            case nil: EmptyView()
            case .fix: fix
            case .rewrite: result(model.rewrite, waiting: Phrase.rewriting.text)
            case .translate:
                languages
                result(model.translations[model.language] ?? .loading, waiting: Phrase.translating.text)
            }
        }
        .frame(width: model.tab == nil ? nil : Placement.popoverWidth, alignment: .leading)
        .background(Color(\.surface))
        .clipShape(.rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(\.border)))
        .fixedSize()
    }

    private var header: some View {
        HStack(spacing: 0) {
            MarkView(size: 20).padding(.trailing, 10)
            HStack(spacing: 2) {
                ForEach(Tab.allCases) { tab in
                    let isActive = tab == model.tab
                    Button { model.select(tab) } label: {
                        Image(nsImage: tab.icon)
                            .foregroundStyle(Color(isActive ? \.text : \.muted))
                            .frame(width: 40, height: Metrics.control - 4)
                            .background { if isActive { RoundedRectangle(cornerRadius: 6).fill(Color(\.tabActive)).shadow(color: .black.opacity(0.14), radius: 1.5, y: 1) } }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(tab.name)
                    .accessibilityLabel(tab.name)
                    .accessibilityAddTraits(isActive ? .isSelected : [])
                }
            }
            .padding(2)
            .background(Color(\.subtle), in: .rect(cornerRadius: 8))
            if model.tab != nil { Spacer(minLength: 0) }
            Button(action: model.close) {
                Image(systemName: "xmark").font(.system(size: 12, weight: .medium)).foregroundStyle(Color(\.muted))
                    .frame(width: Metrics.control, height: Metrics.control).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help(Phrase.close.text)
            .accessibilityLabel(Phrase.close.text)
            .padding(.leading, 4)
            .padding(.trailing, -8) // Lines the X itself up with the margin, not its larger click area.
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 10)
    }

    // MARK: Fix

    @ViewBuilder private var fix: some View {
        switch model.review {
        case .loading: loading(Phrase.reviewing.text)
        case .failed(let error): failure(error)
        case .ready(let review):
            if review.items.isEmpty, model.isArriving {
                loading(Phrase.reviewing.text)
            } else if review.items.isEmpty {
                done(Phrase.noErrors.text)
            } else if review.pending.isEmpty, review.acceptedCount == 0, !model.isArriving {
                done(Phrase.noChanges.text)
            } else {
                Scroller { MarkedText(review: review, selected: model.selectedEdit) { model.selectedEdit = $0 } }
                    .padding(EdgeInsets(top: 4, leading: Metrics.margin - 2, bottom: 12, trailing: Metrics.margin - 2))
                if let item = review.pending.first(where: { $0.id == model.selectedEdit }) { card(item) }
                fixFooter(review)
            }
        }
    }

    private func card(_ item: Review.Item) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SuggestionText(edit: item.edit)
            if !model.isReadOnly {
                HStack(spacing: 8) {
                    Button(Phrase.accept.text) { model.resolve(item.id, .accepted) }.buttonStyle(AppButtonStyle(primary: true))
                    Button(Phrase.ignore.text) { model.resolve(item.id, .ignored) }.buttonStyle(AppButtonStyle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color(\.border)))
        .padding([.horizontal, .bottom], Metrics.margin)
    }

    @ViewBuilder private func fixFooter(_ review: Review) -> some View {
        readOnlyHint
        footer {
            if model.notice == nil {
                let errors = review.pendingCount(.error), improvements = review.pendingCount(.improvement)
                // Some languages have long words; the colours still tell the numbers apart.
                ViewThatFits(in: .horizontal) {
                    ForEach([true, false], id: \.self) { inWords in
                        HStack(spacing: 14) {
                            if errors > 0 { count(errors, .error, .errors, \.red, inWords: inWords) }
                            if improvements > 0 { count(improvements, .improvement, .improvements, \.amber, inWords: inWords) }
                        }
                    }
                }
            }
        } actions: {
            if model.isReadOnly {
                Button(model.copied ? "✓ " + Phrase.copied.text : Phrase.copyCorrected.text) { model.copyCorrected() }.buttonStyle(AppButtonStyle(primary: true))
            } else if review.acceptedCount > 0 {
                if model.isEditable {
                    Button(Phrase.apply.text("\(review.acceptedCount)")) { model.applyAccepted() }.buttonStyle(AppButtonStyle())
                } else {
                    Button(model.copied ? "✓ " + Phrase.copied.text : Phrase.copy.text) { model.copy(review.rendered().text) }.buttonStyle(AppButtonStyle(primary: review.pending.isEmpty))
                }
            }
            if !model.isReadOnly, !review.pending.isEmpty {
                Button(Phrase.acceptAll.text) { model.acceptAll() }.buttonStyle(AppButtonStyle())
            }
        }
    }

    private func count(_ value: Int, _ one: Phrase, _ many: Phrase, _ color: KeyPath<Theme.Type, NSColor>, inWords: Bool) -> some View {
        let words = "\(value) \(value == 1 ? one.text.lowercasedUnlessGerman : many.text)"
        return HStack(spacing: 6) {
            Circle().fill(Color(color)).frame(width: 7, height: 7)
            Text(inWords ? words : "\(value)").font(.system(size: 13)).foregroundStyle(Color(\.muted)).fixedSize()
        }
        .help(words)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
    }

    // MARK: Rewrite and translate

    private var languages: some View {
        HStack(spacing: 10) {
            Text(model.detected?.name ?? Phrase.automatic.text).foregroundStyle(Color(\.muted))
            Image(systemName: "arrow.right").font(.system(size: 11)).foregroundStyle(Color(\.muted))
            LanguageMenu(language: model.language) { model.select($0) }
        }
        .font(.system(size: 13))
        .padding(EdgeInsets(top: 4, leading: Metrics.margin, bottom: 10, trailing: Metrics.margin))
    }

    @ViewBuilder private func result(_ state: Loadable<String>, waiting: String) -> some View {
        switch state {
        case .loading: loading(waiting)
        case .failed(let error): failure(error)
        case .ready(let text):
            Scroller {
                Text(text).font(.system(size: 14)).lineSpacing(5).foregroundStyle(Color(\.text))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .modifier(ContentPadding())
            readOnlyHint
            footer {} actions: {
                Button(model.copied ? "✓ " + Phrase.copied.text : Phrase.copy.text) { model.copy(text) }.buttonStyle(AppButtonStyle(primary: !model.isEditable))
                if model.isEditable {
                    Button(Phrase.replaceText.text) { model.replace(with: text) }.buttonStyle(AppButtonStyle(primary: true))
                }
            }
        }
    }

    /// Says why there is no Accept here, only Copy.
    @ViewBuilder private var readOnlyHint: some View {
        if model.isReadOnly {
            Text(Phrase.readOnly.text).font(.system(size: 12)).foregroundStyle(Color(\.muted))
                .fixedSize(horizontal: false, vertical: true)
                .padding(EdgeInsets(top: 0, leading: Metrics.margin, bottom: 12, trailing: Metrics.margin))
        }
    }

    // MARK: States

    private func loading(_ status: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(status).font(.system(size: 13, weight: .medium)).foregroundStyle(Color(\.muted))
            ForEach([330, 270, 300], id: \.self) { width in
                RoundedRectangle(cornerRadius: 6).fill(Color(\.subtle)).frame(width: width, height: 12)
            }
        }
        .modifier(ContentPadding())
    }

    private func done(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle").font(.system(size: 18)).foregroundStyle(Color(\.blue))
            Text(message).font(.system(size: 14, weight: .medium)).foregroundStyle(Color(\.text))
        }
        .modifier(ContentPadding())
    }

    @ViewBuilder private func failure(_ error: Error) -> some View {
        let message = ErrorMessage(error, language: model.language)
        VStack(alignment: .leading, spacing: 6) {
            Text(message.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(\.text))
            Text(message.help).font(.system(size: 13)).foregroundStyle(Color(\.muted)).fixedSize(horizontal: false, vertical: true)
        }
        .modifier(ContentPadding())
        if message.canRetry {
            footer {} actions: {
                Button(Phrase.retry.text) { model.retry() }.buttonStyle(AppButtonStyle(primary: !message.opensSettings))
                if message.opensSettings { Button(Phrase.openSettings.text, action: model.openSettings).buttonStyle(AppButtonStyle(primary: true)) }
            }
        }
    }

    private func footer(@ViewBuilder _ leading: () -> some View, @ViewBuilder actions: () -> some View) -> some View {
        HStack(spacing: 8) {
            leading()
            if model.isArriving { ProgressView().controlSize(.small).scaleEffect(0.8) }
            if let notice = model.notice { Text(notice).font(.system(size: 13)).foregroundStyle(Color(\.redText)) }
            Spacer(minLength: 0)
            // Half an answer must not be applied.
            HStack(spacing: 8, content: actions).disabled(model.isArriving).opacity(model.isArriving ? 0.5 : 1)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 10)
        .overlay(alignment: .top) { Rectangle().fill(Color(\.border)).frame(height: 1) }
    }
}

private extension String {
    /// German nouns keep their capital.
    var lowercasedUnlessGerman: String { Phrase.language == "de" ? self : lowercased() }
}

private struct ContentPadding: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(EdgeInsets(top: 4, leading: Metrics.margin, bottom: Metrics.margin, trailing: Metrics.margin))
    }
}

struct ErrorMessage {
    let title: String
    let help: String
    var opensSettings = false
    var canRetry = true

    init(_ error: Error, language: Language) {
        switch error {
        case ServiceError.missingKey: (title, help, opensSettings) = (Phrase.missingKey.text, Phrase.missingKeyHelp.text, true)
        case ServiceError.badKey: (title, help, opensSettings) = (Phrase.badKey.text, Phrase.badKeyHelp.text, true)
        case ServiceError.noCredit: (title, help) = (Phrase.noCredit.text, Phrase.noCreditHelp.text)
        case ServiceError.busy: (title, help) = (Phrase.busy.text, Phrase.busyHelp.text)
        case ServiceError.offline: (title, help) = (Phrase.offline.text, Phrase.offlineHelp.text)
        case ServiceError.tooLong: (title, help, canRetry) = (Phrase.tooLong.text, Phrase.tooLongHelp.text, false)
        case ServiceError.server(let code): (title, help) = (Phrase.serverError.text("\(code)"), Phrase.serverErrorHelp.text)
        case is NoText: (title, help, canRetry) = (Phrase.noText.text, Phrase.noTextHelp.text, false)
        case is SameLanguage: (title, help, canRetry) = (Phrase.sameLanguage.text(language.name), Phrase.sameLanguageHelp.text, false)
        default: (title, help) = (Phrase.incomplete.text, Phrase.incompleteHelp.text)
        }
    }
}

/// Grows with its content up to a limit, then scrolls.
private struct Scroller<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 40

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(height, 260))
    }
}

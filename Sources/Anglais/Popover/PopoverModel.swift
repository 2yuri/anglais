import AnglaisCore
import SwiftUI

enum Tab: String, CaseIterable, Identifiable {
    case fix, rewrite, translate

    var id: Self { self }
    var name: String {
        switch self {
        case .fix: Phrase.fix.text
        case .rewrite: Phrase.rewrite.text
        case .translate: Phrase.translate.text
        }
    }
    var icon: NSImage {
        switch self {
        case .fix: Self.fixIcon
        case .rewrite: Self.rewriteIcon
        case .translate: Self.translateIcon
        }
    }

    // From Lucide, under the ISC licence: see THIRD_PARTY_NOTICES.md.
    private static let fixIcon = icon(#"<path d="m6 16 6-12 6 12"/><path d="M8 12h8"/><path d="m16 20 2 2 4-4"/>"#)
    private static let rewriteIcon = icon(#"<path d="M13 21h8"/><path d="M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z"/>"#)
    private static let translateIcon = icon(#"<path d="m5 8 6 6"/><path d="m4 14 6-6 2-3"/><path d="M2 5h12"/><path d="M7 2h1"/><path d="m22 22-5-10-5 10"/><path d="M14 18h6"/>"#)

    private static func icon(_ paths: String) -> NSImage {
        let svg = #"<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="black" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">\#(paths)</svg>"#
        let image = NSImage(data: Data(svg.utf8)) ?? NSImage()
        image.isTemplate = true
        return image
    }
}

enum Loadable<Value> {
    case loading, ready(Value), failed(Error)
}

struct SameLanguage: Error {}
struct NoText: Error {}

@MainActor
final class PopoverModel: ObservableObject {
    /// Nil until the user picks one: opening the popover costs nothing.
    @Published private(set) var tab: Tab?
    @Published private(set) var review: Loadable<Review> = .loading
    @Published private(set) var rewrite: Loadable<String> = .loading
    @Published private(set) var translations: [Language: Loadable<String>] = [:]
    @Published private(set) var language = Settings.language
    /// The text sits somewhere you cannot type, so suggestions are shown but not offered for accepting.
    let isReadOnly: Bool
    /// Also turns false when a replacement fails, leaving Copy as the way out.
    @Published private(set) var isEditable: Bool
    @Published private(set) var notice: String?
    @Published private(set) var copied = false
    @Published private var arriving: Set<String> = []
    /// Hides the panel while the text is being replaced, and shows it again if that fails.
    var setHidden: (Bool) -> Void = { _ in }
    @Published var selectedEdit: Int?

    let source: SelectedText
    let detected: (id: String, name: String)?
    let close: () -> Void
    let openSettings: () -> Void
    private let selection: Selection?
    private var tasks: [String: Task<Void, Never>] = [:]

    init(text: String, selection: Selection?, canReplace: Bool, known: Review? = nil, tab: Tab? = nil, close: @escaping () -> Void, openSettings: @escaping () -> Void) {
        source = SelectedText(text)
        detected = Language.detect(text)
        self.selection = selection
        self.tab = tab
        isEditable = canReplace
        isReadOnly = !canReplace
        self.close = close
        self.openSettings = openSettings
        if let known {
            // Already reviewed while it was being typed, so opening this tab costs nothing.
            review = .ready(known)
            selectedEdit = known.pending.first?.id
            tasks["fix"] = Task {}
        }
    }

    func select(_ tab: Tab) {
        self.tab = tab
        load()
    }

    func select(_ language: Language) {
        self.language = language
        Settings.language = language
        load()
    }

    /// Calls the API only for the open tab, and only once: later visits reuse the answer.
    private func load() {
        guard let tab else { return }
        let text = source.body
        guard !text.isEmpty else {
            review = .failed(NoText())
            rewrite = .failed(NoText())
            translations[language] = .failed(NoText())
            return
        }
        let client = OpenAIClient(key: KeyStore.read())
        switch tab {
        case .fix:
            run("fix") { try await client.review(text, onUpdate: $0) } update: { $0.show($1) }
        case .rewrite:
            run("rewrite") { try await client.rewrite(text, onUpdate: $0) } update: { $0.rewrite = $1 }
        case .translate:
            let language = language
            guard detected?.id != language.id else {
                translations[language] = .failed(SameLanguage())
                return
            }
            run("translate-" + language.id) { try await client.translate(text, to: language, onUpdate: $0) } update: { $0.translations[language] = $1 }
        }
    }

    /// True while the open tab's answer is still arriving.
    var isArriving: Bool { arriving.contains(taskID) }

    private var taskID: String { tab == .translate ? "translate-" + language.id : tab?.rawValue ?? "" }

    /// New edits join the review on screen, which may already have some accepted or ignored.
    private func show(_ state: Loadable<Review>) {
        guard case .ready(let new) = state, case .ready(var current) = review else {
            review = state
            if case .ready(let review) = state { selectedEdit = review.pending.first?.id }
            return
        }
        for item in new.items.sorted(by: { $0.id < $1.id }).dropFirst(current.items.count) { current.add(item.edit) }
        review = .ready(current)
        if selectedEdit == nil { selectedEdit = current.pending.first?.id }
    }

    func retry() {
        tasks[taskID] = nil
        load()
    }

    func cancel() { tasks.values.forEach { $0.cancel() } }

    private func run<Value>(
        _ id: String, _ work: @escaping (@escaping @Sendable (Value) async -> Void) async throws -> Value,
        update: @escaping @MainActor (PopoverModel, Loadable<Value>) -> Void
    ) {
        guard tasks[id] == nil else { return }
        update(self, .loading)
        arriving.insert(id)
        tasks[id] = Task { [weak self] in
            let result: Loadable<Value>
            do {
                result = .ready(try await work { [weak self] partial in await self?.showPartial(partial, id, update) })
            } catch {
                result = .failed(error)
            }
            guard let self, !Task.isCancelled else { return }
            arriving.remove(id)
            update(self, result)
            if id == "fix", case .ready(let review) = review, !review.items.isEmpty, review.pending.isEmpty { finish(review) }
        }
    }

    private func showPartial<Value>(_ value: Value, _ id: String, _ update: @MainActor (PopoverModel, Loadable<Value>) -> Void) {
        if arriving.contains(id) { update(self, .ready(value)) }
    }

    // MARK: Corrections

    func resolve(_ id: Int, _ status: Review.Status) {
        guard case .ready(var review) = review else { return }
        review.set(status, for: id)
        self.review = .ready(review)
        selectedEdit = (review.pending.first { $0.id > id } ?? review.pending.first)?.id
        if review.pending.isEmpty, !arriving.contains("fix") { finish(review) }
    }

    func acceptAll() {
        guard case .ready(var review) = review else { return }
        review.acceptAll()
        self.review = .ready(review)
        selectedEdit = nil
        finish(review)
    }

    func copyCorrected() {
        guard case .ready(var review) = review else { return }
        review.acceptAll()
        copy(review.rendered().text)
    }

    func applyAccepted() {
        if case .ready(let review) = review { replace(with: review.rendered().text) }
    }

    private func finish(_ review: Review) {
        if isEditable, review.acceptedCount > 0 { replace(with: review.rendered().text) }
    }

    // MARK: Output

    func replace(with body: String) {
        guard isEditable, let selection else { return }
        setHidden(true)
        Task {
            switch await selection.replace(with: source.wrapping(body)) {
            case .done: close()
            case .changed: fail(Phrase.textChanged.text)
            case .partial: fail(Phrase.partlyReplaced.text)
            }
        }
    }

    private func fail(_ message: String) {
        isEditable = false
        notice = message
        setHidden(false)
    }

    func copy(_ text: String) {
        Clipboard.set(text)
        copied = true
        Task {
            // Long enough to read that it worked.
            try? await Task.sleep(for: .milliseconds(900))
            close()
        }
    }

    #if DEBUG
    func preview(review: Review? = nil, rewrite: String? = nil, translation: String? = nil, error: Error? = nil) {
        if let review { self.review = .ready(review); selectedEdit = review.pending.first?.id }
        if let rewrite { self.rewrite = .ready(rewrite) }
        if let translation {
            language = .with(id: "pt")
            translations[language] = .ready(translation)
        }
        if let error { self.review = .failed(error) }
    }
    #endif
}

#if DEBUG
import AnglaisCore
import AppKit
import SwiftUI

/// Renders the real views to PNG with sample data, for checking the design and for the pictures in the README.
@MainActor
enum Snapshots {
    static func write(to folder: URL) {
        Phrase.language = ProcessInfo.processInfo.environment["ANGLAIS_LANGUAGE"] ?? "en"
        let text = "Hi Sarah, I just recieve the contract yesterday and I have two doubts about it. Can you explain me the payment terms? Also I would like to know if is possible to change the date for the next week."
        let review = Review(original: text, edits: [
            Edit(before: "just recieve", after: "received", kind: .error, why: "“Yesterday” needs the simple past"),
            Edit(before: "doubts", after: "questions", kind: .improvement, why: "“Doubt” means distrust, not a question"),
            Edit(before: "explain me", after: "explain to me", kind: .error, why: "“Explain” takes “to”"),
            Edit(before: "if is possible", after: "if it is possible", kind: .error, why: "The subject “it” is missing"),
            Edit(before: "for the next week", after: "to next week", kind: .improvement, why: "Sounds more natural"),
        ])
        var partial = review
        partial.set(.accepted, for: 0)
        func model(_ tab: Tab?, canReplace: Bool = true, _ setUp: (PopoverModel) -> Void = { _ in }) -> PopoverModel {
            let model = PopoverModel(text: text, selection: nil, canReplace: canReplace, tab: tab, close: {}, openSettings: {})
            setUp(model)
            return model
        }
        let views: [(String, AnyView)] = [
            ("start", AnyView(PopoverView(model: model(nil)))),
            ("fix", AnyView(PopoverView(model: model(.fix) { $0.preview(review: review) }))),
            ("fix-readonly", AnyView(PopoverView(model: model(.fix, canReplace: false) { $0.preview(review: review) }))),
            ("rewrite-readonly", AnyView(PopoverView(model: model(.rewrite, canReplace: false) { $0.preview(rewrite: text) }))),
            ("fix-partial", AnyView(PopoverView(model: model(.fix) { $0.preview(review: partial) }))),
            ("fix-empty", AnyView(PopoverView(model: model(.fix) { $0.preview(review: Review(original: text, edits: [])) }))),
            ("loading", AnyView(PopoverView(model: model(.fix)))),
            ("error", AnyView(PopoverView(model: model(.fix) { $0.preview(error: ServiceError.badKey) }))),
            ("rewrite", AnyView(PopoverView(model: model(.rewrite) { $0.preview(rewrite: "Hi Sarah, I received the contract yesterday and have two questions about it. Could you explain the payment terms? I’d also like to know if we can move the date to next week.") }))),
            ("rewrite-long", AnyView(PopoverView(model: model(.rewrite) { $0.preview(rewrite: Array(repeating: text, count: 6).joined(separator: "\n\n")) }))),
            ("translate", AnyView(PopoverView(model: model(.translate) { $0.preview(translation: "Oi, Sarah. Recebi o contrato ontem e tenho duas dúvidas. Você pode me explicar as condições de pagamento? Também queria saber se dá para mudar a data para a próxima semana.") }))),
            ("card", AnyView(WordCard(edit: review.items[4].edit, accept: { true }, ignore: {}, copy: {}))),
            ("card-failed", AnyView(WordCard(edit: review.items[1].edit, accept: { true }, ignore: {}, copy: {}, failed: true))),
            ("icon", AnyView(IconButton {})),
        ]
        // Off screen on purpose: this only checks the drawing.
        let highlights = HighlightPanel()
        highlights.show([(CGRect(x: -5000, y: 60, width: 80, height: 18), .error), (CGRect(x: -4900, y: 20, width: 120, height: 18), .improvement)])
        if let image = highlights.canvas.bitmapImageRepForCachingDisplay(in: highlights.canvas.bounds) {
            highlights.canvas.cacheDisplay(in: highlights.canvas.bounds, to: image)
            try? image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "highlights.png"))
        }
        highlights.orderOut(nil)

        let settings = [
            ("settings", SettingsView(key: "sk-sample4f2A", isTrusted: true, blocked: ["com.apple.Notes", "com.apple.mail"])),
            ("settings-key", SettingsView(key: "sk-sample4f2A", isEditingKey: true, isTrusted: true, blocked: [])),
            ("settings-first-run", SettingsView(key: "", isTrusted: false, blocked: [])),
        ]
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let suffix = appearance == .aqua ? "" : "-dark"
            for (name, view) in views {
                let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
                window.backgroundColor = .clear
                window.contentView = NSHostingView(rootView: view)
                save(window, appearance, to: folder.appending(path: name + suffix + ".png"))
            }
            for (name, view) in settings {
                save(SettingsWindow.make(view), appearance, to: folder.appending(path: name + suffix + ".png"))
            }
        }
    }

    private static func save(_ window: NSWindow, _ appearance: NSAppearance.Name, to file: URL) {
        window.appearance = NSAppearance(named: appearance)
        guard let content = window.contentView, let frame = content.superview else { return }
        for _ in 0..<4 {
            window.setContentSize(content.fittingSize)
            content.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: .now + 0.05)
        }
        guard let image = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return }
        frame.cacheDisplay(in: frame.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: file)
    }
}
#endif

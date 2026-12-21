import AnglaisCore
import AppKit
import SwiftUI

/// Floats above other apps without taking focus, so the user's selection stays put.
class FloatingPanel: NSPanel {
    convenience init(_ view: some View) { self.init(content: FirstClickView(rootView: AnyView(view))) }

    init(content: NSView) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        allowsToolTipsWhenApplicationIsInactive = true
        contentView = content
    }

    override var canBecomeKey: Bool { false }
}

private final class FirstClickView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class PanelController {
    private var icon: FloatingPanel?
    private var popover: FloatingPanel?
    private var model: PopoverModel?
    private var opening: Task<Void, Never>?
    /// Picks the screen, and stays put while the popover is open.
    private var pointer = CGPoint.zero
    private let openSettings: () -> Void
    private let live: LiveHighlighter
    private var isCard = false

    init(live: LiveHighlighter, openSettings: @escaping () -> Void) {
        self.live = live
        self.openSettings = openSettings
    }

    /// The word card does not count: typing on just closes it.
    var isPopoverOpen: Bool { popover != nil && !isCard }

    /// Something is open that the user is reading or choosing from.
    var isBusy: Bool { popover != nil || opening != nil }

    func showCard(for mark: LiveReview.Mark, at box: CGRect) {
        closeAll()
        pointer = CGPoint(x: box.midX, y: box.midY)
        isCard = true
        let card = WordCard(edit: mark.edit) { [weak self] in
            guard let self else { return false }
            popover?.alphaValue = 0
            guard await live.accept(mark) else {
                popover?.alphaValue = 1
                return false
            }
            closeAll()
            return true
        } ignore: { [weak self] in
            self?.live.ignore(mark)
            self?.closeAll()
        } copy: { [weak self] in
            Clipboard.set(mark.edit.after)
            Task {
                try? await Task.sleep(for: .milliseconds(900))
                self?.closeAll()
            }
        }
        show(card, at: Placement(word: box))
    }

    func showIcon(for selection: Selection) {
        closeAll()
        OpenAIClient.warmUp()
        let panel = FloatingPanel(IconButton(size: selection.placement.iconSize) { [weak self] in self?.open(selection) })
        pointer = selection.placement.anchor
        panel.setFrame(selection.placement.icon(on: screen.insetBy(dx: 4, dy: 4)), display: true)
        panel.orderFrontRegardless()
        icon = panel
    }

    func hideIcon() {
        icon?.orderOut(nil)
        icon = nil
    }

    func closeAll() {
        opening?.cancel()
        opening = nil
        hideIcon()
        model?.cancel()
        model = nil
        popover?.orderOut(nil)
        popover = nil
        isCard = false
    }

    private func open(_ selection: Selection) {
        opening?.cancel()
        opening = Task {
            var text = selection.text
            if text == nil { text = await Clipboard.copySelection() }
            guard !Task.isCancelled else { return }
            hideIcon()
            present(text ?? "", selection)
            opening = nil
        }
    }

    private func present(_ text: String, _ selection: Selection) {
        let model = PopoverModel(text: text, selection: selection, canReplace: selection.canReplace, known: live.knownReview(of: SelectedText(text).body), close: { [weak self] in self?.closeAll() }, openSettings: { [weak self] in
            self?.closeAll()
            self?.openSettings()
        })
        self.model = model
        model.setHidden = { [weak self] in self?.popover?.alphaValue = $0 ? 0 : 1 }
        if model.source.body.isEmpty { model.select(.fix) } // Only shows why there is no text.
        show(PopoverView(model: model), at: selection.placement)
    }

    private func show(_ view: some View, at placement: Placement) {
        let panel = FloatingPanel(view.onGeometryChange(for: CGSize.self, of: \.size) { [weak self] in self?.place($0, at: placement) })
        popover = panel
        place(panel.contentView?.fittingSize ?? CGSize(width: 400, height: 200), at: placement)
        panel.orderFrontRegardless()
    }

    private func place(_ size: CGSize, at placement: Placement) {
        guard let popover, size.width > 0, size.height > 0 else { return }
        popover.setFrame(placement.popover(size, on: screen.insetBy(dx: 8, dy: 8)), display: true)
        popover.invalidateShadow()
    }

    private var screen: CGRect {
        (NSScreen.screens.first { $0.frame.contains(pointer) } ?? NSScreen.main)?.visibleFrame ?? .zero
    }
}

struct IconButton: View {
    var size = Placement.iconSize
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            MarkView(size: size * 2 / 3)
                .scaleEffect(isHovering ? 1.12 : 1)
                .frame(width: size, height: size)
                .background(Color(\.surface), in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(\.border)))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .accessibilityLabel(Phrase.openApp.text)
    }
}

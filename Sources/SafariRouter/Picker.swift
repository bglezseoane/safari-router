import AppKit
import RouterCore

/// Asks where to open a link: a small floating list at the mouse position
/// with every profile plus the private window. Returns nil when dismissed.
@MainActor
func pickTarget(profiles: [String]) async -> Target? {
    await withCheckedContinuation { continuation in
        PickerPanel.present(profiles: profiles) { continuation.resume(returning: $0) }
    }
}

private final class PickerPanel: NSPanel, NSWindowDelegate {
    private static var current: PickerPanel?

    private var completion: ((Target?) -> Void)?
    private let targets: [Target]

    override var canBecomeKey: Bool { true }

    static func present(profiles: [String], completion: @escaping (Target?) -> Void) {
        let panel = PickerPanel(profiles: profiles, completion: completion)
        current = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private init(profiles: [String], completion: @escaping (Target?) -> Void) {
        self.completion = completion
        self.targets = profiles.map(Target.profile) + [.privateWindow]

        let isSpanish = Locale.current.language.languageCode?.identifier == "es"
        let list = PickerList(
            titles: profiles + [isSpanish ? "Privado" : "Private"],
            separatorBeforeLast: !profiles.isEmpty)

        super.init(
            contentRect: NSRect(origin: .zero, size: list.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        delegate = self

        let background = NSVisualEffectView(frame: NSRect(origin: .zero, size: list.fittingSize))
        background.material = .menu
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 10
        background.layer?.masksToBounds = true
        list.frame = background.bounds
        background.addSubview(list)
        contentView = background

        list.onChoose = { [weak self] index in
            guard let self else { return }
            self.finish(index.map { self.targets[$0] })
        }
        makeFirstResponder(list)
        setFrameOrigin(Self.origin(for: frame.size))
    }

    /// Top-left corner at the mouse, kept inside the visible screen.
    private static func origin(for size: NSSize) -> NSPoint {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(origin: .zero, size: size)
        let x = min(max(mouse.x, visible.minX), visible.maxX - size.width)
        let y = min(max(mouse.y - size.height, visible.minY), visible.maxY - size.height)
        return NSPoint(x: x, y: y)
    }

    func windowDidResignKey(_ notification: Notification) {
        finish(nil)
    }

    private func finish(_ target: Target?) {
        guard let completion else { return }
        self.completion = nil
        orderOut(nil)
        Self.current = nil
        completion(target)
    }
}

private final class PickerList: NSView {
    var onChoose: ((Int?) -> Void)?

    private let titles: [String]
    private let separatorBeforeLast: Bool
    private var selected = 0 { didSet { needsDisplay = true } }

    private let rowHeight: CGFloat = 26
    private let padding: CGFloat = 6
    private let separatorHeight: CGFloat = 9
    private let font = NSFont.menuFont(ofSize: 0)

    init(titles: [String], separatorBeforeLast: Bool) {
        self.titles = titles
        self.separatorBeforeLast = separatorBeforeLast
        super.init(frame: .zero)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override var fittingSize: NSSize {
        let widest = titles.map { ($0 as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        return NSSize(
            width: max(180, widest + 70),
            height: CGFloat(titles.count) * rowHeight + 2 * padding
                + (separatorBeforeLast ? separatorHeight : 0))
    }

    private func rowRect(_ index: Int) -> NSRect {
        var y = padding + CGFloat(index) * rowHeight
        if separatorBeforeLast, index == titles.count - 1 { y += separatorHeight }
        return NSRect(x: padding, y: y, width: bounds.width - 2 * padding, height: rowHeight)
    }

    private func row(at point: NSPoint) -> Int? {
        titles.indices.first { rowRect($0).contains(point) }
    }

    override func draw(_ dirtyRect: NSRect) {
        for (index, title) in titles.enumerated() {
            let rect = rowRect(index)
            let isSelected = index == selected
            if isSelected {
                NSColor.selectedContentBackgroundColor.setFill()
                NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5).fill()
            }
            let color: NSColor = isSelected ? .white : .labelColor
            let textY = rect.minY + (rowHeight - font.boundingRectForFont.height) / 2 + 1
            // Rows beyond the ninth have no shortcut key.
            if index < 9 {
                ("\(index + 1)" as NSString).draw(
                    at: NSPoint(x: rect.minX + 10, y: textY),
                    withAttributes: [
                        .font: font,
                        .foregroundColor: isSelected ? color : NSColor.secondaryLabelColor,
                    ])
            }
            (title as NSString).draw(
                at: NSPoint(x: rect.minX + 34, y: textY),
                withAttributes: [.font: font, .foregroundColor: color])
        }
        if separatorBeforeLast {
            let y = rowRect(titles.count - 1).minY - separatorHeight / 2
            NSColor.separatorColor.setFill()
            NSRect(x: padding + 8, y: y, width: bounds.width - 2 * padding - 16, height: 1).fill()
        }
    }

    override func mouseMoved(with event: NSEvent) {
        if let index = row(at: convert(event.locationInWindow, from: nil)) { selected = index }
    }

    override func mouseUp(with event: NSEvent) {
        if let index = row(at: convert(event.locationInWindow, from: nil)) { onChoose?(index) }
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53:  // Esc
            onChoose?(nil)
        case 36, 76:  // Return, Enter
            onChoose?(selected)
        case 125:  // Down
            selected = (selected + 1) % titles.count
        case 126:  // Up
            selected = (selected + titles.count - 1) % titles.count
        default:
            // The picker modifier may still be held, so read the bare key.
            if let digit = event.charactersIgnoringModifiers.flatMap(Int.init),
                (1...min(9, titles.count)).contains(digit)
            {
                onChoose?(digit - 1)
            }
        }
    }
}

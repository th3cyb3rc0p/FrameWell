// Framewell additions, 2026-12-15. GPL-3.0.
import Cocoa

enum ShelfStyle {
    static let ink = NSColor.fw(0x172939)
    static let quiet = NSColor.fw(0x586c7c)
    static let mint = NSColor.fw(0x75e8ce)
    static let teal = NSColor.fw(0x06766c)
    static let paper = NSColor.fw(0xf5f7f9)
    static let line = NSColor.fw(0xdce4e9)
    static let sidebar = NSColor.fw(0x132332)

    static func label(_ value: String, _ size: CGFloat, _ weight: NSFont.Weight = .regular,
                      _ color: NSColor = ink) -> NSTextField {
        let label = NSTextField(labelWithString: value)
        label.font = .systemFont(ofSize: size,weight: weight)
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        return label
    }
}

final class ShelfButton: NSButton {
    enum Style { case sidebar, primary, plain, secondary }
    private let style: Style
    private let glyph: String
    private var hover = false
    private var area: NSTrackingArea?
    var detail = "" { didSet { needsDisplay = true } }
    var chosen = false { didSet { needsDisplay = true } }
    var invoke: (() -> Void)?
    init(_ name: String, _ glyph: String, _ style: Style = .secondary, perform: (() -> Void)? = nil) {
        self.style = style
        self.glyph = glyph
        self.invoke = perform
        super.init(frame: .zero)
        title = name
        isBordered = false
        setButtonType(.momentaryPushIn)
        setAccessibilityLabel(name)
        target = self
        action = #selector(run)
        focusRingType = .exterior
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func run() { invoke?() }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let tracking = NSTrackingArea(rect: bounds,options:[.activeInKeyWindow,.mouseEnteredAndExited,.inVisibleRect],owner:self)
        addTrackingArea(tracking)
        area = tracking
    }
    override func mouseEntered(with event: NSEvent) { hover = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hover = false; needsDisplay = true }
    override func resetCursorRects() { if isEnabled { addCursorRect(bounds,cursor:.pointingHand) } }
    override func draw(_ dirtyRect: NSRect) {
        let active = (hover || isHighlighted) && isEnabled
        let side = style == .sidebar
        let fg: NSColor
        let bg: NSColor
        switch style {
        case .sidebar:
            fg = chosen ? ShelfStyle.mint : NSColor.fw(0xdee8ef)
            bg = chosen ? .fw(0x21434b) : (active ? .fw(0x253848) : .clear)
        case .primary:
            fg = .white
            bg = active ? .fw(0x095e59) : ShelfStyle.teal
        case .plain:
            fg = ShelfStyle.teal
            bg = active ? .fw(0xe0eeec) : .clear
        case .secondary:
            fg = chosen ? ShelfStyle.teal : ShelfStyle.ink
            bg = active || chosen ? .fw(0xe3f2ef) : .white
        }
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5,dy: 0.5),xRadius: 8,yRadius: 8)
        bg.withAlphaComponent(isEnabled ? bg.alphaComponent : 0.48).setFill()
        shape.fill()
        if style == .secondary {
            (active || chosen ? ShelfStyle.teal : ShelfStyle.line).setStroke()
            shape.stroke()
        }
        let color = isEnabled ? fg : .fw(0x97a5ad)
        let font = NSFont.systemFont(ofSize: side ? 13 : 12.5, weight: chosen || style == .primary ? .semibold : .medium)
        let attrs: [NSAttributedString.Key:Any] = [.font:font,.foregroundColor:color]
        let ts = (title as NSString).size(withAttributes: attrs)
        let iconWidth: CGFloat = glyph.isEmpty ? 0 : (side ? 27 : 22)
        let x = side ? CGFloat(12) : floor((bounds.width - ts.width - iconWidth)/2)
        if !glyph.isEmpty, let icon = NSImage(systemSymbolName: glyph, accessibilityDescription: title)?
            .withSymbolConfiguration(.init(pointSize: side ? 14 : 13, weight: .medium)) {
            let factor = min(17/icon.size.width,17/icon.size.height)
            let w = factor*icon.size.width, h = factor*icon.size.height
            let rect = NSRect(x: x+(17-w)/2, y: (bounds.height-h)/2, width: w,height:h)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current?.cgContext.beginTransparencyLayer(auxiliaryInfo: nil)
            icon.draw(in: rect,from: .zero,operation: .sourceOver,fraction: 1,respectFlipped: true,hints: nil)
            (glyph == "record.circle" ? NSColor.fw(0xff887d) : color).setFill()
            rect.fill(using: .sourceIn)
            NSGraphicsContext.current?.cgContext.endTransparencyLayer()
            NSGraphicsContext.restoreGraphicsState()
        }
        (title as NSString).draw(at: CGPoint(x: x+iconWidth,y: floor((bounds.height-ts.height)/2)),withAttributes: attrs)
        if !detail.isEmpty {
            let details: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize: 11,weight: .medium),
                                                        .foregroundColor: chosen ? ShelfStyle.mint : NSColor.fw(0x95aabb)]
            let size = (detail as NSString).size(withAttributes: details)
            if bounds.width-size.width-12 > x+iconWidth+ts.width+3 {
                (detail as NSString).draw(at: CGPoint(x: bounds.width-size.width-12,y: floor((bounds.height-size.height)/2)),withAttributes: details)
            }
        }
    }
}

class ShelfSurface: NSView {
    override var isFlipped: Bool { true }
    var onLayout: (() -> Void)?
    override func layout() { super.layout(); onLayout?() }
}

final class ShelfBackdrop: ShelfSurface {
    static let rail: CGFloat = 222
    var onFiles: (([URL]) -> Void)?
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        sender.draggingPasteboard.availableType(from: [.fileURL]) == nil ? [] : .copy
    }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly:true]) as? [URL], !urls.isEmpty, let onFiles else { return false }
        onFiles(urls)
        return true
    }
    override var mouseDownCanMoveWindow: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        ShelfStyle.paper.setFill()
        bounds.fill()
        let rail = Self.rail
        ShelfStyle.sidebar.setFill()
        NSRect(x: 0,y: 0,width: rail,height: bounds.height).fill()
        ShelfStyle.line.setFill()
        for y in [CGFloat(94),bounds.height-63] {
            NSRect(x: rail,y: y,width: bounds.width-rail,height: 1).fill()
        }
        NSColor.fw(0x2e4252).setFill()
        NSRect(x: 20,y: bounds.height-63,width: rail-40,height: 1).fill()
    }
}

final class ShelfHero: NSView {
    private let scene = NSImage(cgImage: FrameArt.landscape(alternate: true), size: .zero)
    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 32,dy: 27)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = .fw(0x202e45,0.2)
        shadow.shadowBlurRadius = 20
        shadow.shadowOffset = CGSize(width: 0,height: -6)
        shadow.set()
        NSColor.white.setFill()
        NSBezierPath(roundedRect: rect,xRadius: 16,yRadius: 16).fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: rect,xRadius: 16,yRadius: 16).addClip()
        scene.draw(in: rect)
        FrameArt.marks(in: rect.insetBy(dx: 18,dy: 18),width: 2.5,length: 17,radius: 5,color: .white)
        NSGraphicsContext.restoreGraphicsState()
    }
}

final class LibraryCard: NSCollectionViewItem {
    static let reuse = NSUserInterfaceItemIdentifier("FramewellCard")
    private let photo = NSImageView()
    private let name = ShelfStyle.label("", 13, .semibold)
    private let subtitle = ShelfStyle.label("", 11, .regular, ShelfStyle.quiet)
    private let star = NSImageView()
    private var representedURL: URL?
    private static let previews = NSCache<NSURL,NSImage>()
    private static let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 3
        queue.qualityOfService = .userInitiated
        return queue
    }()
    private var decode: Operation?
    override var isSelected: Bool { didSet { updateBorder() } }
    override var highlightState: NSCollectionViewItem.HighlightState { didSet { updateBorder() } }
    var onDoubleClick: (() -> Void)?

    override func loadView() {
        let host = ShelfSurface()
        view = host
        host.wantsLayer = true
        host.layer?.cornerRadius = 12
        photo.imageScaling = .scaleProportionallyUpOrDown
        photo.wantsLayer = true
        photo.layer?.backgroundColor = NSColor.fw(0xe8eef2).cgColor
        photo.layer?.cornerRadius = 7
        photo.layer?.masksToBounds = true
        star.image = NSImage(systemSymbolName: "star.fill",accessibilityDescription: "Favorite")
        star.contentTintColor = .fw(0xe7951b)
        for v in [photo,name,subtitle,star] { host.addSubview(v) }
        let gesture = NSClickGestureRecognizer(target: self, action: #selector(edit))
        gesture.numberOfClicksRequired = 2
        host.addGestureRecognizer(gesture)
        host.onLayout = { [weak self] in
            guard let self else { return }
            let w = self.view.bounds.width, h = self.view.bounds.height
            self.photo.frame = NSRect(x: 8,y: 8,width: max(0,w-16),height: max(0,h-66))
            self.name.frame = NSRect(x: 13,y: h-48,width: max(0,w-43),height: 18)
            self.subtitle.frame = NSRect(x: 13,y: h-27,width: max(0,w-24),height: 15)
            self.star.frame = NSRect(x: w-30,y: h-49,width: 17,height: 17)
        }
        updateBorder()
    }
    @objc private func edit() { onDoubleClick?() }
    private func updateBorder() {
        guard isViewLoaded else { return }
        let active = isSelected || highlightState == .forSelection
        view.layer?.backgroundColor = (active ? NSColor.fw(0xe4f5f0) : NSColor.white).cgColor
        view.layer?.borderColor = (active ? ShelfStyle.teal : ShelfStyle.line).cgColor
        view.layer?.borderWidth = active ? 2 : 1
    }
    override func prepareForReuse() {
        super.prepareForReuse()
        decode?.cancel()
        representedURL = nil
        photo.image = nil
        onDoubleClick = nil
    }
    func configure(title: String, details: String, favorite: Bool, urls: [URL]) {
        _ = view
        name.stringValue = title
        subtitle.stringValue = details
        star.isHidden = !favorite
        view.toolTip = title + "  •  " + details
        updateBorder()
        decode?.cancel()
        representedURL = urls.last
        guard let key = representedURL else { return }
        Self.previews.totalCostLimit = 48 * 1024 * 1024
        photo.image = Self.previews.object(forKey: key as NSURL)
        guard photo.image == nil else { return }
        let work = BlockOperation { [weak self] in
            guard let image = HistoryImageSnapshot.preview(at: urls) else { return }
            DispatchQueue.main.async {
                guard let self, self.representedURL == key else { return }
                let thumb = NSImage(cgImage: image, size: .zero)
                Self.previews.setObject(thumb,forKey: key as NSURL,cost: image.bytesPerRow*image.height)
                self.photo.image = thumb
            }
        }
        decode = work
        Self.queue.addOperation(work)
    }
}


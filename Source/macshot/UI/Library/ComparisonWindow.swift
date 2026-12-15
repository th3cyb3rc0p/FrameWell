// Framewell additions, 2026-12-15. GPL-3.0.
import Cocoa
import UniformTypeIdentifiers

final class ComparisonCanvas: NSView {
    var comparison: FrameComparison? { didSet { needsDisplay = true } }
    var reversed = false { didSet { needsDisplay = true } }
    var isDifference = false { didSet { needsDisplay = true } }
    var position = 0.5 { didSet { needsDisplay = true } }
    var onSlide: ((Double) -> Void)?
    private var imageFrame: NSRect {
        guard let source = comparison?.left else { return .zero }
        let ratio = min(bounds.width / CGFloat(source.width), bounds.height / CGFloat(source.height))
        let w = CGFloat(source.width)*ratio, h = CGFloat(source.height)*ratio
        return NSRect(x: (bounds.width-w)/2, y: (bounds.height-h)/2, width: w, height: h)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let comparison, let context = NSGraphicsContext.current?.cgContext else { return }
        let box = imageFrame
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: box, xRadius: 8, yRadius: 8).addClip()
        NSColor.fw(0x303941).setFill()
        box.fill()
        context.interpolationQuality = .high
        if isDifference {
            context.draw(comparison.difference, in: box)
        } else {
            let x = box.minX + box.width * position
            context.saveGState()
            context.clip(to: CGRect(x: box.minX,y: box.minY,width: x-box.minX,height: box.height))
            context.draw(reversed ? comparison.right : comparison.left, in: box)
            context.restoreGState()
            context.saveGState()
            context.clip(to: CGRect(x: x,y: box.minY,width: box.maxX-x,height: box.height))
            context.draw(reversed ? comparison.left : comparison.right, in: box)
            context.restoreGState()
            if position > 0 && position < 1 {
                NSColor.white.setFill()
                CGRect(x: x-1,y: box.minY,width: 2,height: box.height).fill()
                let knob = NSRect(x: x-16,y: box.midY-16,width: 32,height: 32)
                NSBezierPath(ovalIn: knob).fill()
                let symbol = NSImage(systemSymbolName: "chevron.left.forwardslash.chevron.right", accessibilityDescription: nil)
                let arrows = NSImage(systemSymbolName: "arrow.left.and.right", accessibilityDescription: nil) ?? symbol
                if let image = arrows?.withSymbolConfiguration(.init(paletteColors: [.fw(0x102c41)])) {
                    image.draw(in: knob.insetBy(dx: 6,dy: 7))
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    override func resetCursorRects() {
        if !isDifference { addCursorRect(imageFrame, cursor: .resizeLeftRight) }
    }
    override func mouseDown(with event: NSEvent) { mouseDragged(with: event) }
    override func mouseDragged(with event: NSEvent) {
        guard !isDifference, imageFrame.width > 0 else { return }
        let x = convert(event.locationInWindow, from: nil).x
        position = max(0, min(1, (x-imageFrame.minX)/imageFrame.width))
        onSlide?(position)
    }
}

final class ComparisonWindow: NSObject, NSWindowDelegate {
    private let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 974, height: 674),
                                  styleMask: [.titled,.closable,.miniaturizable,.resizable],
                                  backing: .buffered, defer: false)
    private let canvas = ComparisonCanvas()
    private let info = NSTextField(labelWithString: "")
    private let left = NSTextField(labelWithString: "")
    private let right = NSTextField(labelWithString: "")
    private let slider = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let mode = NSSegmentedControl(labels: ["Wipe", "Difference"], trackingMode: .selectOne, target: nil, action: nil)
    private let swap = NSButton(title: "Swap", target: nil, action: nil)
    private let export = NSButton(title: "Save PNG…", target: nil, action: nil)
    private let title = NSTextField(labelWithString: "Compare")
    private var names = ("","")
    private var loadID = UUID()
    private var job: MediaExportCoordinator.Job?
    var didClose: (() -> Void)?

    override init() {
        super.init()
        panel.title = "Framewell • Compare"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.backgroundColor = .fw(0x121b27)
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 750,height: 490)
        panel.center()
        panel.delegate = self
        title.font = .systemFont(ofSize: 21,weight: .bold)
        info.font = .systemFont(ofSize: 12,weight: .medium)
        info.textColor = .fw(0xa6c0ce)
        left.textColor = .fw(0x7df4d4)
        right.textColor = .fw(0xffbe94)
        right.alignment = .right
        left.lineBreakMode = .byTruncatingMiddle
        right.lineBreakMode = .byTruncatingMiddle
        left.font = .systemFont(ofSize: 12,weight: .semibold)
        right.font = left.font
        mode.selectedSegment = 0
        mode.target = self
        mode.action = #selector(updateMode)
        slider.target = self
        slider.action = #selector(slide)
        slider.setAccessibilityLabel("Wipe position")
        canvas.onSlide = { [weak self] x in self?.slider.doubleValue = x }
        swap.target = self
        swap.action = #selector(swapImages)
        export.target = self
        export.action = #selector(save)
        export.bezelColor = .fw(0x077b71)
        for view in [title,info,left,right,canvas,mode,slider,swap,export] {
            panel.contentView?.addSubview(view)
        }
        layout()
    }

    private func layout() {
        guard let bounds = panel.contentView?.bounds else { return }
        let w = bounds.width, h = bounds.height
        title.frame = NSRect(x: 25,y: h-46,width: 225,height: 30)
        mode.frame = NSRect(x: w/2-89,y: h-48,width: 178,height: 32)
        swap.frame = NSRect(x: w-216,y: h-48,width: 80,height: 32)
        export.frame = NSRect(x: w-136,y: h-48,width: 114,height: 32)
        canvas.frame = NSRect(x: 26,y: 82,width: w-52,height: h-148)
        left.frame = NSRect(x: 25,y: 47,width: w*0.29-33,height: 18)
        slider.frame = NSRect(x: w*0.29,y: 43,width: w*0.42,height: 24)
        right.frame = NSRect(x: w*0.71+8,y: 47,width: w*0.29-33,height: 18)
        info.frame = NSRect(x: 25,y: 15,width: w-50,height: 18)
        info.alignment = .center
    }

    func show(files: (URL, URL)?, names: (String,String)) {
        let id = UUID()
        loadID = id
        self.names = names
        title.stringValue = files == nil ? "Sample comparison" : "Compare captures"
        canvas.comparison = nil
        canvas.reversed = false
        mode.selectedSegment = 0
        slider.doubleValue = 0.5
        slide()
        updateMode()
        panel.makeKeyAndOrderFront(nil)
        let sample = files == nil ? (FrameArt.landscape(alternate: false), FrameArt.landscape(alternate: true)) : nil
        Task { [weak self] in
            do {
                let result = try await MediaExportIO.perform {
                    if let files { return try FrameComparison.load(files.0,files.1) }
                    guard let sample else { throw CocoaError(.fileReadUnknown) }
                    return try FrameComparison(sample.0, sample.1)
                }
                guard let self, self.loadID == id else { return }
                self.canvas.comparison = result
                self.updateMode()
            } catch {
                if self?.loadID == id { self?.info.stringValue = "Couldn’t compare these files. " + error.localizedDescription }
            }
        }
    }

    @objc private func updateMode() {
        let diff = mode.selectedSegment == 1
        canvas.isDifference = diff
        panel.invalidateCursorRects(for: canvas)
        swap.isEnabled = !diff && canvas.comparison != nil
        slider.isEnabled = swap.isEnabled
        left.stringValue = canvas.reversed ? names.1 : names.0
        right.stringValue = canvas.reversed ? names.0 : names.1
        export.isEnabled = canvas.comparison != nil && job == nil
        guard let result = canvas.comparison else { info.stringValue = "Preparing comparison…"; return }
        let size = "\(result.left.width) × \(result.left.height)" + (result.sampled ? " preview" : " px")
        let percent = String(format: "%.2f%%", result.fraction*100)
        info.stringValue = diff ? "Coral marks changed pixels   •   \(percent) changed   •   \(size)   •   Aligned top left"
                                : "Drag the divider to compare   •   \(size)   •   Aligned top left"
    }
    @objc private func slide() { canvas.position = slider.doubleValue }
    @objc private func swapImages() { canvas.reversed.toggle(); updateMode() }

    @objc private func save() {
        guard let result = canvas.comparison, job == nil else { return }
        let diff = canvas.isDifference, position = canvas.position, reversed = canvas.reversed
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.png]
        picker.nameFieldStringValue = diff ? "Difference.png" : "Comparison.png"
        picker.beginSheetModal(for: panel) { [weak self] response in
            guard response == .OK, let url = picker.url, let self else { return }
            let lease = SaveDirectoryLease(alreadyAccessing: url.startAccessingSecurityScopedResource() ? url : nil)
            self.export.isEnabled = false
            self.job = MediaExportCoordinator.shared.start(title: "Comparison", status: "Saving PNG…") { cancel,_ in
                try await MediaExportIO.perform {
                    defer { withExtendedLifetime(lease) {} }
                    let save = try AtomicMediaSave(destinationURL: url)
                    let image = try diff ? result.difference : result.split(at: position, reversed: reversed)
                    try LibraryExport.write(image, to: save.stagingURL)
                    try save.commit { try cancel.beginPublication() }
                }
            } completion: { [weak self] outcome in
                self?.job = nil
                self?.updateMode()
                switch outcome {
                case .success: NSWorkspace.shared.activateFileViewerSelecting([url])
                case .failure(let error): NSApp.presentError(error)
                }
            }
        }
    }
    func owns(_ window: NSWindow) -> Bool { window === panel }
    func windowDidResize(_ notification: Notification) { layout() }
    func windowWillClose(_ notification: Notification) {
        loadID = UUID()
        canvas.comparison = nil
        didClose?()
    }
}


// Framewell additions, 2026-12-15. GPL-3.0.
import Cocoa
import UniformTypeIdentifiers

private final class LibraryPanel: NSWindow {
    var onKey: ((NSEvent) -> Bool)?
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if !(firstResponder is NSTextView), onKey?(event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
    override func keyDown(with event: NSEvent) {
        if onKey?(event) != true { super.keyDown(with: event) }
    }
}

final class LibraryWindow: NSObject, NSWindowDelegate, NSCollectionViewDataSource,
                           NSCollectionViewDelegate, NSSearchFieldDelegate {
    enum Action {
        case area, screen, scroll, read, lastArea, quick, record, gif, recordScreen, video, recordings, settings, edit(String), pin(NSImage), closed
    }
    var onAction: ((Action) -> Void)?
    private let history: ScreenshotHistory
    private let index: LibraryIndex
    private let panel = LibraryPanel(contentRect: NSRect(x: 0,y: 0,width: 1050,height: 710),
        styleMask: [.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],
        backing: .buffered, defer: false)
    private let content = ShelfBackdrop()
    private let title = ShelfStyle.label("All captures",25,.bold)
    private let message = ShelfStyle.label("",12,.regular,ShelfStyle.quiet)
    private let summary = ShelfStyle.label("",12,.medium,ShelfStyle.quiet)
    private let search = NSSearchField()
    private let add = ShelfButton("Import","square.and.arrow.down")
    private let capture = ShelfButton("Capture","chevron.down",.primary)
    private let settings = ShelfButton("Settings","gearshape",.sidebar)
    private let scroll = NSScrollView()
    private let grid = NSCollectionView()
    private let flow = NSCollectionViewFlowLayout()
    private let hero = ShelfHero()
    private let welcome = ShelfStyle.label("",24,.bold)
    private let hint = ShelfStyle.label("",14,.regular,ShelfStyle.quiet)
    private let start = ShelfButton("Capture area","viewfinder",.primary)
    private let sample = ShelfButton("Try comparison","rectangle.split.2x1")
    private let edit = ShelfButton("Edit","pencil")
    private let copy = ShelfButton("Copy","doc.on.doc")
    private let favorite = ShelfButton("Favorite","star")
    private let compare = ShelfButton("Compare","rectangle.split.2x1")
    private let export = ShelfButton("Export","square.and.arrow.up",.primary)
    private let more = ShelfButton("More","ellipsis.circle")
    private let all = ShelfButton("Select all","checkmark.circle",.plain)
    private let clipboard = ShelfButton("Paste image","doc.on.clipboard",.plain)
    private let compareWindow = ComparisonWindow()
    private var filters: [ShelfButton] = []
    private var shortcuts: [(ShelfButton,HotkeyManager.HotkeySlot)] = []
    private var entries: [HistoryEntry] = []
    private var filter: LibraryIndex.Filter = .all
    private var exportJob: MediaExportCoordinator.Job?
    private var importing = false
    private var pruneScheduled = false
    private var selected: [HistoryEntry] {
        grid.selectionIndexPaths.map(\.item).sorted().compactMap { entries.indices.contains($0) ? entries[$0] : nil }
    }
    private var query: String { search.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) }

    init(history: ScreenshotHistory, index: LibraryIndex = LibraryIndex()) {
        self.history = history
        self.index = index
        super.init()
        panel.title = "Framewell Library"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.appearance = NSAppearance(named: .aqua)
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 932,height: 664)
        panel.contentView = content
        panel.center()
        panel.delegate = self
        panel.onKey = { [weak self] event in self?.handleKey(event) ?? false }
        configureSidebar()
        configureLibrary()
        content.onLayout = { [weak self] in self?.layout() }
        index.onProgress = { [weak self] in self?.refreshResults() }
        compareWindow.didClose = { [weak self] in self?.onAction?(.closed) }
        NotificationCenter.default.addObserver(self, selector: #selector(reload),
            name: ScreenshotHistory.didChange, object: history)
        layout()
        reload()
    }
    func owns(_ window: NSWindow) -> Bool { window === panel || compareWindow.owns(window) }
    func show() {
        reload()
        NSApp.setActivationPolicy(.regular)
        if panel.isMiniaturized { panel.deminiaturize(nil) }
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeFirstResponder(grid)
    }
    func windowDidBecomeKey(_ notification: Notification) {
        for (button,slot) in shortcuts {
            let value = HotkeyManager.readHotkey(for: slot)
            button.detail = value == (0,0) ? "" : HotkeyManager.displayString(for: slot)
        }
    }
    func windowWillClose(_ notification: Notification) {
        search.stringValue = ""
        index.clear()
        onAction?(.closed)
    }

    private func configureSidebar() {
        let logo = NSImageView(image: NSImage(cgImage: FrameArt.icon(),size: .zero))
        logo.imageScaling = .scaleProportionallyUpOrDown
        logo.frame = NSRect(x: 17,y: 41,width: 46,height: 46)
        content.addSubview(logo)
        let brand = ShelfStyle.label("Framewell",21,.bold,.white)
        brand.frame = NSRect(x: 69,y: 50,width: 145,height: 28)
        content.addSubview(brand)
        func header(_ text: String, at y: CGFloat) {
            let label = ShelfStyle.label(text,10.5,.semibold,.fw(0x91a6b8))
            label.attributedStringValue = NSAttributedString(string: text,
                attributes: [.kern:1.25,.font:label.font!,.foregroundColor:label.textColor!])
            label.frame = NSRect(x: 25,y: y,width: 190,height: 16)
            content.addSubview(label)
        }
        func addRow(_ button: ShelfButton, at y: CGFloat) {
            button.frame = NSRect(x: 13,y: y,width: 196,height: 36)
            content.addSubview(button)
        }
        header("LIBRARY",at: 111)
        for item in LibraryIndex.Filter.allCases {
            let glyph = ["square.grid.2x2","star","slider.horizontal.3"][item.rawValue]
            let button = ShelfButton(item.title,glyph,.sidebar) { [weak self] in self?.select(item) }
            addRow(button, at: 134+CGFloat(item.rawValue)*38)
            filters.append(button)
        }
        func item(_ title: String, _ symbol: String, _ action: Action, _ y: CGFloat, _ slot: HotkeyManager.HotkeySlot? = nil) {
            let button = ShelfButton(title,symbol,.sidebar) { [weak self] in self?.onAction?(action) }
            if let slot { shortcuts.append((button,slot)) }
            addRow(button,at:y)
        }
        header("CAPTURE",at: 266)
        item("Capture area","viewfinder",.area,289,.captureArea)
        item("Full screen","display",.screen,327,.captureFullScreen)
        item("Scroll capture","arrow.up.and.down.square",.scroll,365,.scrollCapture)
        item("Read text & QR","text.viewfinder",.read,403,.captureOCR)
        header("VIDEO",at: 456)
        item("Record area","record.circle",.record,479,.recordArea)
        item("Open video","film",.video,517)
        item("Recordings","folder",.recordings,555)
        settings.invoke = { [weak self] in self?.onAction?(.settings) }
        settings.detail = "⌘,"
        content.addSubview(settings)
    }

    private func configureLibrary() {
        for view in [title,message,search,add,capture,scroll,hero,welcome,hint,start,sample,summary,
                     edit,copy,favorite,compare,export,more,all,clipboard] {
            content.addSubview(view)
        }
        welcome.alignment = .center
        hint.alignment = .center
        search.placeholderString = "Search names and text"
        search.toolTip = "Search labels, dates, dimensions and visible text using on-device OCR"
        search.controlSize = .large
        search.delegate = self
        grid.collectionViewLayout = flow
        flow.minimumLineSpacing = 14
        flow.minimumInteritemSpacing = 14
        flow.sectionInset = NSEdgeInsets(top: 20,left: 26,bottom: 20,right: 26)
        grid.register(LibraryCard.self, forItemWithIdentifier: LibraryCard.reuse)
        grid.backgroundColors = [.clear]
        grid.dataSource = self
        grid.delegate = self
        grid.isSelectable = true
        grid.allowsMultipleSelection = true
        grid.allowsEmptySelection = true
        grid.registerForDraggedTypes([.fileURL])
        scroll.documentView = grid
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        add.invoke = { [weak self] in self?.openFiles() }
        capture.invoke = { [weak self] in self?.showCapture() }
        start.invoke = { [weak self] in self?.onAction?(.area) }
        content.registerForDraggedTypes([.fileURL])
        content.onFiles = { [weak self] urls in self?.importFiles(urls) }
        sample.invoke = { [weak self] in self?.showSample() }
        edit.invoke = { [weak self] in self?.openSelected() }
        copy.invoke = { [weak self] in self?.copyImage() }
        favorite.invoke = { [weak self] in self?.toggleStar() }
        compare.invoke = { [weak self] in self?.compareSelection() }
        export.invoke = { [weak self] in self?.showExport() }
        more.invoke = { [weak self] in self?.showMore() }
        all.invoke = { [weak self] in self?.selectAll() }
        clipboard.invoke = { [weak self] in self?.pasteImage() }
        compare.toolTip = "Select exactly two images with Command-click"
        export.toolTip = "Export selected images as PNG, JPEG or a multi-page PDF"
        favorite.toolTip = "Mark favorites. History retention still applies."
    }

    private func layout() {
        let w = content.bounds.width, h = content.bounds.height
        let rail = ShelfBackdrop.rail, body = w-rail, center = rail+body/2
        let margin = rail+26
        settings.frame = NSRect(x: 13,y: h-51,width: 196,height: 38)
        title.frame = NSRect(x: margin,y: 29,width: 211,height: 34)
        message.frame = NSRect(x: margin,y: 63,width: body-50,height: 19)
        capture.frame = NSRect(x: w-131,y: 29,width: 105,height: 34)
        add.frame = NSRect(x: w-232,y: 29,width: 92,height: 34)
        let fieldWidth = max(164,min(260,body-463))
        search.frame = NSRect(x: w-243-fieldWidth,y: 29,width: fieldWidth,height: 34)
        scroll.frame = NSRect(x: rail,y: 95,width: body,height: max(0,h-158))
        let available = scroll.contentSize.width-52
        let columns = max(2,Int((available+14)/214))
        let card = max(160,floor((available-CGFloat(columns-1)*14)/CGFloat(columns)))
        let size = NSSize(width:card,height:floor(card*0.60)+56)
        if size != flow.itemSize { flow.itemSize = size; flow.invalidateLayout() }
        let mid = (h+32)/2
        hero.frame = NSRect(x: center-209,y: mid-194,width: 418,height: 255)
        welcome.frame = NSRect(x: margin,y: mid+55,width: body-52,height: 33)
        hint.frame = NSRect(x: margin,y: mid+96,width: body-52,height: 23)
        start.frame = NSRect(x: center-152,y: mid+142,width: 138,height: 38)
        sample.frame = NSRect(x: center-4,y: mid+142,width: 156,height: 38)
        all.frame = NSRect(x: w-131,y: h-48,width: 107,height: 34)
        clipboard.frame = NSRect(x: w-(entries.isEmpty ? 152 : 257),y: h-48,width: 126,height: 34)
        var right = w-25
        let rows: [(ShelfButton,CGFloat)] = [(export,94),(more,80),(compare,102),(favorite,105),(copy,77),(edit,72)]
        for (button,width) in rows {
            button.frame = NSRect(x:right-width,y:h-48,width:width,height:34)
            right -= width+7
        }
        summary.frame = NSRect(x: margin,y: h-40,width: selected.isEmpty ? body-295 : max(0,right-margin),height: 20)
    }

    private func select(_ choice: LibraryIndex.Filter) {
        filter = choice
        title.stringValue = filter.title
        search.stringValue = ""
        grid.deselectAll(nil)
        reload()
        scroll.contentView.scroll(to: .zero)
    }
    func controlTextDidChange(_ obj: Notification) { reload() }
    @objc private func reload() {
        let values = history.entries
        if !history.hasPendingWrites {
            index.prune(Set(values.map(\.id)))
        } else if !pruneScheduled {
            pruneScheduled = true
            Task { [weak self] in
                guard let self else { return }
                await self.history.waitUntilIdle()
                self.index.prune(Set(self.history.entries.map(\.id)))
                self.pruneScheduled = false
            }
        }
        let urls = values.map { history.fileURL(for: $0) }
        let requested = query.isEmpty ? [] : zip(values,urls).compactMap { index.includes($0,filter: filter) ? $1 : nil }
        index.sync(urls: urls,requested: requested)
        for item in LibraryIndex.Filter.allCases {
            let button = filters[item.rawValue]
            button.chosen = item == filter
            button.detail = String(values.filter { index.includes($0,filter:item) }.count)
        }
        refreshResults()
    }
    private func refreshResults() {
        let ids = Set(selected.map(\.id))
        let text = query
        entries = history.entries.filter { entry in
            index.includes(entry,filter:filter) && (text.isEmpty || index.matches(entry,url:history.fileURL(for:entry),query:text))
        }
        grid.reloadData()
        grid.selectionIndexPaths = Set(entries.indices.compactMap { ids.contains(entries[$0].id) ? IndexPath(item:$0,section:0) : nil })
        let empty = entries.isEmpty, searching = !text.isEmpty
        scroll.isHidden = empty
        for view in [hero,welcome,hint,start,sample] { view.isHidden = !empty }
        var status = "\(entries.count) " + (entries.count == 1 ? "image" : "images")
        if searching && index.pending > 0 { status += "   ·   Reading text in \(index.pending) more…" }
        else if searching && index.failures > 0 { status += "   ·   Text unavailable in \(index.failures) images" }
        else if history.maxEntries == 0 { status = "History is off. Enable it in Settings to keep captures here." }
        else if history.maxEntries != Int.max { status += "   ·   History keeps the latest \(history.maxEntries), including favorites" }
        else { status += "   ·   Local history" }
        message.stringValue = status
        if searching {
            welcome.stringValue = index.pending > 0 ? "Searching captures…" : "No matching captures"
            hint.stringValue = "Try a different word, date or image size."
        } else if filter == .favorites {
            welcome.stringValue = "No favorites yet"
            hint.stringValue = "Select an image in All captures and click Favorite."
        } else if filter == .edited {
            welcome.stringValue = "No edits yet"
            hint.stringValue = "Open a capture, add an annotation and click Done."
        } else {
            welcome.stringValue = "Start with a screenshot"
            hint.stringValue = "Capture part of your screen or drop images here to edit."
        }
        updateActions()
    }

    private func updateActions() {
        let current = selected, n = current.count
        if !importing && exportJob == nil {
            summary.stringValue = n == 0 ? (entries.isEmpty ? "Images stay on this Mac" : "⌘-click to select multiple images") : "\(n) selected"
        }
        for b in [edit,copy,favorite,compare,export,more] { b.isHidden = n == 0 }
        clipboard.isHidden = n > 0
        all.isHidden = n > 0 || entries.isEmpty
        favorite.chosen = n > 0 && current.allSatisfy { index.isFavorite($0.id) }
        favorite.title = favorite.chosen ? "Unstar" : "Favorite"
        edit.isEnabled = n == 1
        copy.isEnabled = n == 1
        compare.isEnabled = n == 2
        export.isEnabled = exportJob == nil
        add.isEnabled = !importing
        clipboard.isEnabled = !importing
        content.needsLayout = true
    }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int { entries.count }
    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
        let item = collectionView.makeItem(withIdentifier: LibraryCard.reuse, for: indexPath)
        let entry = entries[indexPath.item]
        let details = "\(entry.pixelWidth) × \(entry.pixelHeight)   ·   " + entry.timeAgoString
        (item as? LibraryCard)?.configure(title:index.title(entry), details:details, favorite:index.isFavorite(entry.id),
                                          urls:history.previewURLs(for:entry))
        (item as? LibraryCard)?.onDoubleClick = { [weak self] in self?.onAction?(.edit(entry.id)) }
        return item
    }
    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt indexPaths: Set<IndexPath>) { updateActions() }
    func collectionView(_ collectionView: NSCollectionView, didDeselectItemsAt indexPaths: Set<IndexPath>) { updateActions() }
    func collectionView(_ collectionView: NSCollectionView, validateDrop draggingInfo: NSDraggingInfo,
        proposedIndexPath proposedDropIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
        dropOperation proposedDropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
        importing ? [] : .copy
    }
    func collectionView(_ collectionView: NSCollectionView, acceptDrop draggingInfo: NSDraggingInfo,
        indexPath: IndexPath, dropOperation: NSCollectionView.DropOperation) -> Bool {
        guard let urls = draggingInfo.draggingPasteboard.readObjects(forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly:true]) as? [URL], !urls.isEmpty else { return false }
        importFiles(urls)
        return true
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        if KeyboardShortcutMatcher.matches(event,character:"a",modifiers:.command) { selectAll() }
        else if KeyboardShortcutMatcher.matches(event,character:"i",modifiers:.command) { openFiles() }
        else if KeyboardShortcutMatcher.matches(event,character:"v",modifiers:.command) { pasteImage() }
        else if KeyboardShortcutMatcher.matches(event,character:"f",modifiers:.command) { panel.makeFirstResponder(search) }
        else if KeyboardShortcutMatcher.matches(event,character:"c",modifiers:.command) { copyImage() }
        else if event.keyCode == 36 && selected.count == 1 { openSelected() }
        else if event.keyCode == 51 && !selected.isEmpty { removeSelected() }
        else if event.keyCode == 53 { grid.deselectAll(nil); updateActions() }
        else { return false }
        return true
    }
    private func selectAll() {
        grid.selectionIndexPaths = Set(entries.indices.map { IndexPath(item:$0,section:0) })
        updateActions()
    }
    private func openSelected() {
        guard selected.count == 1, let entry = selected.first else { return }
        onAction?(.edit(entry.id))
    }
    private func toggleStar() {
        index.toggle(selected.map(\.id))
        reload()
    }
    private func copyImage() {
        guard selected.count == 1, let entry = selected.first, let image = history.loadImage(for:entry) else { NSSound.beep(); return }
        ImageEncoder.copyToClipboard(image)
    }
    private func showSample() {
        compareWindow.show(files:nil,names:("Morning light","Sail on the lake"))
    }
    private func compareSelection() {
        let items = selected
        guard items.count == 2 else { return }
        compareWindow.show(files:(history.fileURL(for:items[1]),history.fileURL(for:items[0])),
                           names:(index.title(items[1]),index.title(items[0])))
    }


    private func pop(_ menu: NSMenu, by button: NSButton) {
        menu.autoenablesItems = false
        for item in menu.items { item.target = self }
        menu.popUp(positioning: nil,at:NSPoint(x:0,y:button.bounds.maxY), in:button)
    }
    private let captureActions: [(String,Action)] = [
        ("Capture area",.area),("Full screen",.screen),("Last area",.lastArea),("Quick capture",.quick),
        ("Scroll capture",.scroll),("Read text & QR",.read),("Record area",.record),("Record screen",.recordScreen),("Record GIF",.gif)
    ]
    private func showCapture() {
        let menu = NSMenu()
        for (i,action) in captureActions.enumerated() {
            if i == 6 { menu.addItem(.separator()) }
            menu.addItem(withTitle:action.0,action:#selector(runCapture(_:)),keyEquivalent:"").tag = i
        }
        pop(menu,by:capture)
    }
    @objc private func runCapture(_ item: NSMenuItem) { onAction?(captureActions[item.tag].1) }

    private func showMore() {
        let menu = NSMenu()
        if selected.count == 1 {
            menu.addItem(withTitle: "Rename…",action: #selector(renameItem),keyEquivalent: "")
            menu.addItem(withTitle: "Copy recognized text",action: #selector(copyText),keyEquivalent: "")
            menu.addItem(withTitle: "Pin on screen",action: #selector(pin),keyEquivalent: "")
            menu.addItem(.separator())
        }
        menu.addItem(withTitle: "Remove from history…",action: #selector(removeSelected),keyEquivalent: "")
        pop(menu,by:more)
    }
    @objc private func pin() {
        guard let entry = selected.first, let image = history.loadImage(for:entry) else { return }
        onAction?(.pin(image))
    }
    @objc private func copyText() {
        guard let entry = selected.first else { return }
        let url = history.fileURL(for:entry)
        if let text = index.text(url) { publishText(text); return }
        summary.stringValue = "Reading…"
        Task { [weak self] in
            let image = try? await MediaExportIO.perform { HistoryImageSnapshot.preview(at:[url],maximumPixels:3500) }
            guard let image else { self?.notify("Couldn’t read this image."); self?.updateActions(); return }
            VisionOCR.performTextRecognition(cgImage:image) { [weak self] lines,error in
                let text = lines.map(\.text).joined(separator: "\n")
                DispatchQueue.main.async {
                    guard let self, self.panel.isVisible, let current = self.history.entries.first(where: { $0.id == entry.id }),
                          self.history.fileURL(for:current) == url else { return }
                    self.updateActions()
                    if let error { self.notify(error.localizedDescription); return }
                    self.index.index(text,at:url)
                    self.publishText(text)
                }
            }
        }
    }
    private func publishText(_ text: String) {
        guard !text.isEmpty else { notify("No text found in this image."); return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType:.string)
        summary.stringValue = "Copied text"
    }
    @objc private func renameItem() {
        guard let item = selected.first else { return }
        let alert = NSAlert()
        alert.messageText = "Name this capture"
        alert.addButton(withTitle:"Save")
        alert.addButton(withTitle:"Cancel")
        let input = NSTextField(frame:NSRect(x:0,y:0,width:310,height:26))
        input.stringValue = index.title(item)
        alert.accessoryView = input
        alert.window.initialFirstResponder = input
        alert.beginSheetModal(for:panel) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn, self.history.containsEntry(id:item.id) else { return }
            self.index.rename(item.id,input.stringValue)
            self.reload()
        }
    }
    @objc private func removeSelected() {
        let ids = Set(selected.map(\.id))
        guard !ids.isEmpty else { return }
        let alert = NSAlert()
        alert.messageText = ids.count == 1 ? "Remove this image from history?" : "Remove \(ids.count) images from history?"
        alert.informativeText = "This permanently removes the history copies and their editable annotations. Files saved elsewhere are unaffected."
        alert.addButton(withTitle:"Remove").hasDestructiveAction = true
        alert.addButton(withTitle:"Cancel")
        alert.beginSheetModal(for:panel) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            self.history.remove(ids:ids)
            Task { [weak self] in
                await self?.history.waitUntilIdle()
                self?.reload()
            }
        }
    }
    private func notify(_ value: String) {
        let alert = NSAlert()
        alert.messageText = value
        alert.beginSheetModal(for:panel)
    }
    private func openFiles() {
        guard !importing else { return }
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.png,.jpeg,.heic,.tiff,.webP,.bmp]
        picker.allowsMultipleSelection = true
        picker.prompt = "Import"
        picker.beginSheetModal(for:panel) { [weak self] response in
            if response == .OK { self?.importFiles(picker.urls) }
        }
    }
    private func checkLimit(_ count: Int) -> Bool {
        guard history.maxEntries > 0 else {
            notify("History is off. Choose a history size in Settings or use File → Open Image.")
            return false
        }
        guard count <= history.maxEntries else {
            notify("Import up to \(history.maxEntries) images at once or raise the history limit in Settings.")
            return false
        }
        return true
    }
    private func pasteImage() {
        guard !importing, checkLimit(1) else { return }
        guard let image = NSImage(pasteboard:.general) else { notify("Copy an image, then try again."); return }
        select(.all)
        history.add(image:image)
    }
    private func importFiles(_ urls: [URL]) {
        guard !importing, !urls.isEmpty, checkLimit(urls.count) else { return }
        let leases = urls.map { SaveDirectoryLease(alreadyAccessing: $0.startAccessingSecurityScopedResource() ? $0 : nil) }
        select(.all)
        importing = true
        updateActions()
        MediaExportCoordinator.shared.start(title:"Import images",status:"Adding images…") { [self] cancel,progress in
            defer { withExtendedLifetime(leases) {} }
            var problems = 0
            for (i,url) in urls.enumerated() {
                try cancel.check()
                summary.stringValue = "Importing \(i+1) of \(urls.count)…"
                let pixels = try? await MediaExportIO.perform { try Self.readImport(url) }
                if let pixels {
                    let image = NSImage(cgImage:pixels,size:.zero)
                    var identifier: String?
                    let success = await withCheckedContinuation { continuation in
                        identifier = history.add(image:image) { ok in continuation.resume(returning:ok) }
                    }
                    if success, let identifier, history.containsEntry(id:identifier) {
                        index.rename(identifier,url.deletingPathExtension().lastPathComponent)
                    } else { problems += 1 }
                } else { problems += 1 }
                progress(Double(i+1) / Double(urls.count))
            }
            if problems > 0 {
                throw NSError(domain:"Framewell.Import",code:1,userInfo:[NSLocalizedDescriptionKey:
                    "Couldn’t import \(problems) of \(urls.count) images. Check the format and size. The maximum is 64 megapixels per image."])
            }
        } completion: { [weak self] outcome in
            guard let self else { return }
            self.importing = false
            self.reload()
            if case .failure(let error) = outcome { NSApp.presentError(error) }
        }
    }
    nonisolated static func readImport(_ url: URL) throws -> CGImage {
        guard let src = CGImageSourceCreateWithURL(url as CFURL,nil),
              let info = CGImageSourceCopyPropertiesAtIndex(src,0,nil) as? [CFString:Any],
              let w = info[kCGImagePropertyPixelWidth] as? Int, let h = info[kCGImagePropertyPixelHeight] as? Int,
              h > 0, w > 0, w <= 64_000_000/h, max(w,h) <= 65535,
              let result = HistoryImageSnapshot.preview(at:[url],maximumPixels:max(w,h))
        else { throw CocoaError(.fileReadCorruptFile) }
        return result
    }

    private func showExport() {
        let menu = NSMenu()
        for (name,format) in [("PNG images…",LibraryOutput.png),("JPEG images…",.jpeg),("Combined PDF…",.pdf)] {
            menu.addItem(withTitle:name,action:#selector(chooseOutput(_:)),keyEquivalent:"").tag = format.rawValue
        }
        pop(menu,by:export)
    }
    @objc private func chooseOutput(_ sender: NSMenuItem) {
        let files = selected.map { history.fileURL(for:$0) }
        guard !files.isEmpty, let format = LibraryOutput(rawValue:sender.tag), exportJob == nil else { return }
        if format == .pdf {
            let picker = NSSavePanel()
            picker.allowedContentTypes = [.pdf]
            picker.nameFieldStringValue = "Framewell.pdf"
            picker.beginSheetModal(for:panel) { [weak self] result in
                guard result == .OK, let url = picker.url else { return }
                self?.runExport(files,format,url,url)
            }
        } else {
            let picker = NSOpenPanel()
            picker.canChooseDirectories = true
            picker.canChooseFiles = false
            picker.canCreateDirectories = true
            picker.message = "Export \(files.count) images into a new folder in the selected location."
            picker.prompt = "Export"
            picker.beginSheetModal(for:panel) { [weak self] result in
                guard result == .OK, let url = picker.url else { return }
                let folder = url.appendingPathComponent("Framewell " + UUID().uuidString.prefix(8),isDirectory:true)
                self?.runExport(files,format,folder,url)
            }
        }
    }
    private func runExport(_ files: [URL], _ format: LibraryOutput, _ destination: URL, _ scope: URL) {
        let lease = SaveDirectoryLease(alreadyAccessing:scope.startAccessingSecurityScopedResource() ? scope : nil)
        exportJob = MediaExportCoordinator.shared.start(title:"Export captures",status:"Exporting images…") { cancel,progress in
            try await MediaExportIO.perform {
                defer { withExtendedLifetime(lease) {} }
                try LibraryExport.run(files,format:format,destination:destination,cancellation:cancel,progress:progress)
            }
        } completion: { [weak self] outcome in
            self?.exportJob = nil
            self?.updateActions()
            switch outcome {
            case .success: NSWorkspace.shared.activateFileViewerSelecting([destination])
            case .failure(let error): NSApp.presentError(error)
            }
        }
        summary.stringValue = "Exporting…"
        updateActions()
    }
}


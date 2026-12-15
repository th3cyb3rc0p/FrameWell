// Framewell additions, 2026-12-15. GPL-3.0.
import XCTest
import Cocoa
import ImageIO

@MainActor
final class FramewellTests: XCTestCase {
    private func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url,withIntermediateDirectories:false)
        addTeardownBlock { try? FileManager.default.removeItem(at:url) }
        return url
    }
    private func sample(_ alternate: Bool, at url: URL) throws {
        try LibraryExport.write(FrameArt.landscape(alternate:alternate),to:url)
    }

    func testOnePixelChangeAndWipeEndpoints() throws {
        let black = FrameArt.render(width:4,height:3) { NSColor.black.setFill(); NSRect(x:0,y:0,width:4,height:3).fill() }
        let one = FrameArt.render(width:4,height:3) {
            NSColor.black.setFill(); NSRect(x:0,y:0,width:4,height:3).fill()
            NSColor.white.setFill(); NSRect(x:1,y:2,width:1,height:1).fill()
        }
        let result = try FrameComparison(black,one)
        XCTAssertEqual(result.changed,1)
        XCTAssertEqual(result.fraction,1/12.0,accuracy:0.00001)
        XCTAssertEqual(try FrameComparison(black,result.split(at:1,reversed:false)).changed,0)
        XCTAssertEqual(try FrameComparison(one,result.split(at:0,reversed:false)).changed,0)
        XCTAssertEqual(try FrameComparison(one,result.split(at:0.5,reversed:true)).changed,0)
        XCTAssertEqual(try FrameComparison(black,result.split(at:0.5,reversed:false)).changed,0)
    }
    func testDifferentSizeRegistration() throws {
        let a = FrameArt.render(width:5,height:4) { NSColor.red.setFill(); NSRect(x:0,y:0,width:5,height:4).fill() }
        let b = FrameArt.render(width:4,height:2) { NSColor.red.setFill(); NSRect(x:0,y:0,width:4,height:2).fill() }
        let output = try FrameComparison(a,b)
        XCTAssertEqual(output.changed,12)
        XCTAssertEqual(output.difference.width,5)
        XCTAssertEqual(output.difference.height,4)
    }
    func testComparisonAndImport() throws {
        let dir = try folder(), a = dir.appendingPathComponent("a.png"), b = dir.appendingPathComponent("b.png")
        try sample(false,at:a)
        try sample(true,at:b)
        XCTAssertEqual(try LibraryWindow.readImport(a).width,1200)
        XCTAssertEqual(try FrameComparison.load(a,a).changed,0)
        let pair = try FrameComparison.load(a,b)
        XCTAssertGreaterThan(pair.changed,0)
        XCTAssertLessThan(pair.fraction,0.5)
        XCTAssertFalse(pair.sampled)
        let exported = dir.appendingPathComponent("result.png")
        try LibraryExport.write(pair.difference,to:exported)
        XCTAssertEqual(try LibraryWindow.readImport(exported).height,680)
    }
    func testSearchFavoritePersistenceAndRevisionIsolation() throws {
        let domain = "test.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let index = LibraryIndex(defaults: defaults)
        let a = URL(fileURLWithPath:"/a"), b = URL(fileURLWithPath:"/b")
        let entry = HistoryEntry(id:"1",fileExtension:"png",timestamp:Date(),pixelWidth:1400,pixelHeight:880)
        index.sync(urls:[a],requested:[])
        index.index("Timetable • Madrid 09:35",at:a)
        index.rename("1","  Café  ")
        index.toggle(["1"])
        XCTAssertTrue(index.matches(entry,url:a,query:"cafe Madrid 1400x880"))
        XCTAssertFalse(index.matches(entry,url:a,query:"Berlin"))
        XCTAssertFalse(index.includes(entry,filter:.edited))
        let reloaded = LibraryIndex(defaults:defaults)
        XCTAssertEqual(reloaded.title(entry),"Café")
        XCTAssertTrue(reloaded.includes(entry,filter:.favorites))
        XCTAssertNil(reloaded.text(a))
        index.sync(urls:[b],requested:[])
        index.index("obsolete",at:a)
        XCTAssertNil(index.text(a))
        XCTAssertFalse(index.matches(entry,url:b,query:"Madrid"))
        index.prune([])
        XCTAssertFalse(index.isFavorite("1"))
    }
    func testBatchOutputsAndNoOverwrite() throws {
        let dir = try folder(), a = dir.appendingPathComponent("first.png"), b = dir.appendingPathComponent("second.png")
        try sample(true,at:a)
        try sample(false,at:b)
        for format in [LibraryOutput.png,.jpeg,.pdf] {
            let output = dir.appendingPathComponent(format == .pdf ? "output.pdf" : String(format.rawValue))
            try LibraryExport.run([a,b],format:format,destination:output,cancellation:MediaExportCancellation(),progress:{ _ in })
            if format == .pdf {
                let doc = try XCTUnwrap(CGPDFDocument(output as CFURL))
                XCTAssertEqual(doc.numberOfPages,2)
                XCTAssertEqual(doc.page(at:1)?.getBoxRect(.mediaBox).width,1200)
            } else {
                let files = try FileManager.default.contentsOfDirectory(at:output,includingPropertiesForKeys:nil).sorted { $0.path < $1.path }
                XCTAssertEqual(files.count,2)
                XCTAssertEqual(try LibraryWindow.readImport(files[0]).height,680)
                if format == .png { XCTAssertEqual(try Data(contentsOf:a),try Data(contentsOf:files[0])) }
                XCTAssertThrowsError(try LibraryExport.run([b],format:format,destination:output,cancellation:MediaExportCancellation(),progress:{ _ in }))
                XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath:output.path).count,2)
            }
        }
    }
    func testExportFailureLeavesNoPartialFiles() throws {
        let dir = try folder(), a = dir.appendingPathComponent("a.png"), missing = dir.appendingPathComponent("missing.png")
        try sample(true,at:a)
        let output = dir.appendingPathComponent("output")
        XCTAssertThrowsError(try LibraryExport.run([a,missing],format:.png,destination:output,cancellation:MediaExportCancellation(),progress:{ _ in }))
        let cancel = MediaExportCancellation()
        cancel.cancel()
        XCTAssertThrowsError(try LibraryExport.run([a],format:.jpeg,destination:output,cancellation:cancel,progress:{ _ in }))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath:dir.path),["a.png"])
    }

    func testLibraryWindowAndSelection() async throws {
        _ = NSApplication.shared
        let dir = try folder()
        let history = ScreenshotHistory(directory:dir)
        let domain = "test.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let index = LibraryIndex(defaults:defaults)
        let window = LibraryWindow(history:history,index:index)
        let panel = try XCTUnwrap(Mirror(reflecting:window).children.first { $0.label == "panel" }?.value as? NSWindow)
        let content = try XCTUnwrap(panel.contentView)
        func snap(_ name: String) throws {
            content.layoutSubtreeIfNeeded()
            guard let root = ProcessInfo.processInfo.environment["FRAMEWELL_TEST_DIR"] else { return }
            let path = URL(fileURLWithPath:root).appendingPathComponent(name+".png")
            let image = FrameArt.render(width:Int(content.bounds.width),height:Int(content.bounds.height)) {
                content.displayIgnoringOpacity(content.bounds,in:NSGraphicsContext.current!)
            }
            try LibraryExport.write(image,to:path)
        }
        try snap("Library")
        for alternate in [false,true] {
            let id = try XCTUnwrap(history.add(image:NSImage(cgImage:FrameArt.landscape(alternate:alternate),size:.zero)))
            index.rename(id,alternate ? "Sail on the lake" : "Morning light")
            await history.waitUntilIdle()
        }
        try await Task.sleep(nanoseconds:150_000_000)
        let scroll = try XCTUnwrap(content.subviews.compactMap { $0 as? NSScrollView }.first)
        let grid = try XCTUnwrap(scroll.documentView as? NSCollectionView)
        XCTAssertEqual(grid.numberOfItems(inSection:0),2)
        let select = try XCTUnwrap(content.subviews.compactMap { $0 as? ShelfButton }.first { $0.title == "Select all" })
        select.invoke?()
        XCTAssertEqual(grid.selectionIndexPaths.count,2)
        let compare = try XCTUnwrap(content.subviews.compactMap { $0 as? ShelfButton }.first { $0.title == "Compare" })
        XCTAssertTrue(compare.isEnabled)
        XCTAssertFalse(compare.isHidden)
        try snap("Selected")
        let favorite = try XCTUnwrap(content.subviews.compactMap { $0 as? ShelfButton }.first { $0.title == "Favorite" })
        favorite.invoke?()
        XCTAssertTrue(history.entries.allSatisfy { index.isFavorite($0.id) })
        let favorites = try XCTUnwrap(content.subviews.compactMap { $0 as? ShelfButton }.first { $0.title == "Favorites" })
        favorites.invoke?()
        XCTAssertEqual(grid.numberOfItems(inSection:0),2)
        panel.close()
    }

    func testSampleWindowAndModeSwitch() async throws {
        _ = NSApplication.shared
        let view = ComparisonWindow()
        let panel = try XCTUnwrap(Mirror(reflecting:view).children.first { $0.label == "panel" }?.value as? NSWindow)
        view.show(files:nil,names:("Morning light","Sail on the lake"))
        defer { panel.close() }
        let content = try XCTUnwrap(panel.contentView)
        let canvas = try XCTUnwrap(content.subviews.compactMap { $0 as? ComparisonCanvas }.first)
        for _ in 0..<100 where canvas.comparison == nil {
            try await Task.sleep(nanoseconds:50_000_000)
        }
        XCTAssertNotNil(canvas.comparison)
        let mode = try XCTUnwrap(content.subviews.compactMap { $0 as? NSSegmentedControl }.first)
        for i in [0,1] {
            mode.selectedSegment = i
            mode.sendAction(mode.action,to:mode.target)
            XCTAssertEqual(canvas.isDifference,i==1)
            if let root = ProcessInfo.processInfo.environment["FRAMEWELL_TEST_DIR"] {
                let path = URL(fileURLWithPath:root).appendingPathComponent(i==1 ? "Diff.png" : "Wipe.png")
                let image = FrameArt.render(width:Int(content.bounds.width),height:Int(content.bounds.height)) {
                    panel.backgroundColor.setFill()
                    content.bounds.fill()
                    content.displayIgnoringOpacity(content.bounds,in:NSGraphicsContext.current!)
                }
                try LibraryExport.write(image,to:path)
            }
        }
    }

    func testOversizeComparisonUsesCommonScale() throws {
        let dir = try folder()
        let a = dir.appendingPathComponent("a.png"), b = dir.appendingPathComponent("b.png")
        for (url,w) in [(a,5120),(b,2560)] {
            let pixels = FrameArt.render(width:w,height:200) {
                NSColor.white.setFill()
                NSRect(x:0,y:0,width:w,height:200).fill()
            }
            try LibraryExport.write(pixels,to:url)
        }
        let result = try FrameComparison.load(a,b)
        XCTAssertTrue(result.sampled)
        XCTAssertEqual(result.left.width,2560)
        XCTAssertEqual(result.left.height,100)
        XCTAssertEqual(result.fraction,0.5,accuracy:0.0001)
    }
    func testBatchExportUsesFlattenedRevision() async throws {
        let dir = try folder()
        let history = ScreenshotHistory(directory:dir.appendingPathComponent("history"))
        let image = NSImage(cgImage:FrameArt.landscape(alternate:false),size:.zero)
        let raw = NSImage(cgImage:FrameArt.landscape(alternate:true),size:.zero)
        let annotation = Annotation(tool:.filledRectangle,startPoint:.zero,endPoint:CGPoint(x:500,y:500),color:.black,strokeWidth:1)
        history.add(image:image,rawImage:raw,annotations:[annotation])
        await history.waitUntilIdle()
        let entry = try XCTUnwrap(history.entries.first)
        let output = dir.appendingPathComponent("batch")
        try LibraryExport.run([history.fileURL(for:entry)],format:.png,destination:output,
                              cancellation:MediaExportCancellation(),progress:{ _ in })
        let file = output.appendingPathComponent("Framewell-001.png")
        XCTAssertEqual(try FrameComparison.load(history.fileURL(for:entry),file).changed,0)
        XCTAssertGreaterThan(try FrameComparison.load(history.sidecarURL(for:entry,suffix:"_raw.png"),file).changed,0)
    }
}


// Framewell additions, 2026-12-15. GPL-3.0.
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Darwin

/// Comparisons are registered to the top left. Both sides use the same pixel
/// scale. Transparent padding is part of the comparison, never scaled to fit.
nonisolated struct FrameComparison: Sendable {
    let left: CGImage
    let right: CGImage
    let difference: CGImage
    let changed: Int
    let sampled: Bool
    var fraction: Double { Double(changed) / Double(left.width * left.height) }
    static let limit = 2560

    private static func buffer(_ w: Int, _ h: Int) throws -> CGContext {
        guard w > 0, h > 0, w <= limit, h <= limit,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: space, bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw CocoaError(.fileReadCorruptFile) }
        return context
    }

    static func load(_ a: URL, _ b: URL) throws -> FrameComparison {
        func size(_ url: URL) throws -> CGSize {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let info = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
                  let w = info[kCGImagePropertyPixelWidth] as? Int, let h = info[kCGImagePropertyPixelHeight] as? Int,
                  w > 0, h > 0 else { throw CocoaError(.fileReadCorruptFile) }
            return CGSize(width: w, height: h)
        }
        let sa = try size(a), sb = try size(b)
        let scale = min(1, CGFloat(limit) / max(sa.width, sa.height, sb.width, sb.height))
        func decode(_ url: URL, _ size: CGSize) throws -> CGImage {
            let resolution = max(1, Int((max(size.width, size.height) * scale).rounded()))
            guard let image = HistoryImageSnapshot.preview(at: [url], maximumPixels: resolution) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return image
        }
        return try FrameComparison(decode(a, sa), decode(b, sb), sampled: scale < 1)
    }

    init(_ a: CGImage, _ b: CGImage, sampled: Bool = false) throws {
        let w = max(a.width, b.width), h = max(a.height, b.height)
        let l = try Self.buffer(w, h), r = try Self.buffer(w, h), d = try Self.buffer(w, h)
        l.draw(a, in: CGRect(x: 0, y: h - a.height, width: a.width, height: a.height))
        r.draw(b, in: CGRect(x: 0, y: h - b.height, width: b.width, height: b.height))
        guard let p = l.data?.assumingMemoryBound(to: UInt8.self),
              let q = r.data?.assumingMemoryBound(to: UInt8.self),
              let z = d.data?.assumingMemoryBound(to: UInt8.self) else { throw CocoaError(.fileReadUnknown) }
        var count = 0
        for i in stride(from: 0, to: w * h * 4, by: 4) {
            if p[i] != q[i] || p[i+1] != q[i+1] || p[i+2] != q[i+2] || p[i+3] != q[i+3] {
                z[i] = 255
                z[i+1] = 80
                z[i+2] = 74
                count += 1
            } else {
                let tone = UInt8((Int(p[i]) + 2 * Int(p[i+1]) + Int(p[i+2])) / 15)
                z[i] = 17 + tone
                z[i+1] = 29 + tone
                z[i+2] = 40 + tone
            }
            z[i+3] = 255
        }
        guard let left = l.makeImage(), let right = r.makeImage(), let diff = d.makeImage()
        else { throw CocoaError(.fileReadUnknown) }
        self.left = left
        self.right = right
        self.difference = diff
        self.changed = count
        self.sampled = sampled
    }

    func split(at position: Double, reversed: Bool) throws -> CGImage {
        let w = left.width, h = left.height
        let context = try Self.buffer(w, h)
        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        context.setBlendMode(.copy)
        context.draw(reversed ? left : right, in: rect)
        let x = Int((Double(w) * max(0, min(1, position))).rounded())
        context.clip(to: CGRect(x: 0, y: 0, width: x, height: h))
        context.draw(reversed ? right : left, in: rect)
        guard let result = context.makeImage() else { throw CocoaError(.fileWriteUnknown) }
        return result
    }
}

nonisolated enum LibraryOutput: Int, Sendable {
    case png, jpeg, pdf
}

/// Use only the saved, composited image. A missing revision fails the complete
/// job rather than exporting unredacted originals or a partial collection.
nonisolated enum LibraryExport {
    static func run(_ files: [URL], format: LibraryOutput, destination: URL,
                    cancellation: MediaExportCancellation, progress: @Sendable (Double) -> Void) throws {
        guard !files.isEmpty else { throw CocoaError(.fileReadNoSuchFile) }
        try cancellation.check()
        if format == .pdf {
            let save = try AtomicMediaSave(destinationURL: destination)
            guard let ctx = CGContext(save.stagingURL as CFURL, mediaBox: nil, nil)
            else { throw CocoaError(.fileWriteUnknown) }
            for (index, file) in files.enumerated() {
                try cancellation.check()
                try autoreleasepool {
                    let image = try read(file)
                    let scale = min(1, 12000 / CGFloat(max(image.width, image.height)))
                    var box = CGRect(x: 0, y: 0, width: CGFloat(image.width)*scale, height: CGFloat(image.height)*scale)
                    let data = Data(bytes: &box, count: MemoryLayout<CGRect>.size)
                    ctx.beginPDFPage([kCGPDFContextMediaBox: data] as CFDictionary)
                    ctx.draw(image, in: box)
                    ctx.endPDFPage()
                }
                progress(Double(index+1) / Double(files.count))
            }
            ctx.closePDF()
            guard let pdf = CGPDFDocument(save.stagingURL as CFURL), pdf.numberOfPages == files.count
            else { throw CocoaError(.fileWriteUnknown) }
            try save.commit { try cancellation.beginPublication() }
            return
        }
        let fm = FileManager.default
        let staging = destination.deletingLastPathComponent().appendingPathComponent(".framewell-\(UUID())")
        try fm.createDirectory(at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: staging) }
        for (index, file) in files.enumerated() {
            try cancellation.check()
            try autoreleasepool {
                let filename = String(format: "Framewell-%03d", index + 1)
                if format == .png && file.pathExtension.lowercased() == "png" {
                    try fm.copyItem(at: file, to: staging.appendingPathComponent(filename + ".png"))
                } else {
                    let ext = format == .png ? "png" : "jpg"
                    try write(read(file), to: staging.appendingPathComponent(filename + "." + ext), jpeg: format == .jpeg)
                }
            }
            progress(Double(index+1) / Double(files.count))
        }
        try cancellation.beginPublication()
        guard renamex_np(staging.path, destination.path, UInt32(RENAME_EXCL)) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    private static func read(_ url: URL) throws -> CGImage {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(src, 0, nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        return image
    }

    static func write(_ image: CGImage, to url: URL, jpeg: Bool = false) throws {
        let type = jpeg ? UTType.jpeg : .png
        guard let dst = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileWriteUnknown) }
        let options: [CFString: Any] = jpeg ? [kCGImageDestinationLossyCompressionQuality: 0.92,
                                              kCGImageDestinationBackgroundColor: CGColor(gray: 1, alpha: 1)] : [:]
        CGImageDestinationAddImage(dst, image, options as CFDictionary)
        guard CGImageDestinationFinalize(dst) else { throw CocoaError(.fileWriteUnknown) }
    }
}


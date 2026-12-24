//
//  ReaderPage.swift
//  PDFViewer
//
//  Draws pages in the chosen page color. Night pages are really dark: white paper turns
//  dark and black text turns light, colors keep their hue, and photos are left alone.
//

import os
import PDFKit

/// The document as shown in the reader. Exporting and thumbnails use a plain `PDFDocument`,
/// so page colors never end up in a file.
final class ReaderDocument: PDFDocument, PDFDocumentDelegate {
    private let mode = OSAllocatedUnfairLock(initialState: ReadingMode.normal)

    /// Read from PDFKit's drawing threads.
    var readingMode: ReadingMode {
        get { mode.withLock { $0 } }
        set { mode.withLock { $0 = newValue } }
    }

    private let photos = OSAllocatedUnfairLock(initialState: [Int: [CGRect]]())

    /// Where the photos on a page are. Looked up once per page.
    fileprivate func photoFrames(on page: CGPDFPage) -> [CGRect] {
        if let known = photos.withLock({ $0[page.pageNumber] }) { return known }
        let found = PhotoFinder.photos(on: page)
        photos.withLock { $0[page.pageNumber] = found }
        return found
    }

    override init?(url: URL) {
        super.init(url: url)
        delegate = self
    }

    func classForPage() -> AnyClass { ReaderPage.self }
}

/// PDFKit creates these without running Swift initializers, so a page must not have stored properties.
final class ReaderPage: PDFPage {
    override func draw(with box: PDFDisplayBox, to context: CGContext) {
        guard let document = document as? ReaderDocument, case let mode = document.readingMode, mode != .normal else {
            return super.draw(with: box, to: context)
        }

        let size = bounds(for: box).size
        let isTurned = rotation % 180 != 0
        let page = CGRect(x: 0, y: 0, width: isTurned ? size.height : size.width, height: isTurned ? size.width : size.height)

        context.saveGState()
        defer { context.restoreGState() }

        guard mode == .night else {
            super.draw(with: box, to: context)
            context.setBlendMode(.multiply)
            context.setFillColor(mode.paper.cgColor)
            context.fill(page)
            return
        }

        context.beginTransparencyLayer(in: page, auxiliaryInfo: nil)
        defer { context.endTransparencyLayer() }
        drawOnWhite(box, page, in: context)

        // Everything except photos.
        let toPage = transform(for: box)
        let keep = (pageRef.map(document.photoFrames) ?? []).map { $0.applying(toPage).intersection(page) }.filter { !$0.isEmpty }
        if !keep.isEmpty {
            context.setFillColor(UIColor.black.withAlphaComponent(0.18).cgColor)
            keep.forEach { context.fill($0) }
            // Clip once per photo: with a single even-odd path, overlapping photos would cancel out.
            for photo in keep {
                let outside = CGMutablePath()
                outside.addRect(page)
                outside.addRect(photo)
                context.addPath(outside)
                context.clip(using: .evenOdd)
            }
        }

        // Light becomes dark...
        context.setBlendMode(.difference)
        context.setFillColor(UIColor.white.cgColor)
        context.fill(page)

        // ...then colors get their own hue back.
        context.setBlendMode(.color)
        context.beginTransparencyLayer(in: page, auxiliaryInfo: nil)
        context.setBlendMode(.normal)
        drawOnWhite(box, page, in: context)
        context.endTransparencyLayer()

        // Soften pure black and white to the night paper and ink.
        let (paper, ink) = (mode.paper.components, mode.ink.components)
        context.setBlendMode(.multiply)
        context.setFillColor(red: ink.red - paper.red, green: ink.green - paper.green, blue: ink.blue - paper.blue, alpha: 1)
        context.fill(page)
        context.setBlendMode(.plusLighter)
        context.setFillColor(mode.paper.cgColor)
        context.fill(page)
    }

    private func drawOnWhite(_ box: PDFDisplayBox, _ page: CGRect, in context: CGContext) {
        context.setFillColor(UIColor.white.cgColor)
        context.fill(page)
        super.draw(with: box, to: context)
    }
}

private extension UIColor {
    var components: (red: CGFloat, green: CGFloat, blue: CGFloat) {
        var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (red, green, blue)
    }
}

/// Finds where a page places its photos, by reading its drawing instructions.
enum PhotoFinder {
    /// A page that is mostly picture is a scan. It has to turn dark like any other page.
    private static let scanCoverage: CGFloat = 0.6

    /// Frames in page space. Empty for scanned pages.
    static func photos(on page: CGPDFPage) -> [CGRect] {
        let state = State()
        scan(CGPDFContentStreamCreateWithPage(page), state)
        let box = page.getBoxRect(.cropBox)
        let covered = state.images.reduce(0) { $0 + $1.intersection(box).area }
        return covered > box.area * scanCoverage ? [] : state.images
    }

    fileprivate final class State {
        var transform = CGAffineTransform.identity
        var saved: [CGAffineTransform] = []
        var images: [CGRect] = []
        var depth = 0
    }

    fileprivate static func scan(_ stream: CGPDFContentStreamRef, _ state: State) {
        defer { CGPDFContentStreamRelease(stream) }
        guard let table = CGPDFOperatorTableCreate() else { return }
        defer { CGPDFOperatorTableRelease(table) }

        CGPDFOperatorTableSetCallback(table, "q") { _, info in
            let state = State.from(info)
            state.saved.append(state.transform)
        }
        CGPDFOperatorTableSetCallback(table, "Q") { _, info in
            let state = State.from(info)
            if let last = state.saved.popLast() { state.transform = last }
        }
        CGPDFOperatorTableSetCallback(table, "cm") { scanner, info in
            var values = [CGPDFReal](repeating: 0, count: 6)
            for index in (0 ..< 6).reversed() {
                guard CGPDFScannerPopNumber(scanner, &values[index]) else { return }
            }
            let state = State.from(info)
            state.transform = CGAffineTransform(a: values[0], b: values[1], c: values[2], d: values[3],
                                                tx: values[4], ty: values[5]).concatenating(state.transform)
        }
        CGPDFOperatorTableSetCallback(table, "Do") { scanner, info in
            PhotoFinder.drawObject(scanner, State.from(info))
        }

        let scanner = CGPDFScannerCreate(stream, table, Unmanaged.passUnretained(state).toOpaque())
        CGPDFScannerScan(scanner)
        CGPDFScannerRelease(scanner)
    }

    private static func drawObject(_ scanner: CGPDFScannerRef, _ state: State) {
        var name: UnsafePointer<CChar>?
        guard CGPDFScannerPopName(scanner, &name), let name else { return }
        let content = CGPDFScannerGetContentStream(scanner)
        var stream: CGPDFStreamRef?
        guard let object = CGPDFContentStreamGetResource(content, "XObject", name),
              CGPDFObjectGetValue(object, .stream, &stream), let stream,
              let dictionary = CGPDFStreamGetDictionary(stream) else { return }

        var subtype: UnsafePointer<CChar>?
        guard CGPDFDictionaryGetName(dictionary, "Subtype", &subtype), let subtype else { return }
        switch String(cString: subtype) {
        case "Image":
            // Stencils and one-bit images are drawings or scanned text, not photos.
            var isMask: CGPDFBoolean = 0
            CGPDFDictionaryGetBoolean(dictionary, "ImageMask", &isMask)
            var bits: CGPDFInteger = 8
            CGPDFDictionaryGetInteger(dictionary, "BitsPerComponent", &bits)
            guard isMask == 0, bits > 1 else { return }
            // Images fill the unit square of the current transform.
            state.images.append(CGRect(x: 0, y: 0, width: 1, height: 1).applying(state.transform))
        case "Form":
            guard state.depth < 8 else { return }
            let (transform, saved) = (state.transform, state.saved)
            state.transform = matrix(of: dictionary).concatenating(transform)
            state.saved = []
            state.depth += 1
            var resources: CGPDFDictionaryRef?
            CGPDFDictionaryGetDictionary(dictionary, "Resources", &resources)
            scan(CGPDFContentStreamCreateWithStream(stream, resources ?? dictionary, content), state)
            state.depth -= 1
            (state.transform, state.saved) = (transform, saved)
        default:
            return
        }
    }

    private static func matrix(of dictionary: CGPDFDictionaryRef) -> CGAffineTransform {
        var array: CGPDFArrayRef?
        guard CGPDFDictionaryGetArray(dictionary, "Matrix", &array), let array, CGPDFArrayGetCount(array) == 6 else {
            return .identity
        }
        var values = [CGPDFReal](repeating: 0, count: 6)
        for index in 0 ..< 6 { CGPDFArrayGetNumber(array, index, &values[index]) }
        return CGAffineTransform(a: values[0], b: values[1], c: values[2], d: values[3], tx: values[4], ty: values[5])
    }
}

private extension PhotoFinder.State {
    static func from(_ info: UnsafeMutableRawPointer?) -> PhotoFinder.State {
        Unmanaged<PhotoFinder.State>.fromOpaque(info!).takeUnretainedValue()
    }
}

private extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }
}

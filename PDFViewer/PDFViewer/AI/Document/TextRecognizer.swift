//
//  TextRecognizer.swift
//  PDFViewer
//

import CoreGraphics
import Foundation
import PDFKit
import Vision

protocol TextRecognizing: Sendable {
    /// Empty when there is nothing readable in the picture.
    func text(in image: CGImage) async throws -> String
}

/// Reads scanned pages on the device.
struct VisionTextRecognizer: TextRecognizing {
    func text(in image: CGImage) async throws -> String {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.automaticallyDetectsLanguage = true
        request.usesLanguageCorrection = true
        let text = try await request.perform(on: image).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        return Self.isMisread(text) ? "" : text
    }

    /// It can't read Bangla, but doesn't say so: it gives nonsense in the letters of Hindi, and is sure of it.
    /// Real Hindi and Marathi are full of these small words, about one in five to ten. The nonsense has almost none.
    static func isMisread(_ text: String) -> Bool {
        let words = text.split { $0.isWhitespace || $0.isPunctuation }
        let devanagari = words.filter { $0.unicodeScalars.contains { (0x0900 ... 0x097F).contains($0.value) } }
        guard devanagari.count >= 4, devanagari.count * 2 > words.count else { return false }
        return devanagari.count { smallWords.contains(String($0)) } * 20 < devanagari.count
    }

    private static let smallWords = Set("""
    के है में की का और से को पर यह नहीं हैं एक ने था थी थे कि भी तो ही वह इस उस हो कर या जो अपने लिए साथ जब तक कुछ गया मैं हम आप \
    आहे आणि हे हा ही तो ती ते व या त्या तर मी होते होता होती नाही असे असतो एका त्याच्या साठी काही म्हणून पण जात आहेत केले केला
    """.split(whereSeparator: \.isWhitespace).map(String.init))
}

extension PDFPage {
    /// The page as a picture, large enough to read small print.
    func imageForReading(longestSide: CGFloat = 2200) -> CGImage? {
        var size = bounds(for: .cropBox).size
        if rotation % 180 != 0 { size = CGSize(width: size.height, height: size.width) }
        guard size.width > 0, size.height > 0 else { return nil }
        let scale = min(longestSide / max(size.width, size.height), 4)
        guard let context = CGContext(data: nil, width: max(1, Int(size.width * scale)), height: max(1, Int(size.height * scale)),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: context.width, height: context.height))
        context.scaleBy(x: scale, y: scale)
        draw(with: .cropBox, to: context)
        return context.makeImage()
    }

    /// Whether a picture is part of the page. A scan is one picture per page.
    var hasPicture: Bool {
        var node = pageRef?.dictionary
        // A page may leave its resources to a parent.
        for _ in 0 ..< 8 {
            guard let current = node else { return false }
            var resources: CGPDFDictionaryRef?
            if CGPDFDictionaryGetDictionary(current, "Resources", &resources), let resources {
                return Self.hasPicture(in: resources, depth: 0)
            }
            var parent: CGPDFDictionaryRef?
            node = CGPDFDictionaryGetDictionary(current, "Parent", &parent) ? parent : nil
        }
        return false
    }

    private static func hasPicture(in resources: CGPDFDictionaryRef, depth: Int) -> Bool {
        var objects: CGPDFDictionaryRef?
        guard depth < 3, CGPDFDictionaryGetDictionary(resources, "XObject", &objects), let objects else { return false }
        var isFound = false
        CGPDFDictionaryApplyBlock(objects, { _, object, _ in
            var stream: CGPDFStreamRef?
            guard CGPDFObjectGetValue(object, .stream, &stream), let stream, let info = CGPDFStreamGetDictionary(stream) else { return true }
            var kind: UnsafePointer<CChar>?
            guard CGPDFDictionaryGetName(info, "Subtype", &kind), let kind else { return true }
            if strcmp(kind, "Image") == 0 {
                var width: CGPDFInteger = 0
                isFound = CGPDFDictionaryGetInteger(info, "Width", &width) && width >= 400
            } else {
                var inner: CGPDFDictionaryRef?
                if CGPDFDictionaryGetDictionary(info, "Resources", &inner), let inner { isFound = hasPicture(in: inner, depth: depth + 1) }
            }
            return !isFound
        }, nil)
        return isFound
    }
}

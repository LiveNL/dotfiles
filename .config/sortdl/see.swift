// Read files with macOS's own models: the text in images (OCR), what an image
// shows, which camera made it (empty for screenshots and mockups), and two fingerprints sortdl compares with files already sorted: one of
// the image (Vision feature print) and one of the text (NaturalLanguage
// embedding). Runs on the Neural Engine, no download, nothing leaves the Mac.
//
// sortdl compiles this once into ~/.cache/sortdl/see and writes one JSON line
// per file to its stdin: {"path": ..., "image": true|false, "text": ...}
// ("text" only for non-images: sortdl reads PDFs and Word files itself).
// It prints one JSON line per file:
// {"path": ..., "text": ..., "labels": [...], "camera": "Apple" or "", "img": [floats], "txt": [floats]}.

import Foundation
import ImageIO
import NaturalLanguage
import Vision

let embedding = NLContextualEmbedding(script: .latin)

func loadEmbedding() -> Bool {
    guard let e = embedding else { return false }

    if !e.hasAvailableAssets {
        let done = DispatchSemaphore(value: 0)
        e.requestAssets { _, _ in done.signal() }
        done.wait()
    }

    return (try? e.load()) != nil
}

let canEmbed = loadEmbedding()

func recognize(_ handler: VNImageRequestHandler, _ level: VNRequestTextRecognitionLevel) -> String {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = level
    request.recognitionLanguages = ["nl-NL", "en-US"]
    request.usesLanguageCorrection = level == .accurate
    try? handler.perform([request])
    return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
}

// The camera maker from the image's own data: phone and camera photos carry
// one, screenshots, mockups and exported graphics do not.
func cameraMaker(_ path: String) -> String {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] else { return "" }

    return (tiff[kCGImagePropertyTIFFMake] as? String ?? "").trimmingCharacters(in: .whitespaces)
}

func readImage(_ path: String) -> (String, [String], [Float]) {
    let handler = VNImageRequestHandler(url: URL(fileURLWithPath: path))
    let classify = VNClassifyImageRequest()
    let featurePrint = VNGenerateImageFeaturePrintRequest()
    try? handler.perform([classify, featurePrint])

    // Accurate recognition finds nothing on some low-contrast dark screens
    // (grey text on dark grey) where the fast one reads them fine.
    var text = recognize(handler, .accurate)

    if text.isEmpty {
        text = recognize(handler, .fast)
    }

    let labels = (classify.results ?? [])
        .filter { $0.confidence > 0.3 }
        .prefix(6)
        .map { $0.identifier.replacingOccurrences(of: "_", with: " ") }

    var vector: [Float] = []

    if let o = featurePrint.results?.first, o.elementType == .float {
        vector = o.data.withUnsafeBytes { Array($0.bindMemory(to: Float.self).prefix(o.elementCount)) }
    }

    return (text, Array(labels), vector)
}

func embed(_ text: String) -> [Float] {
    guard canEmbed, let e = embedding, !text.isEmpty,
          let result = try? e.embeddingResult(for: String(text.prefix(2000)), language: nil) else { return [] }

    var sum = [Double](repeating: 0, count: e.dimension)
    var count = 0

    result.enumerateTokenVectors(in: result.string.startIndex..<result.string.endIndex) { vector, _ in
        for i in 0..<vector.count { sum[i] += vector[i] }
        count += 1
        return true
    }

    return count == 0 ? [] : sum.map { Float($0 / Double(count)) }
}

while let line = readLine() {
    guard let input = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
          let path = input["path"] as? String else { continue }

    let name = URL(fileURLWithPath: path).lastPathComponent
    var text = input["text"] as? String ?? ""
    var labels: [String] = []
    var img: [Float] = []
    var camera = ""

    if input["image"] as? Bool == true {
        (text, labels, img) = readImage(path)
        camera = cameraMaker(path)
    }

    let out: [String: Any] = ["path": path, "text": text, "labels": labels, "camera": camera, "img": img, "txt": embed("\(name). \(text)")]
    let data = try JSONSerialization.data(withJSONObject: out)
    print(String(decoding: data, as: UTF8.self))
}

import Foundation
import VLCKit

@MainActor final class VLCProbe {
    private let parser = VLCMediaParser(library: VLCLibrary.shared(), timeout: 10_000)

    func duration(url: URL) async -> Double? {
        guard let media = VLCMedia(url: url),
              parser.queue(media, options: VLCMediaParsingOptions(rawValue: 1)) == 0 else { return nil }
        for _ in 0..<105 {
            if let value = media.length.value?.int64Value, value > 0 { return Double(value) / 1000 }
            do { try await Task.sleep(for: .milliseconds(100)) } catch { break }
        }
        parser.cancelAllParsing()
        return nil
    }
}

import Foundation

/// A text cue already in progress when the demuxer seeks to a later keyframe.
/// Read only indexed metadata and the one referenced block. Leave unindexed,
/// styled, compressed and bitmap tracks to the playback engine.
public struct MatroskaCue: Equatable, Sendable {
    public let text: String
    public let end: Double

    public static func skipped(in url: URL, subtitle: Int, at position: Double) throws -> Self? {
        guard url.pathExtension.lowercased() == "mkv", position > 0, subtitle >= 0 else { return nil }
        let file = try FileHandle(forReadingFrom: url)
        do {
            let cue = try readCue(file, subtitle: subtitle, position: position)
            try file.close()
            return cue
        } catch {
            try file.close()
            throw error
        }
    }

    private static func readCue(_ file: FileHandle, subtitle: Int, position: Double) throws -> Self? {
        let fileSize = try file.seekToEnd()
        func read(_ offset: UInt64, _ count: Int) throws -> Data {
            guard offset < fileSize else { return Data() }
            try file.seek(toOffset: offset)
            return try file.read(upToCount: count) ?? Data()
        }
        let header = try read(0, 65_536)
        guard let ebml = EBMLElement.header(header), ebml.id == 0x1A45DFA3,
              ebml.end < header.count,
              let segment = EBMLElement.header(header[ebml.end...]), segment.id == 0x18538067 else { return nil }
        let base = UInt64(segment.offset)
        let entries = EBMLElement.children(header[segment.offset...])
        guard let index = entries.first(where: { $0.id == 0x114D9B74 })?.data else { return nil }
        func section(_ id: UInt64) throws -> Data? {
            for entry in EBMLElement.children(index) where entry.id == 0x4DBB {
                let fields = EBMLElement.children(entry.data)
                guard fields.number(0x53AB) == id, let offset = fields.number(0x53AC) else { continue }
                let start = base + offset
                guard let element = try EBMLElement.header(read(start, 12)), element.id == id,
                      element.length <= 8_000_000 else { return nil }
                return try read(start + UInt64(element.offset), element.length)
            }
            return nil
        }
        guard let tracks = try section(0x1654AE6B), let cues = try section(0x1C53BB6B) else { return nil }
        let streams = EBMLElement.children(tracks).filter { $0.id == 0xAE }.map { EBMLElement.children($0.data) }
        let captions = streams.filter { $0.number(0x83) == 17 }
        guard captions.indices.contains(subtitle),
              captions[subtitle].first(where: { $0.id == 0x86 })?.data == Data("S_TEXT/UTF8".utf8),
              !captions[subtitle].contains(where: { $0.id == 0x6D80 }),
              let track = captions[subtitle].number(0xD7),
              let video = streams.first(where: { $0.number(0x83) == 1 })?.number(0xD7) else { return nil }
        let info = try section(0x1549A966) ?? Data()
        let unit = Double(EBMLElement.children(info).number(0x2AD7B1) ?? 1_000_000) / 1e9
        var keyframe = 0.0
        var candidate: (start: Double, end: Double, cluster: UInt64, relative: UInt64)?
        for point in EBMLElement.children(cues) where point.id == 0xBB {
            try Task.checkCancellation()
            let fields = EBMLElement.children(point.data)
            guard let ticks = fields.number(0xB3) else { continue }
            let time = Double(ticks) * unit
            if time > position { break }
            for item in fields where item.id == 0xB7 {
                let index = EBMLElement.children(item.data)
                if index.number(0xF7) == video { keyframe = time }
                if index.number(0xF7) == track, let length = index.number(0xB2),
                   let cluster = index.number(0xF1), let relative = index.number(0xF0) {
                    candidate = (time, time + Double(length) * unit, base + cluster, relative)
                }
            }
        }
        guard let cue = candidate, cue.start < keyframe, position < cue.end,
              let cluster = try EBMLElement.header(read(cue.cluster, 12)), cluster.id == 0x1F43B675,
              cue.relative < cluster.length else { return nil }
        let block = try read(cue.cluster + UInt64(cluster.offset) + cue.relative, 65_536)
        guard let group = EBMLElement.children(block).first, group.id == 0xA0,
              let payload = EBMLElement.children(group.data).first(where: { $0.id == 0xA1 })?.data,
              let number = EBMLElement.integer(payload, stripMarker: true), number.value == track,
              payload.count > number.count + 3,
              let text = String(data: payload.dropFirst(number.count + 3), encoding: .utf8) else { return nil }
        return MatroskaCue(text: text.replacing(#/<[^>]*>/#, with: ""), end: cue.end)
    }
}

private struct EBMLElement {
    let id: UInt64
    let data: Data

    // EBML variable length integers have one to eight bytes. The leading
    // marker is part of an ID but excluded from lengths and track numbers.
    static func integer(_ data: Data, stripMarker: Bool) -> (value: UInt64, count: Int)? {
        guard let first = data.first, first != 0 else { return nil }
        let count = first.leadingZeroBitCount + 1
        guard count <= data.count else { return nil }
        let value = data.prefix(count).reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        return (stripMarker ? value & ((1 << (count * 7)) - 1) : value, count)
    }

    static func header(_ data: Data) -> (id: UInt64, offset: Int, length: Int, end: Int)? {
        guard let id = integer(data, stripMarker: false), id.count <= 4,
              let size = integer(data.dropFirst(id.count), stripMarker: true) else { return nil }
        let offset = data.startIndex + id.count + size.count
        return (id.value, offset, Int(size.value), offset + Int(size.value))
    }

    static func children(_ data: Data) -> [EBMLElement] {
        var result: [EBMLElement] = []
        var remaining = data
        while let child = header(remaining), child.end <= data.endIndex, result.count < 100_000 {
            result.append(EBMLElement(id: child.id, data: data[child.offset..<child.end]))
            remaining = data[child.end...]
        }
        return result
    }
}

private extension Array where Element == EBMLElement {
    func number(_ id: UInt64) -> UInt64? {
        guard let data = first(where: { $0.id == id })?.data, (1...8).contains(data.count) else { return nil }
        let value = data.reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        return value <= UInt64.max >> 2 ? value : nil
    }
}

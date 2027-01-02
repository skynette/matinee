public enum ScanDiff {
    public static func merge(old: [MediaFile], new: [MediaFile], unavailable: Set<SourceID>) -> [MediaFile] {
        let known = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<VideoID>()
        var result = new.compactMap { file -> MediaFile? in
            guard seen.insert(file.id).inserted else { return nil }
            var updated = file
            if let previous = known[file.id] {
                updated.added = previous.added
                updated.duration = file.duration ?? previous.duration
            }
            return updated
        }
        for var file in old where unavailable.contains(file.source) && seen.insert(file.id).inserted {
            file.availability = .sourceMissing
            result.append(file)
        }
        return result
    }
}

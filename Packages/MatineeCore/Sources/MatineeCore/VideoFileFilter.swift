import Foundation

public enum VideoFileFilter {
    private static let videos: Set<String> = ["mkv", "mp4", "m4v", "mov", "avi", "webm", "ts", "m2ts",
                                               "wmv", "flv", "mpg", "mpeg", "3gp", "ogv"]
    public static func isVideo(name: String, size: Int64) -> Bool {
        let path = name.lowercased()
        guard size >= 50_000, !path.hasPrefix("."), videos.contains((path as NSString).pathExtension) else { return false }
        return size >= 100_000_000 || !path.split { !$0.isLetter && !$0.isNumber }.contains("sample")
    }

    public static let subtitleExtensions = ["srt", "ass", "ssa", "vtt", "sub"]

    public static func isSubtitle(name: String) -> Bool {
        !name.hasPrefix(".") && subtitleExtensions.contains((name.lowercased() as NSString).pathExtension)
    }
}

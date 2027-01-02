import Foundation

public struct FolderReport: Sendable {
    public var otherFiles = 0
    public var skippedItems = 0
    public init() {}

    public static func isProviderLocation(_ raw: String) -> Bool {
        raw.caseInsensitiveCompare("File Provider Storage") == .orderedSame
    }

    public static func displayName(raw: String, localized: String?) -> String {
        if let name = localized?.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty, !isProviderLocation(name) { return name }
        return isProviderLocation(raw) ? "Files location" : raw
    }

    public func state(videos: Int, provider: Bool) -> SourceSummary.State {
        if skippedItems > 0 { return .partial }
        if videos > 0 { return .available }
        if provider { return .providerLocation }
        return otherFiles > 0 ? .noMatches : .empty
    }
}

extension SourceSummary.State {
    public func folderNotice(_ name: String) -> Notice? {
        switch self {
        case .empty: .empty(name)
        case .noMatches, .providerLocation, .partial: .scanIssue(name, self)
        case .available, .missing, .limited, .denied, .scanning: nil
        }
    }
}

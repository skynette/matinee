import Foundation

public actor JSONStore {
    private let directory: URL
    public private(set) var lastError: String?

    public init(directory: URL) { self.directory = directory }

    public func load<T: Codable & Sendable>(_ name: String, default fallback: T) -> T {
        let path = directory.appending(path: name)
        guard FileManager.default.fileExists(atPath: path.path) else { return fallback }
        do {
            let data = try Data(contentsOf: path)
            return try JSONDecoder().decode(T.self, from: data)
        } catch is DecodingError {
            do {
                var backup = path.appendingPathExtension("corrupt")
                if FileManager.default.fileExists(atPath: backup.path) {
                    backup = path.appendingPathExtension(UUID().uuidString).appendingPathExtension("corrupt")
                }
                try FileManager.default.moveItem(at: path, to: backup)
                try save(name, fallback)
                lastError = "Some saved data was damaged. Rescan your library."
            } catch {
                lastError = "Couldn’t restore saved data. Check free space and try again."
            }
        } catch {
            lastError = "Couldn’t read saved data. Unlock your phone and try again."
        }
        return fallback
    }

    public func save<T: Codable & Sendable>(_ name: String, _ value: T) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: directory.appending(path: name), options: .atomic)
    }
}

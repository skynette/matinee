import Foundation
import MatineeCore
import MatineeUI

struct MetadataHTTP: HTTPFetching {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw TMDBError.offline }
        return (data, http)
    }
}

extension AppModel {
    func enrich() async {
        metadataTask?.cancel()
        let titles = model.library.titles
        metadataTask = Task { [weak self, titleStore, client] in
            let entries = await titleStore.info(for: titles, using: client)
            var changes = 0
            for await (id, metadata) in entries {
                guard let self, !Task.isCancelled else { return }
                info[id] = metadata
                changes += 1
                if changes.isMultiple(of: 20) { model.library = await Self.build(files, info) }
            }
            guard let self, !Task.isCancelled else { return }
            if changes > 0 { model.library = await Self.build(files, info) }
            if await titleStore.badKey { model.keyCheck = .badKey }
            if await titleStore.cacheWriteFailed {
                model.notice = .message("Couldn’t save descriptions. Check free space and try again.")
            }
        }
    }
}

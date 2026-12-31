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
                if changes.isMultiple(of: 20) { await publish(files, refreshImages: true) }
            }
            guard let self, !Task.isCancelled else { return }
            if changes > 0 { await publish(files, refreshImages: true) }
            if await titleStore.badKey { model.keyCheck = .badKey }
            if await titleStore.cacheWriteFailed {
                model.notice = .message("Couldn’t save descriptions. Check free space and try again.")
            }
        }
    }
}

extension AppModel {
    func readKey() {
        guard !sources.contains(where: \.fixture) else { return }
        do {
            if let key = try Keychain.read() {
                model.hasKey = true
                client = TMDBClient(key: key, http: MetadataHTTP())
            }
        } catch { model.notice = .message("Unlock your phone to use saved artwork settings.") }
    }

    func configureSettings(_ actions: inout LibraryActions) {
        actions.saveSettings = { [self] settings in
            model.settings = settings
            Task {
                do { try await store.save("settings.json", settings) }
                catch { model.notice = .message("Couldn't save settings. Check free space and retry.") }
            }
        }
        actions.removeKey = { [self] in
            do {
                try Keychain.write("")
                model.hasKey = false
                model.keyCheck = nil
                client = nil
                metadataTask?.cancel()
            } catch { model.notice = .message("Couldn't remove the key. Unlock your phone and retry.") }
        }
        actions.checkTMDBKey = { [self] key in
            let candidate = TMDBClient(key: key, http: MetadataHTTP())
            do {
                try await candidate.check()
                try Keychain.write(key)
                model.hasKey = true
                client = candidate
                model.keyCheck = .valid
                await enrich()
                return .valid
            } catch TMDBError.badKey {
                model.keyCheck = .badKey
                return .badKey
            } catch {
                model.keyCheck = .offline
                return .offline
            }
        }
    }
}

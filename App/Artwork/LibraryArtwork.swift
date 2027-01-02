import Foundation
import MatineeCore
import MatineeUI

extension AppModel {
    func publish(_ items: [MediaFile], refreshImages: Bool = false) async {
        generation += 1
        let version = generation
        let library = await Self.build(items, info)
        guard version == generation else { return }
        await artwork.update(library, folders: folders)
        guard version == generation else { return }
        model.library = library
        if refreshImages { model.artworkRevision += 1 }
    }

    func probeLengths() {
        scanLengths?.cancel()
        scanLengths = Task { [weak self, files, folders] in
            let probe = VLCProbe()
            var count = 0
            for file in files where file.origin == .folder && file.duration == nil && file.availability == .here {
                guard let self, !Task.isCancelled else { return }
                while model.playing != nil {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                }
                guard let folder = folders[file.source] else { continue }
                let lease = FolderAccess(folder)
                let length = await probe.duration(url: folder.appending(path: file.relativePath))
                withExtendedLifetime(lease) {}
                guard !Task.isCancelled else { return }
                if let length, let index = self.files.firstIndex(where: { $0.id == file.id }) {
                    self.files[index].duration = length
                    count += 1
                    if count.isMultiple(of: 20) { await publish(self.files) }
                }
            }
            guard let self, count > 0, !Task.isCancelled else { return }
            await publish(self.files)
            await persistSources()
        }
    }
}

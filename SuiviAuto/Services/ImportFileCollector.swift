import Foundation

/// Liste les fichiers à importer : fichiers donnés et contenu des dossiers (récursif), formats acceptés seulement.
enum ImportFileCollector {
    struct Result: Equatable {
        var files: [URL]
        /// Fichiers visibles d'un format non pris en charge.
        var skipped: Int
        /// Vrai si la limite a été atteinte.
        var truncated: Bool
    }

    static let defaultLimit = 200

    static func collect(_ urls: [URL], limit: Int = defaultLimit) -> Result {
        let fm = FileManager.default
        var found: [URL] = []
        var skipped = 0
        func consider(_ url: URL) {
            guard !url.lastPathComponent.hasPrefix(".") else { return }
            if DocumentStore.allowedExtensions[url.pathExtension.lowercased()] != nil { found.append(url) } else { skipped += 1 }
        }
        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            guard isDir.boolValue else { consider(url); continue }
            let items = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                      options: [.skipsHiddenFiles, .skipsPackageDescendants])
            while let item = items?.nextObject() as? URL {
                if (try? item.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true { consider(item) }
            }
        }
        let sorted = found.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        return Result(files: Array(sorted.prefix(limit)), skipped: skipped, truncated: sorted.count > limit)
    }
}

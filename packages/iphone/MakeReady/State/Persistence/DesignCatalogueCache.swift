//
//  DesignCatalogueCache.swift
//  member-preview D36 — the served design catalogue's own disk file, beside the state cache.
//
//  One file per environment (the catalogue a Local server serves is not Production's); the file holds the
//  catalogue with its C5 `version`. It is never part of `PersistedState`, so a `currentSchemaVersion` bump
//  (which wipes that cache) leaves it alone.
//

import Foundation

struct DesignCatalogueCache {

    private let directory: URL

    /// - Parameter directory: where the files live (tests); nil is the app's Documents folder, where the state cache is.
    init(directory: URL? = nil) {
        self.directory = directory
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private func fileURL(_ environment: AppConfiguration.SelectedEnvironment) -> URL {
        directory.appendingPathComponent("design_catalogue_\(environment.rawValue).json")
    }

    /// The cached catalogue; nil when there is none. A file that no longer decodes is removed and read as none.
    func read(environment: AppConfiguration.SelectedEnvironment) throws -> DesignCatalogue? {
        let url = fileURL(environment)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            return try JSONDecoder().decode(DesignCatalogue.self, from: Data(contentsOf: url))
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    func write(_ catalogue: DesignCatalogue, environment: AppConfiguration.SelectedEnvironment) throws {
        try JSONEncoder().encode(catalogue).write(to: fileURL(environment), options: .atomic)
    }
}

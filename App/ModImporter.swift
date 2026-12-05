
import Foundation
import ZIPFoundation

struct ModManifest: Codable {
    let name: String
    let version: String
    let bundleID: String
    let description: String
}

enum ModImportError: Error {
    case invalidArchive
    case invalidPath
    case missingManifest
    case incompatibleGame
}

final class ModImporter {
    static let shared = ModImporter()

    private init() {}

    func importMod(
        from url: URL,
        allowedBundleID: String
    ) throws -> ModManifest {
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let destination = FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ImportedMods", isDirectory: true)

        try FileManager.default.createDirectory(
            at: destination,
            withIntermediateDirectories: true
        )

        guard let archive = Archive(
            url: url,
            accessMode: .read
        ) else {
            throw ModImportError.invalidArchive
        }

        let folder = destination.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )

        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )

        for entry in archive {
            let path = entry.path

            // Reject absolute paths and directory traversal.
            guard !path.hasPrefix("/"),
                  !path.split(separator: "/").contains(".."),
                  !path.contains("\\") else {
                throw ModImportError.invalidPath
            }

            let output = folder.appendingPathComponent(path)

            let resolved = output.standardizedFileURL.path
            let root = folder.standardizedFileURL.path + "/"

            guard resolved.hasPrefix(root) else {
                throw ModImportError.invalidPath
            }

            try archive.extract(entry, to: output)
        }

        let manifestURL = folder.appendingPathComponent("manifest.json")

        guard FileManager.default.fileExists(
            atPath: manifestURL.path
        ) else {
            throw ModImportError.missingManifest
        }

        let data = try Data(contentsOf: manifestURL)
        let manifest = try JSONDecoder().decode(
            ModManifest.self,
            from: data
        )

        guard manifest.bundleID == allowedBundleID else {
            throw ModImportError.incompatibleGame
        }

        return manifest
    }
}

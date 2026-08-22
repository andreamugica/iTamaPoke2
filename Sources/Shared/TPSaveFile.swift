//
// Save export/import through the iPhone Files app.
//
// Original to this port -- the firmware moves saves over USB with its own PUT
// protocol (tools/send_sd.py), which has no equivalent here.
//

import Foundation

/// Reads and writes the creature's state as a file in the app's Documents
/// folder, which `UIFileSharingEnabled` publishes to Files.
///
/// Unlike the sibling iOS port's `TPSaveFile` (a hand-rolled JSON dump of the
/// whole `UserDefaults` namespace, written for an upstream fork whose save
/// format had no native serialiser), this fork's `upstream/save.h` already
/// defines one: `saveExport`/`saveImport` walk `SAVE_FIELDS` -- every key the
/// firmware itself persists to NVS -- into a single length-prefixed binary
/// blob with its own magic/version/checksum, bridged to Swift as `TPSave`.
/// Reusing that instead of re-deriving the field list here means a submodule
/// bump that adds a save key is picked up automatically, with the same
/// whole-blob-validated-before-anything-is-touched guarantee the firmware's
/// own console `EXPORT`/`IMPORT` commands have.
enum TPSaveFile {

    /// Written after every save, so the copy in Files is always current.
    /// `.tpk2` (not `.json`): the payload is `TPSave`'s opaque binary blob,
    /// not a human-editable document -- see `TPSave.h` for the format.
    static let exportName = "iTamaPoke2-save.tpk2"
    /// Drop a file under this name into the folder to load it on next launch.
    static let importName = "iTamaPoke2-import.tpk2"

    // MARK: - Locations

    static var documentsURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    // MARK: - Encoding / decoding

    /// Thin `Error` wrapper so call sites don't need to import the ObjC
    /// `TPSaveError` domain directly to describe an import failure.
    enum ImportError: Error, CustomStringConvertible {
        case rejected(String)

        var description: String {
            switch self {
            case .rejected(let reason): return reason
            }
        }
    }

    /// `TPSave.exportSaveWithError:`'s blob, or `nil` if the store is
    /// unexpectedly too large to fit (see `TPSave.h` -- should not happen).
    /// Swift imports the ObjC `...WithError:(NSError **)` pattern as
    /// `throws`, dropping the error parameter entirely.
    static func encode() -> Data? {
        try? TPSave.export()
    }

    /// Validates and applies a save blob via `TPSave.importSave:error:`,
    /// which checks magic/version/checksum before writing anything -- a
    /// rejected import leaves the current save completely untouched.
    static func apply(_ data: Data) throws {
        do {
            try TPSave.import(data)
        } catch {
            throw ImportError.rejected(error.localizedDescription)
        }
    }

    // MARK: - Files folder

    /// Refreshes the exported copy. Cheap enough to call on every save.
    @discardableResult
    static func writeExport() -> Bool {
        guard let dir = documentsURL, let data = encode() else { return false }
        do {
            try data.write(to: dir.appendingPathComponent(exportName), options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Loads `iTamaPoke2-import.tpk2` if the user put one there, then renames
    /// it so the next launch does not silently re-apply it. Returns true when
    /// the live state changed and the Pet needs reloading.
    ///
    /// Import is deliberately opt-in by filename: the export sitting alongside
    /// it must never be re-imported on its own, or restarting the app would
    /// roll the creature back to whenever that file was written.
    static func consumeImport() throws -> Bool {
        guard let dir = documentsURL else { return false }
        let src = dir.appendingPathComponent(importName)
        guard FileManager.default.fileExists(atPath: src.path) else { return false }

        let data = try Data(contentsOf: src)
        try apply(data)

        let stamp = Int(Date().timeIntervalSince1970)
        let done = dir.appendingPathComponent("\(importName).imported-\(stamp)")
        try? FileManager.default.moveItem(at: src, to: done)
        return true
    }

    /// A short note in the folder itself, so the flow is discoverable from
    /// Files without having to find the README in the repo.
    static func writeReadme() {
        guard let dir = documentsURL else { return }
        let text = """
        iTamaPoke2 save data
        =====================

        \(exportName)
            Your creature, party, box, badges and Pokedex progress, refreshed
            every time the app saves. Copy it somewhere safe, or onto another
            device, to keep a backup.

        To restore a save
            Put the file back in this folder, renamed to:

                \(importName)

            then open the app. It loads on launch and is renamed afterwards, so
            it will not be applied twice. Importing REPLACES everything
            currently on this device.

        The file is a single binary blob (not human-editable) in the same
        format the firmware's own serial-console EXPORT/IMPORT commands use --
        see upstream/save.h. It is checked for validity as a whole before
        anything is changed, so a corrupted or foreign file is rejected
        without touching your current save.
        """
        try? text.write(to: dir.appendingPathComponent("README.txt"),
                        atomically: true, encoding: .utf8)
    }
}

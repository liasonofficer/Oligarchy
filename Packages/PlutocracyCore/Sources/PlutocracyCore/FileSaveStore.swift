// File-backed save store. Layout: <directory>/current.save, <directory>/quarantine/<UTC stamp>.save.
//
// Commit ordering (plan section 11): write `current.save.tmp` -> fsync it (F_FULLFSYNC when the last action is
// advance/endActions, plain fsync otherwise) -> rename over `current.save` (atomic: old or new, never torn) ->
// fsync the directory (same strength). A failure at any step removes the temp file and leaves `current.save`
// as it was.
//
// Durability caveat: fsync on Apple platforms does not force the drive cache; F_FULLFSYNC does. Real
// power-loss durability cannot be proven by tests here; it is a documented MANUAL check (plan section 7).
// There is deliberately no .prev fallback (it would be one action behind: a reload-after-DOJ scum path).
import Foundation
import MVEEngine

public final class FileSaveStore: SaveStore {
    public let directory: URL
    private let clock: () -> Int

    public init(directory: URL, clock: @escaping () -> Int = { Int(Date().timeIntervalSince1970) }) {
        self.directory = directory
        self.clock = clock
    }

    var currentURL: URL { directory.appendingPathComponent("current.save") }
    var tempURL: URL { directory.appendingPathComponent("current.save.tmp") }
    public var quarantineDirectory: URL { directory.appendingPathComponent("quarantine", isDirectory: true) }

    public func load() throws -> Data? {
        guard FileManager.default.fileExists(atPath: currentURL.path) else { return nil }
        do { return try Data(contentsOf: currentURL) } catch { throw StoreError.readFailed }
    }

    public func commit(_ text: String) throws {
        let existing = try load()
        let new = try SaveRules.validate(committed: existing, newText: text)
        let strong = SaveRules.endsQuarter(new)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try writeTemp(Array(text.utf8), strong: strong)
            if rename(tempURL.path, currentURL.path) != 0 { throw StoreError.writeFailed }
            try syncDirectory(strong: strong)
        } catch {
            unlink(tempURL.path)
            throw StoreError.writeFailed
        }
    }

    public func deleteCurrent() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        do {
            if FileManager.default.fileExists(atPath: currentURL.path) {
                try FileManager.default.removeItem(at: currentURL)
            }
            unlink(tempURL.path)
            try syncDirectory(strong: true)
        } catch { throw StoreError.deleteFailed }
    }

    public func quarantineCurrent() throws {
        guard FileManager.default.fileExists(atPath: currentURL.path) else { return }
        do {
            try FileManager.default.createDirectory(at: quarantineDirectory, withIntermediateDirectories: true)
            let stamp = utcStamp(clock())
            var target = quarantineDirectory.appendingPathComponent("\(stamp).save")
            var n = 1
            while FileManager.default.fileExists(atPath: target.path) {
                target = quarantineDirectory.appendingPathComponent("\(stamp)-\(n).save")
                n += 1
            }
            try FileManager.default.moveItem(at: currentURL, to: target)
            try syncDirectory(strong: true)
        } catch { throw StoreError.quarantineFailed }
    }

    // MARK: POSIX plumbing

    private func flush(_ fd: Int32, strong: Bool) throws {
        if strong {
            if fcntl(fd, F_FULLFSYNC) == 0 { return }
            // Some file systems refuse F_FULLFSYNC; fall back to fsync rather than fail the commit.
        }
        if fsync(fd) != 0 { throw StoreError.writeFailed }
    }

    private func writeTemp(_ bytes: [UInt8], strong: Bool) throws {
        let fd = open(tempURL.path, O_WRONLY | O_CREAT | O_TRUNC, 0o600)
        if fd < 0 { throw StoreError.writeFailed }
        defer { close(fd) }
        var off = 0
        try bytes.withUnsafeBytes { buf in
            while off < bytes.count {
                let n = write(fd, buf.baseAddress! + off, bytes.count - off)
                if n < 0 {
                    if errno == EINTR { continue }
                    throw StoreError.writeFailed
                }
                off += n
            }
        }
        try flush(fd, strong: strong)
    }

    private func syncDirectory(strong: Bool) throws {
        let fd = open(directory.path, O_RDONLY)
        if fd < 0 { throw StoreError.writeFailed }
        defer { close(fd) }
        try flush(fd, strong: strong)
    }
}

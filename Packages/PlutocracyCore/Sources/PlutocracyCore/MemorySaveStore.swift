// In-memory store for tests and previews: an injectable failure hook and a spy log.
import Foundation
import MVEEngine

public enum StoreOperation: Equatable, Sendable {
    case load, commit, deleteCurrent, quarantineCurrent
}

public final class MemorySaveStore: SaveStore {
    public private(set) var current: Data?
    public private(set) var quarantined: [Data] = []
    /// Spy log: "load", "commit:<actionCount>", "commit-failed", "delete", "quarantine".
    public private(set) var log: [String] = []
    /// Called before each operation; a throw fails the operation and changes nothing.
    public var failureHook: ((StoreOperation) throws -> Void)?

    public init(current: Data? = nil) { self.current = current }

    public func load() throws -> Data? {
        log.append("load")
        try failureHook?(.load)
        return current
    }

    public func commit(_ text: String) throws {
        do {
            try failureHook?(.commit)
            let new = try SaveRules.validate(committed: current, newText: text)
            current = Data(text.utf8)
            log.append("commit:\(new.actions.count)")
        } catch {
            log.append("commit-failed")
            throw error
        }
    }

    public func deleteCurrent() throws {
        try failureHook?(.deleteCurrent)
        current = nil
        log.append("delete")
    }

    public func quarantineCurrent() throws {
        try failureHook?(.quarantineCurrent)
        if let c = current { quarantined.append(c) }
        current = nil
        log.append("quarantine")
    }
}

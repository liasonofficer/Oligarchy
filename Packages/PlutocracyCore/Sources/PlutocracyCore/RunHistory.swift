// Local run history: score, status, quarter, end time (integer unix seconds) and an abandoned flag. No personal
// data. At most 100 records; upsert keyed by `finalHash` so finalizing twice is idempotent.
import Foundation

public enum RunStatus: String, Codable, Sendable, Equatable {
    case completed, bankrupt, indicted, abandoned
}

public struct RunRecord: Codable, Sendable, Equatable {
    public var finalHash: String
    public var score: Int
    public var status: RunStatus
    public var quarter: Int
    public var endedAt: Int
    public var abandoned: Bool

    public init(finalHash: String, score: Int, status: RunStatus, quarter: Int, endedAt: Int, abandoned: Bool) {
        self.finalHash = finalHash; self.score = score; self.status = status
        self.quarter = quarter; self.endedAt = endedAt; self.abandoned = abandoned
    }
}

public protocol RunHistoryStore: AnyObject {
    func records() throws -> [RunRecord]
    func upsert(_ record: RunRecord) throws
}

public enum RunHistory {
    public static let maxRecords = 100

    /// Replaces the record with the same finalHash in place, else appends; keeps the newest `maxRecords`.
    public static func upserting(_ list: [RunRecord], _ r: RunRecord) -> [RunRecord] {
        var out = list
        if let i = out.firstIndex(where: { $0.finalHash == r.finalHash }) {
            out[i] = r
        } else {
            out.append(r)
        }
        if out.count > maxRecords { out.removeFirst(out.count - maxRecords) }
        return out
    }
}

public enum HistoryOperation: Equatable, Sendable { case read, upsert }

public final class MemoryRunHistoryStore: RunHistoryStore {
    public private(set) var list: [RunRecord] = []
    public var failureHook: ((HistoryOperation) throws -> Void)?
    public init() {}

    public func records() throws -> [RunRecord] {
        try failureHook?(.read)
        return list
    }

    public func upsert(_ record: RunRecord) throws {
        try failureHook?(.upsert)
        list = RunHistory.upserting(list, record)
    }
}

/// JSON file (one array). An unreadable file is treated as empty by `upsert` (history is not worth blocking
/// play over); `records()` reports it as `historyUnreadable`.
public final class FileRunHistoryStore: RunHistoryStore {
    public let url: URL
    public init(url: URL) { self.url = url }

    public func records() throws -> [RunRecord] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            return try JSONDecoder().decode([RunRecord].self, from: Data(contentsOf: url))
        } catch { throw StoreError.historyUnreadable }
    }

    public func upsert(_ record: RunRecord) throws {
        let current = (try? records()) ?? []
        let next = RunHistory.upserting(current, record)
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let enc = JSONEncoder()
            enc.outputFormatting = [.sortedKeys]
            try enc.encode(next).write(to: url, options: .atomic)
        } catch { throw StoreError.historyWriteFailed }
    }
}

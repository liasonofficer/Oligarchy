// Save storage seam (plan docs/plutocracy-save-and-shell-plan.md section 3, 4 and 11, milestone V5).
// A store holds at most one in-progress run ("current save"). It validates what it is asked to commit: the text
// must decode, and its action log must EXTEND the committed one (compared as decoded [Action], never as bytes,
// because non-canonical but equal logs load).
import Foundation
import MVEEngine

/// Typed storage failures. Payload-free on purpose: the UI shows the case name only.
public enum StoreError: Error, Equatable, Sendable {
    case readFailed
    case writeFailed
    case deleteFailed
    case quarantineFailed
    case invalidSave          // the text offered to commit does not decode
    case committedUnreadable  // the committed file does not decode, so nothing can extend it
    case notExtending         // the offered log does not extend the committed one
    case historyUnreadable
    case historyWriteFailed
}

public protocol SaveStore: AnyObject {
    /// Raw bytes of the current save, or nil when there is none.
    func load() throws -> Data?
    /// Durably replaces the current save. Throws (changing nothing) unless `text` decodes and extends the
    /// committed log (or there is no committed save).
    func commit(_ text: String) throws
    /// Removes the current save (no-op when absent).
    func deleteCurrent() throws
    /// Moves the current save aside (never deletes it silently).
    func quarantineCurrent() throws
}

enum SaveRules {
    /// Decodes `newText` and checks it extends `committed` (same preset and seed, committed actions are a prefix).
    static func validate(committed: Data?, newText: String) throws -> GameSession {
        guard case .success(let new) = SaveCodec.decode(newText) else { throw StoreError.invalidSave }
        guard let committed else { return new }
        guard case .success(let old) = SaveCodec.decode(utf8: Array(committed)) else {
            throw StoreError.committedUnreadable
        }
        let n = old.actions.count
        guard old.preset == new.preset,
              headerSeed(Array(committed)) == headerSeed(Array(newText.utf8)),
              new.actions.count >= n,
              Array(new.actions.prefix(n)) == old.actions
        else { throw StoreError.notExtending }
        return new
    }

    /// Seed field of an already-validated header (the engine hides the seed on GameState).
    private static func headerSeed(_ bytes: [UInt8]) -> String? {
        let first = Array(bytes.prefix { $0 != 0x0A })
        guard let h = JSONScalar.parseList(utf8: first), h.count > 5, case .string(let s) = h[5] else { return nil }
        return s
    }

    static func endsQuarter(_ s: GameSession) -> Bool {
        switch s.actions.last {
        case .some(.advance), .some(.endActions): return true
        default: return false
        }
    }
}

/// UTC "yyyyMMddTHHmmssZ" from unix seconds (integer civil-date arithmetic; no Date formatting).
func utcStamp(_ unix: Int) -> String {
    var d = unix / 86_400
    var rem = unix % 86_400
    if rem < 0 { rem += 86_400; d -= 1 }
    let z = d + 719_468
    let era = (z >= 0 ? z : z - 146_096) / 146_097
    let doe = z - era * 146_097
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
    let y0 = yoe + era * 400
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    let mp = (5 * doy + 2) / 153
    let day = doy - (153 * mp + 2) / 5 + 1
    let month = mp < 10 ? mp + 3 : mp - 9
    let year = month <= 2 ? y0 + 1 : y0
    func p(_ v: Int, _ w: Int) -> String {
        let s = String(v)
        return String(repeating: "0", count: max(0, w - s.count)) + s
    }
    return "\(p(year, 4))\(p(month, 2))\(p(day, 2))T\(p(rem / 3600, 2))\(p((rem % 3600) / 60, 2))\(p(rem % 60, 2))Z"
}

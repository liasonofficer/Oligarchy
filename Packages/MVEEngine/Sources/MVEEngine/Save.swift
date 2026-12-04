// Save codec v1 (plan docs/plutocracy-save-and-shell-plan.md section 3, milestone V3).
// Pure Swift over bytes and strings: no Foundation, no file I/O (the store layer owns that).
// A save is the seed, the preset id, the accepted-action log and the final state hash. Nothing else about the
// run is stored; every loaded value is produced by replaying the log through `reduce`.

/// Why a save failed to load. Line numbers are 1-based file lines (line 1 is the header, the first action is
/// line 2).
public enum SaveError: Error, Equatable, Sendable {
    case empty
    case tooLarge
    case badLineFormat(line: Int)
    case badHeader
    case wrongMagic
    case unsupportedFormat(Int)
    case rulesMismatch(String)
    case unknownPreset(String)
    case configMismatch
    case badSeed
    case countMismatch
    case tooManyActions
    case malformedAction(line: Int)
    case rejectedAction(line: Int, RejectReason)
    case hashMismatch
}

/// The parsed header line of a save.
public struct SaveHeader: Sendable, Equatable {
    public let formatVersion: Int
    public let rulesVersion: String
    public let preset: String
    public let configDigest: String
    public let seed: String
    public let actionCount: Int
    public let finalHash: String
    public let magic: String

    /// Nil unless the line is exactly 8 scalars of the right kinds.
    init?(_ h: [JSONScalar]) {
        guard h.count == 8, case .string(let mg) = h[0], case .int(let fv) = h[1], case .string(let rv) = h[2],
              case .string(let pr) = h[3], case .string(let dg) = h[4], case .string(let sd) = h[5],
              case .int(let cnt) = h[6], case .string(let fh) = h[7]
        else { return nil }
        magic = mg; formatVersion = fv; rulesVersion = rv; preset = pr; configDigest = dg; seed = sd
        actionCount = cnt; finalHash = fh
    }
}

public enum SaveCodec {
    public static let magic = "plutocracy-save"
    public static let formatVersion = 1
    public static let rulesVersion = "2.2"
    public static let maxBytes = 65_536

    /// Canonical text: header line, then one action per line in `Action.scalars` form, every line ending in `\n`.
    public static func encode(_ s: GameSession) -> String {
        let header: [JSONScalar] = [
            .string(magic), .int(formatVersion), .string(rulesVersion), .string(s.preset.rawValue),
            .string(s.preset.digest), .string(String(s.state.seed)), .int(s.actions.count), .string(s.hash),
        ]
        var out = line(header)
        for a in s.actions { out += line(a.scalars) }
        return out
    }

    private static func line(_ scalars: [JSONScalar]) -> String {
        "[" + scalars.map { $0.jsonText }.joined(separator: ",") + "]\n"
    }

    public static func decode(_ text: String) -> Result<GameSession, SaveError> {
        decode(utf8: Array(text.utf8))
    }

    /// Validates in the order of plan section 3; the first failure wins.
    public static func decode(utf8 bytes: [UInt8]) -> Result<GameSession, SaveError> {
        if bytes.count > maxBytes { return .failure(.tooLarge) }
        if bytes.isEmpty { return .failure(.empty) }

        // Line structure: UTF-8, no BOM, no CR, no empty line, exactly one final newline.
        var lines: [[UInt8]] = []
        var cur: [UInt8] = []
        for b in bytes {
            if b == 0x0A { lines.append(cur); cur = [] } else { cur.append(b) }
        }
        let terminated = bytes[bytes.count - 1] == 0x0A
        if !terminated { lines.append(cur) }
        for (i, l) in lines.enumerated() {
            let n = i + 1
            if n == 1 && l.count >= 3 && l[0] == 0xEF && l[1] == 0xBB && l[2] == 0xBF {
                return .failure(.badLineFormat(line: n))
            }
            if l.isEmpty || l.contains(0x0D) { return .failure(.badLineFormat(line: n)) }
            if Array(String(decoding: l, as: UTF8.self).utf8) != l { return .failure(.badLineFormat(line: n)) }
        }
        if !terminated { return .failure(.badLineFormat(line: lines.count)) }

        // Header.
        guard let raw0 = JSONScalar.parseList(utf8: lines[0]), let h = SaveHeader(raw0) else {
            return .failure(.badHeader)
        }
        if h.magic != magic { return .failure(.wrongMagic) }
        if h.formatVersion != formatVersion { return .failure(.unsupportedFormat(h.formatVersion)) }
        if h.rulesVersion != rulesVersion { return .failure(.rulesMismatch(h.rulesVersion)) }
        guard let preset = ConfigPreset(rawValue: h.preset) else { return .failure(.unknownPreset(h.preset)) }
        if h.configDigest != preset.digest { return .failure(.configMismatch) }
        guard let seed = parseSeed(h.seed) else { return .failure(.badSeed) }
        if h.actionCount != lines.count - 1 { return .failure(.countMismatch) }
        if h.actionCount > GameSession.maxActions { return .failure(.tooManyActions) }

        // Replay: every value in the result is produced by reduce.
        var session = GameSession(seed: seed, preset: preset)
        var i = 1
        while i < lines.count {
            let n = i + 1
            guard let raw = JSONScalar.parseList(utf8: lines[i]), let a = Action.parse(raw) else {
                return .failure(.malformedAction(line: n))
            }
            if case .rejected(let r) = session.apply(a) { return .failure(.rejectedAction(line: n, r)) }
            i += 1
        }
        if session.hash != h.finalHash { return .failure(.hashMismatch) }
        return .success(session)
    }

    /// Decimal digits only, no sign, no leading zero unless exactly "0", must fit UInt64.
    private static func parseSeed(_ s: String) -> UInt64? {
        let u = Array(s.utf8)
        if u.isEmpty || u.count > 20 { return nil }
        for b in u where b < 0x30 || b > 0x39 { return nil }
        if u.count > 1 && u[0] == 0x30 { return nil }
        return UInt64(s)
    }
}

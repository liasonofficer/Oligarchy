// Error codes shown to the player: the enum CASE NAME only. Never payload strings (SaveError.rulesMismatch and
// .unknownPreset carry up to 64 KB of file text).
import MVEEngine

func errorCode(_ e: Error) -> String {
    if let s = e as? SaveError {
        switch s {
        case .empty: return "empty"
        case .tooLarge: return "tooLarge"
        case .badLineFormat: return "badLineFormat"
        case .badHeader: return "badHeader"
        case .wrongMagic: return "wrongMagic"
        case .unsupportedFormat: return "unsupportedFormat"
        case .rulesMismatch: return "rulesMismatch"
        case .unknownPreset: return "unknownPreset"
        case .configMismatch: return "configMismatch"
        case .badSeed: return "badSeed"
        case .countMismatch: return "countMismatch"
        case .tooManyActions: return "tooManyActions"
        case .malformedAction: return "malformedAction"
        case .rejectedAction: return "rejectedAction"
        case .hashMismatch: return "hashMismatch"
        }
    }
    if let s = e as? StoreError {
        switch s {
        case .readFailed: return "readFailed"
        case .writeFailed: return "writeFailed"
        case .deleteFailed: return "deleteFailed"
        case .quarantineFailed: return "quarantineFailed"
        case .invalidSave: return "invalidSave"
        case .committedUnreadable: return "committedUnreadable"
        case .notExtending: return "notExtending"
        case .historyUnreadable: return "historyUnreadable"
        case .historyWriteFailed: return "historyWriteFailed"
        }
    }
    return "storeFailure"
}

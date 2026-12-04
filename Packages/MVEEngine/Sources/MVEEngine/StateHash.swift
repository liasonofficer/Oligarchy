import Foundation
import CryptoKit

// Hand-written canonical JSON: Python's sorted-key order, compact separators, integers only.
// Field order below is the sorted order of the snake_case Python names. cfg is excluded.

private func ints(_ a: [Int]) -> String { jsonIntArray(a) }

private func firmJSON(_ f: Firm) -> String {
    var s = "{"
    s += "\"audit_timer\":\(f.auditTimer),\"boost\":\(f.boost),\"boost_timer\":\(f.boostTimer),"
    s += "\"defense_timer\":\(f.defenseTimer),\"divest_lock\":\(f.divestLock),"
    s += "\"event_mod\":\(f.eventMod),\"event_mod_timer\":\(f.eventModTimer),"
    s += "\"ever_divested\":\(f.everDivested),\"fund\":\(f.fund),\"margin\":\(f.margin),"
    s += "\"pi\":\(f.pi),\"pi_bar\":\(f.piBar),\"pi_prev\":\(f.piPrev),\"rev\":\(f.rev),"
    s += "\"seats\":\(f.seats),\"share\":\(f.share),\"stance\":\(f.stance),\"v\":\(f.v),\"vc\":\(f.vc)}"
    return s
}

private func officeJSON(_ o: Office) -> String {
    var s = "{"
    s += "\"cooldown\":\(o.cooldown),\"held\":\(o.held),\"loyalty\":\(o.loyalty),\"paid\":\(o.paid),"
    s += "\"retainer_on\":\(o.retainerOn),\"tenure\":\(o.tenure),\"used_this_q\":\(o.usedThisQ),"
    s += "\"uses\":\(o.uses)}"
    return s
}

private func arrayJSON(_ parts: [String]) -> String {
    var s = "["
    var first = true
    for p in parts {
        if !first { s += "," }
        first = false
        s += p
    }
    return s + "]"
}

public func canonicalJSON(_ st: GameState) -> String {
    var s = "{"
    s += "\"ap\":\(st.ap),\"bankrupt\":\(st.bankrupt),\"cash\":\(st.cash),\"debt\":\(st.debt),"
    s += "\"deck\":\(ints(st.deck)),\"deck_pos\":\(st.deckPos),\"doj_rolls\":\(st.dojRolls),"
    s += "\"event_log\":\(ints(st.eventLog)),\"finance_actions\":\(st.financeActions),"
    s += "\"firms\":\(arrayJSON(st.firms.map(firmJSON))),"
    s += "\"growth_bp\":\(st.growthBp),\"growth_timer\":\(st.growthTimer),\"heat\":\(st.heat),"
    s += "\"indicted\":\(st.indicted),\"influence\":\(st.influence),\"ltv_bp\":\(st.ltvBp),"
    s += "\"ltv_timer\":\(st.ltvTimer),\"offices\":\(arrayJSON(st.offices.map(officeJSON))),"
    s += "\"phase\":\"\(st.phase.rawValue)\",\"pr_log\":\(ints(st.prLog)),\"q\":\(st.q),"
    s += "\"quash_uses\":\(st.quashUses),\"r_t\":\(st.rT),\"rng_state\":\(st.rngState),"
    s += "\"s_ctrl_last\":\(st.sCtrlLast),\"score\":\(st.score),\"seed\":\(st.seed),"
    s += "\"subsidy_uses\":\(st.subsidyUses)}"
    return s
}

/// Lowercase hex SHA-256 of the canonical JSON.
public func stateHash(_ st: GameState) -> String {
    let digest = SHA256.hash(data: Data(canonicalJSON(st).utf8))
    var out = ""
    for b in digest {
        let h = String(b, radix: 16)
        out += h.count == 1 ? "0" + h : h
    }
    return out
}

/// Lowercase hex SHA-256 of `cfg.canonicalDump()` (save-format configDigest, plan §3).
public func configDigest(_ cfg: Config) -> String {
    let digest = SHA256.hash(data: Data(cfg.canonicalDump().utf8))
    var out = ""
    for b in digest {
        let h = String(b, radix: 16)
        out += h.count == 1 ? "0" + h : h
    }
    return out
}

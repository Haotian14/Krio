// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

enum PokerPersona: Int, CaseIterable {
    case gto, tag, lag, station, rock, maniac

    var badge: String {
        switch self {
        case .gto: return "G"
        case .tag: return "T"
        case .lag: return "L"
        case .station: return "S"
        case .rock: return "R"
        case .maniac: return "M"
        }
    }

    var themeColor: UInt32 {
        switch self {
        case .gto: return 0x80B5DE
        case .tag: return 0xD4AA67
        case .lag: return 0xB1A0E2
        case .station: return 0x7CC9AC
        case .rock: return 0xB6BCCC
        case .maniac: return 0xE9898E
        }
    }

    var tendencies: (tightness: Double, aggression: Double, bluffFreq: Double, callThreshold: Double) {
        switch self {
        case .gto: return (1, 1, 0.06, 1)
        case .tag: return (1.18, 1.25, 0.12, 1.15)
        case .lag: return (0.75, 1.40, 0.28, 0.95)
        case .station: return (0.72, 0.55, 0.03, 0.55)
        case .rock: return (1.40, 0.80, 0.02, 1.45)
        case .maniac: return (0.63, 1.85, 0.45, 0.75)
        }
    }
}

enum PokerAI {
    static func action(in engine: TexasHoldemEngine, seat id: Int,
                       using random: inout some RandomNumberGenerator) -> PokerAction? {
        guard let legal = engine.legalActions(for: id) else { return nil }
        let seat = engine.seats[id]
        let style = (seat.persona ?? .gto).tendencies
        let preflop = engine.street == .preflop
        let strength = preflop ? startingStrength(seat) : postflopStrength(seat, board: engine.board)
        let odds = Double(legal.callAmount) / Double(max(1, engine.pot + legal.callAmount))
        let noise = Double.random(in: -0.08...0.08, using: &random)
        let pressure = Double(legal.callAmount) / Double(seat.stack)
        let callBar = preflop ? max(0.32, odds * 1.4 + 0.15) : max(0.16, odds + 0.09)
        let willing = strength + noise >= callBar * style.tightness * style.callThreshold + pressure * 0.15

        let raiseBar = (preflop ? 0.66 : 0.56) * style.tightness
            + (legal.canCheck ? 0 : odds * 0.29 + pressure * 0.14)
        let valueChance = min(0.97, style.aggression * (strength > 0.85 ? 0.83 : 0.57))
        let bluffChance = style.bluffFreq * (legal.canCheck ? 0.66 : max(0, 0.29 - pressure))
        let roll = Double.random(in: 0..<1, using: &random)
        if legal.canRaise && (strength + noise >= raiseBar ? roll < valueChance : roll < bluffChance) {
            let base = preflop ? max(TexasHoldemEngine.bigBlind * 2, engine.currentBet) : engine.pot
            let fraction = (0.38 + strength * 0.30) * style.aggression
            let extra = Int((Double(base) * fraction / 10).rounded()) * 10
            return .raise(to: legal.clampedRaise(engine.currentBet + extra))
        }
        if legal.canCheck { return .check }
        return willing ? .call : .fold
    }

    private static func startingStrength(_ seat: PokerSeat) -> Double {
        let first = seat.holeCards[0]
        let second = seat.holeCards[1]
        let high = max(first.rank.rawValue, second.rank.rawValue)
        let gap = abs(first.rank.rawValue - second.rank.rawValue)
        // Chen high-card scale, with premiums for pairs, suited cards and connectors.
        var points: Double
        switch high {
        case 14: points = 10
        case 13: points = 8
        case 12: points = 7
        case 11: points = 6
        default: points = Double(high) / 2
        }
        if gap == 0 { points = max(5, points * 2) }
        if first.suit == second.suit { points += 2 }
        points -= [0, 0, 1, 2, 4, 5][min(gap, 5)]
        if (1...2).contains(gap), high < 12 { points += 1 }

        let positionBonus: Double
        switch seat.position {
        case .button, .cutoff: positionBonus = 0.09
        case .hijack, .bigBlind: positionBonus = 0.04
        case .underTheGun, .smallBlind: positionBonus = 0
        }
        return min(1, max(0.04, (points + 1) / 15 + positionBonus))
    }

    private static func postflopStrength(_ seat: PokerSeat, board: [PokerCard]) -> Double {
        let cards = board + seat.holeCards
        guard let hand = PokerHandEvaluator.evaluate(cards) else { return 0 }
        let base = [0.13, 0.44, 0.64, 0.75, 0.84, 0.89, 0.94, 0.98, 1, 1]
        let high = Double(hand.tiebreakers[0]) / 14
        var strength = base[hand.category.rawValue] + (high - 0.5) * 0.16
        if let boardHand = PokerHandEvaluator.evaluate(board), boardHand == hand { strength *= 0.55 }
        if hand.category == .pair, !seat.holeCards.contains(where: { $0.rank.rawValue == hand.tiebreakers[0] }) {
            strength -= 0.14
        }
        if board.count < 5 && hand.category.rawValue < HandCategory.straight.rawValue {
            let flushDraw = Dictionary(grouping: cards, by: \.suit).contains { suit, suitedCards in
                suitedCards.count == 4 && seat.holeCards.contains { $0.suit == suit }
            }
            let ranks = Set(cards.map { $0.rank.rawValue })
            let straightOuts = (2...14).filter {
                !ranks.contains($0) && PokerHandEvaluator.straightHigh(ranks.union([$0])) != nil
            }.count
            let draw = (flushDraw ? 0.19 : 0) + Double(straightOuts) * 0.08
            strength += draw * (board.count == 3 ? 1 : 0.67)
        }
        return min(1, strength)
    }
}

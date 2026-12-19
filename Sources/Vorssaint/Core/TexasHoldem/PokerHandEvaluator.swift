// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

enum HandCategory: Int, CaseIterable {
    case highCard, pair, twoPair, threeOfAKind, straight, flush, fullHouse, fourOfAKind,
         straightFlush, royalFlush
}

struct EvaluatedHand: Comparable {
    let category: HandCategory
    let tiebreakers: [Int]
    let bestFive: [PokerCard]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.category == rhs.category && lhs.tiebreakers == rhs.tiebreakers
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.category != rhs.category { return lhs.category.rawValue < rhs.category.rawValue }
        return lhs.tiebreakers.lexicographicallyPrecedes(rhs.tiebreakers)
    }

    func localizedName(language: AppLanguage) -> String {
        FeatureStrings.texasHoldem(language).handName(category)
    }
}

enum PokerHandEvaluator {
    static func evaluate(_ cards: [PokerCard]) -> EvaluatedHand? {
        guard (5...7).contains(cards.count), Set(cards).count == cards.count else { return nil }
        guard cards.count > 5 else { return evaluateFive(cards) }

        var best: EvaluatedHand?
        for first in cards.indices {
            // A six-card hand omits one card; a seven-card hand omits two.
            let secondOmissions = cards.count == 6 ? first..<(first + 1) : (first + 1)..<cards.count
            for second in secondOmissions {
                let five = cards.enumerated().compactMap { index, card in
                    index == first || index == second ? nil : card
                }
                let candidate = evaluateFive(five)
                if best.map({ $0 < candidate }) ?? true { best = candidate }
            }
        }
        return best
    }

    static func straightHigh(_ ranks: Set<Int>) -> Int? {
        for high in stride(from: 14, through: 6, by: -1) where (high - 4...high).allSatisfy(ranks.contains) {
            return high
        }
        return [14, 2, 3, 4, 5].allSatisfy(ranks.contains) ? 5 : nil
    }

    private static func evaluateFive(_ cards: [PokerCard]) -> EvaluatedHand {
        let ranks = cards.map { $0.rank.rawValue }.sorted(by: >)
        let groups = Dictionary(grouping: ranks, by: { $0 }).values.sorted {
            $0.count == $1.count ? $0[0] > $1[0] : $0.count > $1.count
        }
        let groupedRanks = groups.map { $0[0] }
        let flush = cards.allSatisfy { $0.suit == cards[0].suit }
        let straight = straightHigh(Set(ranks))
        let category: HandCategory
        let tiebreakers: [Int]
        switch (flush, straight, groups.map(\.count)) {
        case (true, 14?, _): (category, tiebreakers) = (.royalFlush, [14])
        case (true, let high?, _): (category, tiebreakers) = (.straightFlush, [high])
        case (_, _, [4, 1]): (category, tiebreakers) = (.fourOfAKind, groupedRanks)
        case (_, _, [3, 2]): (category, tiebreakers) = (.fullHouse, groupedRanks)
        case (true, nil, _): (category, tiebreakers) = (.flush, ranks)
        case (_, let high?, _): (category, tiebreakers) = (.straight, [high])
        case (_, _, [3, 1, 1]): (category, tiebreakers) = (.threeOfAKind, groupedRanks)
        case (_, _, [2, 2, 1]): (category, tiebreakers) = (.twoPair, groupedRanks)
        case (_, _, [2, 1, 1, 1]): (category, tiebreakers) = (.pair, groupedRanks)
        default: (category, tiebreakers) = (.highCard, ranks)
        }
        return EvaluatedHand(category: category, tiebreakers: tiebreakers, bestFive: cards)
    }
}

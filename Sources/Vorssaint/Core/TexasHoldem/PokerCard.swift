// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

struct PokerCard: Hashable, Identifiable {
    enum Suit: CaseIterable {
        case spades, hearts, diamonds, clubs

        var symbol: String {
            switch self {
            case .spades: return "♠"
            case .hearts: return "♥"
            case .diamonds: return "♦"
            case .clubs: return "♣"
            }
        }

        var isRed: Bool { self == .hearts || self == .diamonds }
    }

    enum Rank: Int, CaseIterable {
        case two = 2, three, four, five, six, seven, eight, nine, ten, jack, queen, king, ace

        var display: String {
            switch self {
            case .jack: return "J"
            case .queen: return "Q"
            case .king: return "K"
            case .ace: return "A"
            default: return String(rawValue)
            }
        }
    }

    let rank: Rank
    let suit: Suit
    var id: Self { self }
}

struct PokerDeck {
    static let standardCards = PokerCard.Suit.allCases.flatMap { suit in
        PokerCard.Rank.allCases.map { PokerCard(rank: $0, suit: suit) }
    }

    private var cards: [PokerCard]

    init() {
        var random = SystemRandomNumberGenerator()
        self.init(shufflingWith: &random)
    }

    init(shufflingWith random: inout some RandomNumberGenerator) {
        cards = Self.standardCards.shuffled(using: &random)
    }

    /// The prefix is dealt in order, with the rest of the deck following it.
    init(dealingFirst prefix: [PokerCard]) {
        let selected = Set(prefix)
        precondition(selected.count == prefix.count)
        cards = Array((prefix + Self.standardCards.filter { !selected.contains($0) }).reversed())
    }

    mutating func deal() -> PokerCard? { cards.popLast() }
}

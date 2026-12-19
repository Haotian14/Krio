// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct PokerHandRankingsPopover: View {
    let strings: TexasHoldemStrings

    private static let examples: [(HandCategory, [PokerCard])] = [
        (.royalFlush, [.init(rank: .ace, suit: .spades), .init(rank: .king, suit: .spades),
                       .init(rank: .queen, suit: .spades), .init(rank: .jack, suit: .spades),
                       .init(rank: .ten, suit: .spades)]),
        (.straightFlush, [.init(rank: .nine, suit: .hearts), .init(rank: .eight, suit: .hearts),
                          .init(rank: .seven, suit: .hearts), .init(rank: .six, suit: .hearts),
                          .init(rank: .five, suit: .hearts)]),
        (.fourOfAKind, [.init(rank: .ace, suit: .spades), .init(rank: .ace, suit: .hearts),
                       .init(rank: .ace, suit: .diamonds), .init(rank: .ace, suit: .clubs),
                       .init(rank: .queen, suit: .spades)]),
        (.fullHouse, [.init(rank: .king, suit: .spades), .init(rank: .king, suit: .hearts),
                      .init(rank: .king, suit: .clubs), .init(rank: .ten, suit: .diamonds),
                      .init(rank: .ten, suit: .clubs)]),
        (.flush, [.init(rank: .ace, suit: .diamonds), .init(rank: .jack, suit: .diamonds),
                  .init(rank: .eight, suit: .diamonds), .init(rank: .five, suit: .diamonds),
                  .init(rank: .three, suit: .diamonds)]),
        (.straight, [.init(rank: .queen, suit: .clubs), .init(rank: .jack, suit: .hearts),
                     .init(rank: .ten, suit: .spades), .init(rank: .nine, suit: .diamonds),
                     .init(rank: .eight, suit: .clubs)]),
        (.threeOfAKind, [.init(rank: .queen, suit: .clubs), .init(rank: .queen, suit: .diamonds),
                         .init(rank: .queen, suit: .spades), .init(rank: .ten, suit: .hearts),
                         .init(rank: .seven, suit: .clubs)]),
        (.twoPair, [.init(rank: .jack, suit: .diamonds), .init(rank: .jack, suit: .clubs),
                    .init(rank: .four, suit: .spades), .init(rank: .four, suit: .hearts),
                    .init(rank: .nine, suit: .clubs)]),
        (.pair, [.init(rank: .ten, suit: .spades), .init(rank: .ten, suit: .diamonds),
                 .init(rank: .king, suit: .hearts), .init(rank: .eight, suit: .clubs),
                 .init(rank: .two, suit: .spades)]),
        (.highCard, [.init(rank: .ace, suit: .clubs), .init(rank: .jack, suit: .hearts),
                     .init(rank: .eight, suit: .spades), .init(rank: .four, suit: .diamonds),
                     .init(rank: .two, suit: .hearts)])
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(strings.rankings, systemImage: "suit.spade.fill")
                .font(.system(size: 21, weight: .semibold, design: .serif))
                .foregroundStyle(PokerPalette.gold)
                .padding(.bottom, 2)
                .accessibilityAddTraits(.isHeader)
            ForEach(Self.examples, id: \.0) { category, cards in
                HStack {
                    Text(strings.handName(category))
                        .font(.system(size: 12, weight: category == .royalFlush ? .bold : .medium))
                        .foregroundStyle(PokerPalette.ivory)
                    Spacer(minLength: 14)
                    HStack(spacing: 4) {
                        ForEach(cards) { card in
                            PokerCardView(card: card, size: .mini, scale: 0.73, faceDownLabel: strings.faceDown)
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(width: 308)
        .background(PokerPalette.color(0x10201C))
    }
}

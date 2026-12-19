// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

enum TexasHoldemEngineTests {
    static func run(_ suite: TestSuite) {
        evaluateHands(suite)
        dealAndBet(suite)
        shortAllIns(suite)
        sidePotsAndRebuy(suite)
        splitPot(suite)
        simulate(suite)
    }

    private static func cards(_ notation: String) -> [PokerCard] {
        let ranks = "23456789TJQKA"
        let suits = "shdc"
        return notation.split(separator: " ").map { token in
            let rank = ranks.distance(from: ranks.startIndex, to: ranks.firstIndex(of: token.first!)!) + 2
            let suit = suits.distance(from: suits.startIndex, to: suits.firstIndex(of: token.last!)!)
            return PokerCard(rank: PokerCard.Rank(rawValue: rank)!, suit: PokerCard.Suit.allCases[suit])
        }
    }

    private static func evaluateHands(_ suite: TestSuite) {
        let examples = [
            "As Kd 9h 5c 2s", "As Ad 9h 5c 2s", "As Ad 9h 9c 2s", "As Ad Ah 5c 2s",
            "As 2d 3h 4c 5s", "As Ks 9s 5s 2s", "As Ad Ah 5c 5s", "As Ad Ah Ac 2s",
            "9s 8s 7s 6s 5s", "As Ks Qs Js Ts",
        ]
        let evaluations = examples.compactMap { PokerHandEvaluator.evaluate(cards($0)) }
        suite.expect(evaluations.map(\.category) == HandCategory.allCases, "all ten hand categories rank in order")
        suite.expect(evaluations.sorted() == evaluations, "category ordering takes precedence over kickers")
        suite.expect(evaluations[4].tiebreakers == [5], "the ace plays low in a wheel")
        let higherStraight = PokerHandEvaluator.evaluate(cards("2c 3s 4h 5h 6d"))!
        suite.expect(higherStraight > evaluations[4], "a six-high straight beats a wheel")
        let versusKicker = PokerHandEvaluator.evaluate(cards("Ac Ah Th 5c 2s"))!
        let equalPair = PokerHandEvaluator.evaluate(cards("Ac Ah 9c 5s 2d"))!
        suite.expect(versusKicker > evaluations[1] && equalPair == evaluations[1],
                     "kickers decide equal pairs and suits have no ranking")
        let sixCards = PokerHandEvaluator.evaluate(cards("9s 8s 7s 6s As 5s"))
        suite.expect(sixCards?.category == .straightFlush && sixCards?.bestFive.count == 5,
                     "six cards consider every possible omission")
        let sevenCards = PokerHandEvaluator.evaluate(cards("As Ad Ah Qs Qd Qh Tc"))
        suite.expect(sevenCards?.category == .fullHouse && sevenCards?.tiebreakers == [14, 12],
                     "two trips yield the higher full house")
        suite.expect(PokerHandEvaluator.evaluate(cards("As Ad Ah Qs Qd Qh Tc Tc")) == nil
                     && PokerHandEvaluator.evaluate(cards("As Ad Ah Qs")) == nil
                     && PokerHandEvaluator.evaluate(cards("As As Ah Qs Qd")) == nil,
                     "wrong counts and duplicate cards are rejected")
        suite.expect(evaluations[2].localizedName(language: .zhHans) == "两对"
                     && evaluations[2].localizedName(language: .zhTW) == "兩對"
                     && evaluations[2].localizedName(language: .fr) == "Two Pair",
                     "hand names use simplified and traditional Chinese or English fallback")
    }

    private static func dealAndBet(_ suite: TestSuite) {
        var deck = PokerDeck()
        let fullDeck = (0..<52).compactMap { _ in deck.deal() }
        suite.expect(Set(fullDeck).count == 52 && deck.deal() == nil, "the shuffled deck has 52 unique cards")
        var game = TexasHoldemEngine()
        game.startHand()
        suite.expect(game.seats.map(\.position) == PokerPosition.allCases && game.activeSeat == 3,
                     "first hand posts the blinds clockwise and starts UTG")
        suite.expect(game.seats.map(\.stack) == [4_000, 3_980, 3_960, 4_000, 4_000, 4_000] && game.pot == 60,
                     "twenty and forty are posted from the right stacks")
        suite.expect(Set(game.seats.flatMap(\.holeCards)).count == 12, "every seat receives two different cards")
        let legal = game.legalActions(for: 3)
        suite.expect(legal?.callAmount == 40 && legal?.minRaiseTo == 80 && legal?.maxRaiseTo == 4_000
                     && legal?.canRaise == true && legal?.canFold == true && legal?.canCheck == false,
                     "opening action exposes the full legal range")
        suite.expect(!game.act(.check, seat: 3) && !game.act(.raise(to: 79), seat: 3)
                     && !game.act(.raise(to: 4_001), seat: 3) && !game.act(.call, seat: 4)
                     && !game.startHand() && game.pot == 60, "invalid actions leave the hand untouched")

        for id in [3, 4, 5] { game.act(.fold, seat: id) }
        game.act(.call, seat: 0)
        game.act(.fold, seat: 1)
        suite.expect(game.activeSeat == 2 && game.legalActions(for: 2)?.canCheck == true,
                     "the big blind may check after a limp")
        game.act(.check, seat: 2)
        for (street, count) in [(PokerStreet.flop, 3), (.turn, 4), (.river, 5)] {
            suite.expect(game.street == street && game.board.count == count && game.activeSeat == 2,
                         "each board street starts on the first live seat left of the button")
            game.act(.check, seat: 2)
            game.act(.check, seat: 0)
        }
        suite.expect(game.result?.pots.count == 1 && game.result?.amount == 100,
                     "the folded small blind is included in one pot")
        suite.expect(Set(game.board + game.seats.flatMap(\.holeCards)).count == 17, "board and hole cards never overlap")

        game.startHand()
        suite.expect(game.handNumber == 2 && game.button == 1 && game.seats[0].position == .cutoff
                     && game.activeSeat == 4, "button and action advance together")
        let startingPot = game.pot
        for _ in 0..<5 {
            if let id = game.activeSeat { game.act(.fold, seat: id) }
        }
        suite.expect(game.board.isEmpty && game.result?.winners.first?.seat == 3
                     && game.result?.winners.first?.hand == nil && game.result?.amount == startingPot - 20,
                     "uncontested hands end without a board and refund the uncalled portion")
    }

    private static func shortAllIns(_ suite: TestSuite) {
        var game = TexasHoldemEngine(stacks: [400, 400, 400, 400, 130, 160])
        game.startHand()
        game.act(.raise(to: 100), seat: 3)
        suite.expect(game.legalActions(for: 4)?.minRaiseTo == 130, "a short stack can only raise all-in")
        suite.expect(!game.act(.raise(to: 129), seat: 4) && game.act(.raise(to: 130), seat: 4),
                     "an undersized raise is legal only for the whole stack")
        game.act(.raise(to: 160), seat: 5)
        game.act(.call, seat: 0)
        game.act(.fold, seat: 1)
        game.act(.fold, seat: 2)
        suite.expect(game.legalActions(for: 3)?.canRaise == true
                     && game.legalActions(for: 3)?.minRaiseTo == 220,
                     "two short all-ins cumulatively reopen a full raise")

        var single = TexasHoldemEngine(stacks: [400, 400, 400, 400, 130, 400])
        single.startHand()
        single.act(.raise(to: 100), seat: 3)
        single.act(.raise(to: 130), seat: 4)
        single.act(.call, seat: 5)
        for id in [0, 1, 2] { single.act(.fold, seat: id) }
        suite.expect(single.legalActions(for: 3)?.callAmount == 30
                     && single.legalActions(for: 3)?.canRaise == false
                     && !single.act(.raise(to: 190), seat: 3), "one short all-in doesn't reopen the action")
        single.act(.call, seat: 3)
        suite.expect(single.street == .flop && single.legalActions(for: 3)?.minRaiseTo == 40,
                     "raise restrictions reset on the next street")

        var shortBlind = TexasHoldemEngine(stacks: [400, 400, 10, 400, 400, 400])
        shortBlind.startHand()
        suite.expect(shortBlind.legalActions(for: 3)?.callAmount == 40,
                     "a short big blind does not lower the bring-in")
        for id in [3, 4, 5, 0] { shortBlind.act(.fold, seat: id) }
        suite.expect(shortBlind.result?.amount == 20 && shortBlind.board.count == 5,
                     "the last player with chips runs out the board when the short blind is already covered")
    }

    private static func fixture(_ holes: String, board: String) -> PokerDeck {
        let reserved = cards(holes) + cards(board)
        let burns = PokerDeck.standardCards.filter { !reserved.contains($0) }.prefix(3)
        let community = cards(board)
        return PokerDeck(dealingFirst: cards(holes) + [burns[0]] + Array(community.prefix(3))
                         + [burns[1], community[3], burns[2], community[4]])
    }

    private static func sidePotsAndRebuy(_ suite: TestSuite) {
        var game = TexasHoldemEngine(stacks: [100, 200, 400, 800, 4_000, 4_000])
        let deck = fixture("Ks Qs Js 8s 7s As Kh Qh Jh 8h 7h Ah", board: "2s 4c 6d 9c Td")
        game.startHand(deck: deck)
        suite.expect(game.act(.raise(to: 800), seat: 3), "a full-stack raise is legal")
        for id in [4, 5] { game.act(.fold, seat: id) }
        for id in [0, 1, 2] { game.act(.call, seat: id) }
        let result = game.result
        suite.expect(game.street == .showdown && game.board.count == 5 && game.activeSeat == nil,
                     "one player with chips and three all-ins run directly to showdown")
        suite.expect(result?.pots.map(\.amount) == [400, 300, 400]
                     && result?.pots.map(\.winners) == [[0], [1], [2]],
                     "main and side pots have separate eligible winners")
        suite.expect(game.seats.map(\.stack) == [400, 300, 400, 400, 4_000, 4_000]
                     && result?.heroProfit == 300 && result?.bestCards.contains(cards("As")[0]) == true,
                     "side-pot awards, the uncalled refund and winning-card highlights are recorded")
        suite.expect(game.pot == 0 && !game.rebuyHero(), "settlement clears all commitments and a funded Hero cannot rebuy")

        var bust = TexasHoldemEngine(stacks: [40, 40, 40, 4_000, 4_000, 4_000])
        bust.startHand(deck: fixture("As Ks Js 8s 7s Qs Ah Kh Jh 8h 7h Qh", board: "2s 4c 6d 9c Td"))
        for id in [3, 4, 5] { bust.act(.fold, seat: id) }
        bust.act(.call, seat: 0)
        bust.act(.call, seat: 1)
        suite.expect(bust.heroStack == 0 && bust.sessionProfit == -40 && !bust.startHand(),
                     "a busted Hero must replenish the stack before continuing")
        suite.expect(bust.rebuyHero() && bust.heroStack == 4_000 && bust.sessionProfit == -40,
                     "Hero rebuy does not increase session profit")
        bust.startHand()
        suite.expect(bust.aiRebuys == 4_000 && bust.seats[2].stack == 3_980,
                     "the busted AI replenishes before posting the next blind")
    }

    private static func splitPot(_ suite: TestSuite) {
        var game = TexasHoldemEngine(stacks: [41, 41, 41, 4_000, 4_000, 4_000])
        game.startHand(deck: fixture("As 9s 6s 8s 7s Ah 5h 9h 6h 8h 7h 5d", board: "Kc Qd Js Th 2c"))
        for id in [3, 4, 5] { game.act(.fold, seat: id) }
        game.act(.raise(to: 41), seat: 0)
        game.act(.call, seat: 1)
        game.act(.call, seat: 2)
        suite.expect(game.result?.winners.map(\.seat) == [1, 0]
                     && game.result?.winners.map(\.amount) == [62, 61]
                     && game.result?.amount == 123,
                     "ties split the pot and the odd chip goes to the first winner left of the button")
        suite.expect(game.result?.winners.map { $0.hand?.category } == [.straight, .straight],
                     "each tied winner records a winning five-card hand")
    }

    private static func simulate(_ suite: TestSuite) {
        struct Seed: RandomNumberGenerator {
            var state: UInt64 = 42
            mutating func next() -> UInt64 {
                state = 2_862_933_555_777_941_757 &* state &+ 3_037_000_493
                return state
            }
        }
        var seen: Set<PokerPersona> = []
        var random = Seed()
        var game = TexasHoldemEngine()
        for hand in 1...120 {
            if game.heroStack == 0 { game.rebuyHero() }
            suite.expect(game.startHand(deck: PokerDeck(shufflingWith: &random)), "simulation starts hand \(hand)")
            seen.formUnion(game.seats.compactMap(\.persona))
            let total = TexasHoldemEngine.buyIn * 5 + game.heroBuyIns + game.aiRebuys
            var turns = 0
            while let id = game.activeSeat, turns < 300 {
                let legal = game.legalActions(for: id)!
                let roll = Int.random(in: 0..<10, using: &random)
                let action: PokerAction
                if legal.canRaise && roll == 0 { action = .raise(to: legal.maxRaiseTo) }
                else if legal.canRaise && roll == 1 { action = .raise(to: legal.minRaiseTo) }
                else { action = PokerAI.action(in: game, seat: id, using: &random)! }
                suite.expect(game.act(action, seat: id), "every simulated move obeys its legal actions")
                suite.expect(game.seats.reduce(game.pot) { $0 + $1.stack } == total
                             && game.seats.allSatisfy { $0.stack >= 0 },
                             "chips stay conserved after every action including settlement")
                turns += 1
            }
            suite.expect(game.result != nil && turns < 300 && game.handNumber == hand,
                         "hand \(hand) settles without stalling")
        }
        suite.expect(seen == Set(PokerPersona.allCases), "all six personas reach the five opponent seats")
    }
}

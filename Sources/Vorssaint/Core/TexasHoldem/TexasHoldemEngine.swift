// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

enum PokerStreet {
    case preflop, flop, turn, river, showdown
}

enum PokerPosition: String, CaseIterable {
    case button = "BTN", smallBlind = "SB", bigBlind = "BB", underTheGun = "UTG",
         hijack = "HJ", cutoff = "CO"
}

enum PokerAction: Equatable {
    case fold, check, call, raise(to: Int)
}

enum PokerActionRecord: Equatable {
    case fold, check, call(Int), bet(Int), raise(Int)
}

struct PokerSeat: Identifiable {
    let id: Int
    var persona: PokerPersona?
    var stack: Int
    var holeCards: [PokerCard] = []
    var position: PokerPosition = .button
    var streetBet = 0
    var committed = 0
    var isFolded = false
    var lastAction: PokerActionRecord?

    var isAllIn: Bool { stack == 0 && !isFolded }
}

struct LegalActions {
    let canFold: Bool
    let canCheck: Bool
    let callAmount: Int
    let minRaiseTo: Int
    let maxRaiseTo: Int
    let canRaise: Bool

    func clampedRaise(_ amount: Int) -> Int {
        min(maxRaiseTo, max(minRaiseTo, amount))
    }
}

struct HandResult {
    struct Winner: Identifiable {
        let seat: Int
        let amount: Int
        let hand: EvaluatedHand?
        var id: Int { seat }
    }

    struct Pot {
        let amount: Int
        let winners: [Int]
    }

    let winners: [Winner]
    let pots: [Pot]
    let heroProfit: Int
    var amount: Int { pots.reduce(0) { $0 + $1.amount } }
    var bestCards: Set<PokerCard> { Set(winners.flatMap { $0.hand?.bestFive ?? [] }) }
}

struct TexasHoldemEngine {
    static let hero = 0
    static let seatCount = 6
    static let buyIn = 4_000
    static let smallBlind = 20
    static let bigBlind = 40

    private(set) var seats: [PokerSeat]
    private(set) var button = 0
    private(set) var street: PokerStreet = .showdown
    private(set) var board: [PokerCard] = []
    private(set) var activeSeat: Int?
    private(set) var handNumber = 0
    private(set) var result: HandResult?
    private(set) var currentBet = 0
    private(set) var heroBuyIns: Int
    private(set) var aiRebuys = 0

    private var deck: PokerDeck?
    private var awaitingAction: Set<Int> = []
    // The bet level at each player's last decision. Short all-ins can add up
    // to a full raise for one player while leaving another unable to reraise.
    private var actedAt: [Int: Int] = [:]
    private var lastFullRaise = Self.bigBlind
    private var heroStartingStack: Int

    init(stacks: [Int] = Array(repeating: Self.buyIn, count: Self.seatCount)) {
        precondition(stacks.count == Self.seatCount && stacks.allSatisfy { $0 >= 0 })
        seats = stacks.enumerated().map { PokerSeat(id: $0.offset, stack: $0.element) }
        heroBuyIns = stacks[Self.hero]
        heroStartingStack = heroBuyIns
    }

    var pot: Int { seats.reduce(0) { $0 + $1.committed } }
    var heroStack: Int { seats[Self.hero].stack }
    var sessionProfit: Int { heroStack + seats[Self.hero].committed - heroBuyIns }

    @discardableResult
    mutating func startHand(deck: PokerDeck = PokerDeck()) -> Bool {
        guard activeSeat == nil, heroStack > 0 else { return false }
        self.deck = deck
        if handNumber > 0 { button = (button + 1) % Self.seatCount }
        handNumber += 1
        street = .preflop
        board = []
        result = nil
        heroStartingStack = heroStack

        // Five of the six personas sit each hand. Rotate the omitted persona
        // while keeping the remaining players and their stacks in place.
        let personaSeat = 1 + (handNumber - 1) % (Self.seatCount - 1)
        let seated = Set(seats.compactMap(\.persona))
        for id in seats.indices {
            let stack = seats[id].stack
            var persona = seats[id].persona
            if id != Self.hero {
                if stack == 0 { aiRebuys += Self.buyIn }
                if handNumber == 1 {
                    persona = PokerPersona.allCases[id - 1]
                } else if id == personaSeat {
                    persona = PokerPersona.allCases.first { !seated.contains($0) }
                }
            }
            seats[id] = PokerSeat(id: id, persona: persona,
                                 stack: stack == 0 ? Self.buyIn : stack)
            seats[id].position = PokerPosition.allCases[(id - button + Self.seatCount) % Self.seatCount]
        }

        for _ in 0..<2 {
            for id in clockwise(after: button) { seats[id].holeCards.append(draw()) }
        }
        let small = (button + 1) % Self.seatCount
        let big = (button + 2) % Self.seatCount
        commit(min(Self.smallBlind, seats[small].stack), from: small)
        commit(min(Self.bigBlind, seats[big].stack), from: big)
        currentBet = Self.bigBlind
        lastFullRaise = Self.bigBlind
        actedAt.removeAll()
        awaitingAction = Set(seats.indices.filter(canAct))
        advance(after: big)
        return true
    }

    @discardableResult
    mutating func rebuyHero() -> Bool {
        guard activeSeat == nil, heroStack == 0 else { return false }
        seats[Self.hero].stack = Self.buyIn
        heroBuyIns += Self.buyIn
        return true
    }

    func legalActions(for id: Int) -> LegalActions? {
        guard id == activeSeat else { return nil }
        let seat = seats[id]
        let call = min(seat.stack, currentBet - seat.streetBet)
        let maxRaise = seat.streetBet + seat.stack
        let reopened = actedAt[id].map { currentBet - $0 >= lastFullRaise } ?? true
        return LegalActions(
            canFold: true, canCheck: call == 0, callAmount: call,
            minRaiseTo: min(maxRaise, currentBet + lastFullRaise), maxRaiseTo: maxRaise,
            canRaise: maxRaise > currentBet && reopened
                && seats.indices.contains { $0 != id && canAct($0) }
        )
    }

    @discardableResult
    mutating func act(_ action: PokerAction, seat id: Int) -> Bool {
        guard let legal = legalActions(for: id) else { return false }
        switch action {
        case .fold where legal.canFold:
            seats[id].isFolded = true
            seats[id].lastAction = .fold
        case .check where legal.canCheck:
            seats[id].lastAction = .check
        case .call where legal.callAmount > 0:
            commit(legal.callAmount, from: id)
            seats[id].lastAction = .call(legal.callAmount)
        case .raise(let target) where legal.canRaise && target == legal.clampedRaise(target):
            let increase = target - currentBet
            commit(target - seats[id].streetBet, from: id)
            seats[id].lastAction = currentBet == 0 ? .bet(target) : .raise(target)
            currentBet = target
            if increase >= lastFullRaise { lastFullRaise = increase }
            awaitingAction.formUnion(seats.indices.filter { canAct($0) && seats[$0].streetBet < target })
        default:
            return false
        }
        awaitingAction.remove(id)
        actedAt[id] = currentBet
        advance(after: id)
        return true
    }

    private func canAct(_ id: Int) -> Bool { !seats[id].isFolded && seats[id].stack > 0 }

    private func clockwise(after id: Int) -> [Int] {
        (1...Self.seatCount).map { (id + $0) % Self.seatCount }
    }

    private mutating func commit(_ amount: Int, from id: Int) {
        seats[id].stack -= amount
        seats[id].streetBet += amount
        seats[id].committed += amount
    }

    private mutating func draw() -> PokerCard {
        guard let card = deck?.deal() else { preconditionFailure("Poker deck exhausted") }
        return card
    }

    private mutating func advance(after id: Int) {
        let remaining = seats.indices.filter { !seats[$0].isFolded }
        guard remaining.count > 1 else {
            settle()
            return
        }
        let actionable = remaining.filter(canAct)
        if actionable.count < 2 {
            if let only = actionable.first {
                // A short big blind can't leave a nominal bring-in to call
                // when only one player still has chips to wager.
                currentBet = seats.map(\.streetBet).max() ?? 0
                if seats[only].streetBet < currentBet {
                    activeSeat = only
                    return
                }
            }
            while board.count < 5 { dealNextStreet() }
            settle()
        } else if let next = clockwise(after: id).first(where: { awaitingAction.contains($0) && canAct($0) }) {
            activeSeat = next
        } else if street == .river {
            settle()
        } else {
            dealNextStreet()
            currentBet = 0
            lastFullRaise = Self.bigBlind
            actedAt.removeAll()
            for index in seats.indices {
                seats[index].streetBet = 0
                if canAct(index) { seats[index].lastAction = nil }
            }
            awaitingAction = Set(actionable)
            activeSeat = clockwise(after: button).first(where: awaitingAction.contains)
        }
    }

    private mutating func dealNextStreet() {
        _ = draw() // Burn before each community-card street.
        if board.isEmpty {
            for _ in 0..<3 { board.append(draw()) }
            street = .flop
        } else {
            board.append(draw())
            street = board.count == 4 ? .turn : .river
        }
    }

    private mutating func settle() {
        let contenders = clockwise(after: button).filter { !seats[$0].isFolded }
        var hands: [Int: EvaluatedHand] = [:]
        if contenders.count > 1 {
            for id in contenders { hands[id] = PokerHandEvaluator.evaluate(board + seats[id].holeCards) }
        }

        // Contribution levels define pots. Folded chips still fund the pot
        // and each pot is contested only by players who paid into that tier.
        let levels = Set(seats.map(\.committed)).filter { $0 > 0 }.sorted()
        var previous = 0
        var tiers: [(amount: Int, eligible: [Int])] = []
        for level in levels {
            let contributors = seats.indices.filter { seats[$0].committed >= level }
            let amount = (level - previous) * contributors.count
            previous = level
            if contributors.count == 1 {
                seats[contributors[0]].stack += amount // Uncalled bet.
                continue
            }
            let eligible = contenders.filter { seats[$0].committed >= level }
            if let last = tiers.indices.last, tiers[last].eligible == eligible {
                // Folded contributions don't create separate pots or odd chips.
                tiers[last].amount += amount
            } else {
                tiers.append((amount, eligible))
            }
        }

        var pots: [HandResult.Pot] = []
        var payouts: [Int: Int] = [:]
        for (amount, eligible) in tiers {
            let best = eligible.compactMap { hands[$0] }.max()
            let winners = eligible.filter { hands[$0] == best }
            for (index, id) in winners.enumerated() {
                // Odd chips go to the first tied winner left of the button.
                let share = amount / winners.count + (index < amount % winners.count ? 1 : 0)
                payouts[id, default: 0] += share
                seats[id].stack += share
            }
            pots.append(.init(amount: amount, winners: winners))
        }

        let winners = contenders.compactMap { id in
            payouts[id].map { HandResult.Winner(seat: id, amount: $0, hand: hands[id]) }
        }
        result = HandResult(winners: winners, pots: pots, heroProfit: heroStack - heroStartingStack)
        for index in seats.indices {
            seats[index].committed = 0
            seats[index].streetBet = 0
        }
        currentBet = 0
        activeSeat = nil
        street = .showdown
    }
}

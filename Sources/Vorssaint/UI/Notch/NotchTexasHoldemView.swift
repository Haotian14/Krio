// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Native Dynamic Island Texas Hold'em table: matches the island's pure-black /
/// liquid-glass aesthetic with 4-color cards, fluid spring dealing, winning gold
/// shimmer, showdown contender expansion, rolling chip digits, and inline sizing.
struct NotchTexasHoldemView: View {
    @ObservedObject var service: NotchService
    let size: CGSize

    @ObservedObject private var poker = TexasHoldemService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.notchBand) private var band
    @State private var hoveredCard: Int?
    @State private var showCompactSizing = false
    @State private var lastHandCategoryRaw = -1
    @State private var handPopActive = false
    @State private var winShimmerPhase: CGFloat = -1.2

    private var engine: TexasHoldemEngine { poker.engine }
    private var strings: TexasHoldemStrings { FeatureStrings.texasHoldem(l10n.language) }
    private var spring: Animation? { reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.80) }
    private var isCompactHeight: Bool { size.height < 285 }
    private var showInlineSizing: Bool { !isCompactHeight || showCompactSizing }

    private var boardCardScale: CGFloat {
        let byWidth = (size.width - 56) / (5 * PokerCardView.Size.board.width + 24)
        let byHeight = isCompactHeight ? 0.62 : min(0.84, max(0.64, (size.height - 196) / 136))
        return min(0.84, max(0.54, min(byWidth, byHeight)))
    }
    private var heroCardScale: CGFloat {
        min(0.78, max(0.54, boardCardScale * 0.90))
    }

    var body: some View {
        let best = engine.result?.bestCards ?? []
        let heroTurn = engine.activeSeat == TexasHoldemEngine.hero
        VStack(spacing: isCompactHeight ? 5 : 7) {
            opponentsStrip(best: best)
            feltArena(best: best, heroTurn: heroTurn)
            heroAndDock(best: best, heroTurn: heroTurn)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
        .animation(spring, value: engine.board)
        .animation(spring, value: engine.street)
        .animation(spring, value: engine.activeSeat)
        .animation(spring, value: engine.result?.amount)
        .onAppear {
            poker.setIslandVisible(true)
        }
        .onDisappear {
            poker.setIslandVisible(false)
            showCompactSizing = false
            hoveredCard = nil
        }
        .onChange(of: engine.handNumber) { _, _ in
            hoveredCard = nil
            showCompactSizing = false
            lastHandCategoryRaw = -1
            handPopActive = false
            winShimmerPhase = -1.2
        }
        .onChange(of: engine.activeSeat) { _, seat in
            if seat != TexasHoldemEngine.hero {
                withAnimation(spring) { showCompactSizing = false }
            }
        }
        .onChange(of: heroHandCategoryRaw) { _, newValue in
            guard newValue > lastHandCategoryRaw, newValue >= HandCategory.pair.rawValue else {
                lastHandCategoryRaw = newValue
                return
            }
            lastHandCategoryRaw = newValue
            guard !reduceMotion else { return }
            withAnimation(.spring(response: 0.24, dampingFraction: 0.55)) { handPopActive = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
                withAnimation(.easeOut(duration: 0.24)) { handPopActive = false }
            }
        }
        .onChange(of: engine.result != nil) { _, settled in
            guard settled, !reduceMotion else {
                winShimmerPhase = -1.2
                return
            }
            winShimmerPhase = -1.2
            withAnimation(.easeInOut(duration: 1.0).delay(0.18)) {
                winShimmerPhase = 1.4
            }
        }
        .notchBand(leading: {
            bandLeading
        }, trailing: {
            bandTrailing
        })
    }

    // MARK: - Top Island Band

    private var bandLeading: some View {
        let potTotal = engine.result?.amount ?? engine.pot
        return HStack(spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "suit.spade.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PokerPalette.emerald)
                Text(strings.chips(potTotal))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(potTotal)))
                    .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: potTotal)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.white.opacity(0.09), in: Capsule())

            if !band.besideCamera {
                Text(strings.streetName(engine.street))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .fixedSize()
    }

    private var bandTrailing: some View {
        let profit = engine.sessionProfit
        let value = (profit < 0 ? "−" : profit > 0 ? "+" : "") + strings.chips(abs(profit))
        let color: Color = profit < 0 ? .red.opacity(0.92) : (profit > 0 ? .green.opacity(0.92) : .white.opacity(0.62))
        return HStack(spacing: 4) {
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(profit)))
                .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: profit)
                .padding(.horizontal, 6)
                .padding(.vertical, 3.5)
                .background(color.opacity(profit == 0 ? 0.08 : 0.14), in: Capsule())

            NotchIconButton(symbol: "arrow.counterclockwise", title: strings.newTable) {
                poker.newTable()
            }
            NotchIconButton(symbol: "arrow.up.left.and.arrow.down.right", title: strings.title) {
                service.collapse()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    poker.show(allowsIsland: false)
                }
            }
        }
        .fixedSize()
    }

    // MARK: - 5 AI Opponents Strip (Dynamic Showdown Expansion)

    private func opponentsStrip(best: Set<PokerCard>) -> some View {
        let opponents = engine.seats.filter { $0.id != TexasHoldemEngine.hero }
        let isShowdown = engine.result != nil && !best.isEmpty
        return HStack(spacing: 5) {
            ForEach(opponents) { seat in
                let reveal = isShowdown && !seat.isFolded
                let collapsedForShowdown = isShowdown && seat.isFolded
                NotchPokerOpponentPod(
                    seat: seat,
                    strings: strings,
                    isActive: seat.id == engine.activeSeat,
                    isWinner: engine.result?.winners.contains { $0.seat == seat.id } == true,
                    revealCards: reveal,
                    collapsedForShowdown: collapsedForShowdown,
                    bestCards: best,
                    compact: isCompactHeight
                )
            }
        }
    }

    // MARK: - Center Felt Arena

    private func feltArena(best: Set<PokerCard>, heroTurn: Bool) -> some View {
        let isWin = engine.result?.winners.contains { $0.seat == TexasHoldemEngine.hero } == true
        let glowColor: Color = isWin
            ? PokerPalette.gold.opacity(0.26)
            : (heroTurn ? PokerPalette.emerald.opacity(0.24) : Color(red: 0.08, green: 0.36, blue: 0.25).opacity(0.26))
        let rimColor: Color = isWin
            ? PokerPalette.gold.opacity(0.50)
            : (heroTurn ? PokerPalette.emerald.opacity(0.35) : .white.opacity(0.11))

        return ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.07, green: 0.29, blue: 0.21).opacity(0.58),
                            Color(red: 0.03, green: 0.12, blue: 0.09).opacity(0.70),
                            Color.black.opacity(0.45)
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: max(size.width * 0.52, 180)
                    )
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            RadialGradient(
                                colors: [glowColor, .clear],
                                center: .center,
                                startRadius: 4,
                                endRadius: max(size.width * 0.42, 140)
                            )
                        )
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: heroTurn)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: isWin)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(rimColor, lineWidth: isWin ? 1.15 : 0.7)
                }

            VStack(spacing: isCompactHeight ? 5 : 7) {
                communityCardsRow(best: best)
                if let result = engine.result {
                    resultPill(result)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.86).combined(with: .opacity).combined(with: .offset(y: 4)),
                            removal: .opacity
                        ))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, isCompactHeight ? 6 : 9)
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: .infinity)
    }

    private func communityCardsRow(best: Set<PokerCard>) -> some View {
        let scale = boardCardScale
        return HStack(spacing: max(4, 6 * scale)) {
            ForEach(0..<5, id: \.self) { index in
                ZStack {
                    RoundedRectangle(cornerRadius: 8 * scale, style: .continuous)
                        .fill(.white.opacity(0.045))
                        .overlay {
                            RoundedRectangle(cornerRadius: 8 * scale, style: .continuous)
                                .strokeBorder(.white.opacity(0.10), style: StrokeStyle(lineWidth: 0.7, dash: [3, 3]))
                        }
                    Image(systemName: "suit.spade")
                        .font(.system(size: 12 * scale, weight: .light))
                        .foregroundStyle(.white.opacity(0.11))

                    if index < engine.board.count {
                        let card = engine.board[index]
                        let highlighted = best.contains(card)
                        let isFlop = index < 3
                        PokerCardView(
                            card: card,
                            size: .board,
                            scale: scale,
                            isHighlighted: highlighted,
                            isDimmed: !best.isEmpty && !highlighted,
                            fourColor: true,
                            shimmer: highlighted && engine.result != nil,
                            revealDelay: isFlop ? Double(index) * 0.08 : 0.04,
                            faceDownLabel: strings.faceDown
                        )
                        .offset(y: highlighted && !reduceMotion ? -4 : 0)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.82)
                                .combined(with: .opacity)
                                .combined(with: .offset(x: isFlop ? -14 : 0, y: isFlop ? -4 : -10)),
                            removal: .opacity
                        ))
                    }
                }
                .frame(width: PokerCardView.Size.board.width * scale,
                       height: PokerCardView.Size.board.height * scale)
            }
        }
    }

    private func resultPill(_ result: HandResult) -> some View {
        let summary = result.winners.map { winner in
            let name = playerName(winner.seat)
            let base = String(format: strings.winFormat, name, strings.chips(winner.amount))
            if let hand = winner.hand {
                return "\(base) · \(hand.localizedName(language: l10n.language))"
            }
            return base
        }.joined(separator: " · ")

        return HStack(spacing: 5) {
            Image(systemName: "sparkles")
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(PokerPalette.gold)
            Text(summary)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 4)
        .background(.black.opacity(0.70), in: Capsule())
        .overlay {
            if !reduceMotion {
                GeometryReader { proxy in
                    LinearGradient(
                        colors: [.clear, PokerPalette.gold.opacity(0.35), .white.opacity(0.38), .clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(width: 48)
                    .rotationEffect(.degrees(20))
                    .offset(x: winShimmerPhase * proxy.size.width)
                }
                .clipShape(Capsule())
                .allowsHitTesting(false)
            }
        }
        .overlay {
            Capsule().strokeBorder(PokerPalette.gold.opacity(0.55), lineWidth: 0.85)
        }
    }

    // MARK: - Hero Cards + Action Dock

    private func heroAndDock(best: Set<PokerCard>, heroTurn: Bool) -> some View {
        let hero = engine.seats[TexasHoldemEngine.hero]
        return VStack(spacing: 5) {
            if let legal = engine.legalActions(for: TexasHoldemEngine.hero), legal.canRaise, showInlineSizing {
                sizingStrip(legal)
                    .transition(.asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal: .opacity
                    ))
            }

            HStack(spacing: 10) {
                heroHoleCards(hero, best: best, heroTurn: heroTurn)

                VStack(alignment: .leading, spacing: 5) {
                    heroHeaderRow(hero, heroTurn: heroTurn)
                    dockControls
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func heroHoleCards(_ hero: PokerSeat, best: Set<PokerCard>, heroTurn: Bool) -> some View {
        let scale = heroCardScale
        return HStack(spacing: -6 * scale) {
            ForEach(Array(hero.holeCards.enumerated()), id: \.offset) { index, card in
                let highlighted = best.contains(card)
                PokerCardView(
                    card: card,
                    size: .hero,
                    scale: scale,
                    isHighlighted: highlighted,
                    isDimmed: hero.isFolded || (!best.isEmpty && !highlighted),
                    fourColor: true,
                    shimmer: highlighted && engine.result != nil,
                    revealDelay: Double(index) * 0.10,
                    faceDownLabel: strings.faceDown
                )
                .rotationEffect(.degrees(index == 0 ? -5 : 5))
                .offset(y: (hoveredCard == index || highlighted) && !reduceMotion ? -5 : 0)
                .scaleEffect(hoveredCard == index && !reduceMotion ? 1.05 : 1)
                .zIndex(hoveredCard == index ? 2 : Double(index))
                .onHover { over in
                    if over || hoveredCard == index {
                        withAnimation(spring) { hoveredCard = over ? index : nil }
                    }
                }
            }
        }
        .id(engine.handNumber)
        .padding(.horizontal, 4)
        .shadow(color: heroTurn ? PokerPalette.emerald.opacity(0.32) : .clear, radius: 10)
    }

    private func heroHeaderRow(_ hero: PokerSeat, heroTurn: Bool) -> some View {
        HStack(spacing: 6) {
            Text(strings.hero)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
            Text(hero.position.rawValue)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundStyle(PokerPalette.gold)
                .padding(.horizontal, 4.5)
                .padding(.vertical, 1.5)
                .background(PokerPalette.gold.opacity(0.14), in: RoundedRectangle(cornerRadius: 4))
            if hero.position == .button {
                Text("D")
                    .font(.system(size: 8, weight: .black, design: .serif))
                    .foregroundStyle(.black)
                    .frame(width: 14, height: 14)
                    .background(PokerPalette.gold, in: Circle())
            }
            Text(strings.chips(hero.stack))
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.75))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(hero.stack)))

            Spacer(minLength: 2)

            if hero.streetBet > 0 {
                Text(strings.chips(hero.streetBet))
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(PokerPalette.gold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(PokerPalette.gold.opacity(0.14), in: Capsule())
                    .transition(.scale.combined(with: .opacity))
            }

            if let hand = heroHand {
                Text(hand)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(handPopActive ? PokerPalette.gold : PokerPalette.emerald)
                    .lineLimit(1)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background((handPopActive ? PokerPalette.gold : PokerPalette.emerald).opacity(handPopActive ? 0.24 : 0.14),
                                in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(
                            (handPopActive ? PokerPalette.gold : PokerPalette.emerald).opacity(handPopActive ? 0.65 : 0),
                            lineWidth: 0.7
                        )
                    }
                    .scaleEffect(handPopActive ? 1.14 : 1)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
        }
    }

    @ViewBuilder
    private var dockControls: some View {
        if let legal = engine.legalActions(for: TexasHoldemEngine.hero) {
            HStack(spacing: 6) {
                dockButton(strings.fold, key: "F", tint: .red, prominent: false) {
                    poker.act(.fold)
                }
                .disabled(!legal.canFold)

                dockButton(
                    legal.canCheck ? strings.check : String(format: strings.callFormat, strings.chips(legal.callAmount)),
                    key: "C",
                    tint: .white,
                    prominent: false
                ) {
                    poker.act(legal.canCheck ? .check : .call)
                }

                if legal.canRaise {
                    let raiseLabel = poker.raiseTo == legal.maxRaiseTo
                        ? strings.allIn
                        : (engine.currentBet == 0
                           ? String(format: strings.betFormat, strings.chips(poker.raiseTo))
                           : String(format: strings.raiseFormat, strings.chips(poker.raiseTo)))
                    dockButton(raiseLabel, key: "R", tint: PokerPalette.emerald, prominent: true) {
                        poker.act(.raise(to: poker.raiseTo))
                    }

                    if isCompactHeight {
                        Button {
                            withAnimation(spring) { showCompactSizing.toggle() }
                        } label: {
                            Image(systemName: showCompactSizing ? "chevron.down" : "slider.horizontal.3")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(showCompactSizing ? PokerPalette.gold : .white.opacity(0.75))
                                .frame(width: 30, height: 30)
                                .modifier(NotchControlSurface(cornerRadius: 10, selected: showCompactSizing))
                        }
                        .buttonStyle(NotchButtonStyle(cornerRadius: 10))
                        .help(strings.betSize)
                    }
                }
            }
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
        } else if engine.result != nil {
            let bust = engine.heroStack == 0
            dockButton(
                bust ? String(format: strings.rebuyFormat, strings.chips(TexasHoldemEngine.buyIn)) : strings.nextHand,
                key: "↵",
                tint: PokerPalette.emerald,
                prominent: true
            ) {
                poker.nextHand()
            }
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        } else if let seat = engine.activeSeat {
            NotchPokerThinkingPill(text: String(format: strings.thinkingFormat, playerName(seat)))
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .modifier(NotchControlSurface(cornerRadius: 10, interactive: false))
                .transition(.opacity)
        }
    }

    private func dockButton(_ title: String, key: String, tint: Color, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Spacer(minLength: 0)
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(prominent ? Color.black : (tint == .white ? .white : tint.opacity(0.95)))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Spacer(minLength: 0)
                Text(key)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(prominent ? Color.black.opacity(0.55) : .white.opacity(0.45))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1.5)
                    .background((prominent ? Color.black : Color.white).opacity(0.11), in: RoundedRectangle(cornerRadius: 4))
            }
            .padding(.horizontal, 7)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        prominent
                            ? LinearGradient(colors: [PokerPalette.emerald, Color(red: 0.24, green: 0.72, blue: 0.56)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing)
                            : LinearGradient(colors: [tint.opacity(tint == .white ? 0.12 : 0.16),
                                                      tint.opacity(tint == .white ? 0.07 : 0.10)],
                                             startPoint: .top, endPoint: .bottom)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(prominent ? PokerPalette.emerald.opacity(0.55) : tint.opacity(0.22), lineWidth: 0.7)
            }
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: 10))
    }

    private func sizingStrip(_ legal: LegalActions) -> some View {
        let fractionBase = engine.pot + legal.callAmount
        let presets: [(String, Int)] = [
            (strings.minimum, legal.minRaiseTo),
            (strings.halfPot, engine.currentBet + fractionBase / 2),
            (strings.pot, engine.currentBet + fractionBase),
            (strings.allIn, legal.maxRaiseTo)
        ]
        return HStack(spacing: 5) {
            ForEach(presets.indices, id: \.self) { index in
                let target = legal.clampedRaise(presets[index].1)
                let selected = target == poker.raiseTo
                Button {
                    withAnimation(spring) { poker.setRaise(target) }
                } label: {
                    Text(presets[index].0)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(selected ? PokerPalette.gold : .white.opacity(0.72))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(selected ? PokerPalette.gold.opacity(0.18) : .white.opacity(0.07), in: Capsule())
                }
                .buttonStyle(NotchButtonStyle(cornerRadius: 8))
            }

            if legal.minRaiseTo < legal.maxRaiseTo {
                NotchPokerBetBar(
                    value: poker.raiseTo,
                    range: legal.minRaiseTo...legal.maxRaiseTo,
                    onChange: { poker.setRaise($0) }
                )
            } else {
                Spacer(minLength: 0)
            }

            Text(strings.chips(poker.raiseTo))
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(PokerPalette.gold)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(poker.raiseTo)))
                .frame(minWidth: 46, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .modifier(NotchControlSurface(cornerRadius: 11, interactive: false))
    }

    // MARK: - Helpers

    private var heroHandCategoryRaw: Int {
        let hero = engine.seats[TexasHoldemEngine.hero]
        guard !hero.isFolded else { return -1 }
        if let hand = PokerHandEvaluator.evaluate(hero.holeCards + engine.board) {
            return hand.category.rawValue
        }
        if hero.holeCards.count == 2, hero.holeCards[0].rank == hero.holeCards[1].rank {
            return HandCategory.pair.rawValue
        }
        return HandCategory.highCard.rawValue
    }

    private var heroHand: String? {
        let hero = engine.seats[TexasHoldemEngine.hero]
        guard !hero.isFolded else { return nil }
        if let hand = PokerHandEvaluator.evaluate(hero.holeCards + engine.board) {
            let name = hand.localizedName(language: l10n.language)
            if hand.category == .pair, let value = hand.tiebreakers.first,
               let rank = PokerCard.Rank(rawValue: value) {
                return "\(name) \(rank.display)"
            }
            return name
        }
        if hero.holeCards.count == 2, hero.holeCards[0].rank == hero.holeCards[1].rank {
            return "\(strings.handName(.pair)) \(hero.holeCards[0].rank.display)"
        }
        return nil
    }

    private func playerName(_ seat: Int) -> String {
        engine.seats[seat].persona.map(strings.personaName) ?? strings.hero
    }
}

// MARK: - Compact Opponent Pod (Semantic Colors + Showdown Auto-Zoom)

private struct NotchPokerOpponentPod: View {
    let seat: PokerSeat
    let strings: TexasHoldemStrings
    let isActive: Bool
    let isWinner: Bool
    let revealCards: Bool
    let collapsedForShowdown: Bool
    let bestCards: Set<PokerCard>
    let compact: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var accent: Color { PokerPalette.color(seat.persona?.themeColor ?? 0xE7C58F) }

    var body: some View {
        Group {
            if collapsedForShowdown {
                VStack(spacing: 3) {
                    Circle()
                        .fill(accent.opacity(0.65))
                        .frame(width: 6, height: 6)
                    Text(seat.persona.map(strings.personaName) ?? strings.hero)
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(strings.fold)
                        .font(.system(size: 7.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.35))
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 5)
                .frame(width: 46)
                .modifier(NotchControlSurface(cornerRadius: 10, selected: false, interactive: false))
                .opacity(0.40)
            } else {
                HStack(spacing: revealCards ? 6 : 0) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(accent)
                                .frame(width: 6, height: 6)
                            Text(seat.persona.map(strings.personaName) ?? strings.hero)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                            Spacer(minLength: 0)
                            if seat.position == .button {
                                Text("D")
                                    .font(.system(size: 7.5, weight: .black, design: .serif))
                                    .foregroundStyle(.black)
                                    .frame(width: 12, height: 12)
                                    .background(PokerPalette.gold, in: Circle())
                            } else {
                                Text(seat.position.rawValue)
                                    .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.48))
                            }
                        }

                        HStack(spacing: 3) {
                            Text(strings.chips(seat.stack))
                                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.68))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            Spacer(minLength: 0)
                            statusBadge
                        }
                    }

                    if revealCards, !seat.holeCards.isEmpty {
                        HStack(spacing: 2.5) {
                            ForEach(seat.holeCards) { card in
                                let hit = bestCards.contains(card)
                                PokerCardView(
                                    card: card,
                                    size: .mini,
                                    scale: compact ? 0.68 : 0.78,
                                    isHighlighted: hit,
                                    isDimmed: !bestCards.isEmpty && !hit,
                                    fourColor: true,
                                    shimmer: hit,
                                    faceDownLabel: strings.faceDown
                                )
                            }
                        }
                        .transition(.scale(scale: 0.72).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 6.5)
                .padding(.vertical, compact ? 4.5 : 5.5)
                .frame(maxWidth: .infinity)
                .modifier(NotchControlSurface(cornerRadius: 11, selected: isActive || isWinner, interactive: false))
                .overlay {
                    if isActive || isWinner {
                        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !isActive || reduceMotion)) { timeline in
                            let pulse = isActive && !reduceMotion
                                ? 0.55 + 0.38 * sin(timeline.date.timeIntervalSinceReferenceDate * 4.2)
                                : 0.88
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(
                                    (isWinner ? PokerPalette.gold : PokerPalette.emerald).opacity(pulse),
                                    lineWidth: isWinner ? 1.25 : 1.05
                                )
                        }
                        .allowsHitTesting(false)
                    }
                }
                .opacity(seat.isFolded ? 0.36 : 1)
                .scaleEffect(seat.isFolded && !reduceMotion ? 0.97 : 1)
            }
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        if seat.isAllIn {
            Text("ALL IN")
                .font(.system(size: 7.5, weight: .heavy))
                .foregroundStyle(Color(red: 1.0, green: 0.56, blue: 0.42))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Color(red: 1.0, green: 0.45, blue: 0.34).opacity(0.18), in: Capsule())
        } else if seat.streetBet > 0 {
            let isAggressive: Bool = {
                if case .bet = seat.lastAction { return true }
                if case .raise = seat.lastAction { return true }
                return false
            }()
            let tint: Color = isAggressive ? Color(red: 0.96, green: 0.72, blue: 0.30) : .white.opacity(0.88)
            Text(strings.chips(seat.streetBet))
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(tint.opacity(isAggressive ? 0.18 : 0.10), in: Capsule())
        } else if let action = seat.lastAction {
            let tint: Color = action == .fold ? .white.opacity(0.32) : .white.opacity(0.58)
            Text(strings.actionName(action))
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

// MARK: - Dynamic Island Custom Bet Slider

private struct NotchPokerBetBar: View {
    let value: Int
    let range: ClosedRange<Int>
    let onChange: (Int) -> Void

    @State private var dragging = false

    private var fraction: Double {
        let span = max(1, range.upperBound - range.lowerBound)
        return min(1, max(0, Double(value - range.lowerBound) / Double(span)))
    }

    var body: some View {
        GeometryReader { proxy in
            let width = max(1, proxy.size.width)
            let fillWidth = max(6, width * fraction)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.14))
                    .frame(height: dragging ? 6 : 4.5)
                Capsule()
                    .fill(LinearGradient(colors: [PokerPalette.emerald, PokerPalette.gold],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: fillWidth, height: dragging ? 6 : 4.5)
                Circle()
                    .fill(.white)
                    .frame(width: dragging ? 13 : 10, height: dragging ? 13 : 10)
                    .shadow(color: .black.opacity(0.4), radius: 2, y: 1)
                    .offset(x: max(0, min(width - (dragging ? 13 : 10), fillWidth - (dragging ? 6.5 : 5))))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        dragging = true
                        let ratio = min(1, max(0, drag.location.x / width))
                        let raw = Double(range.lowerBound) + ratio * Double(range.upperBound - range.lowerBound)
                        let stepped = Int((raw / 10).rounded()) * 10
                        onChange(min(range.upperBound, max(range.lowerBound, stepped)))
                    }
                    .onEnded { _ in
                        dragging = false
                    }
            )
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: dragging)
        }
        .frame(height: 18)
    }
}

// MARK: - Animated AI Thinking Wave

private struct NotchPokerThinkingPill: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 7) {
            TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduceMotion)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate * 4.5
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { index in
                        let wave = reduceMotion ? 0.7 : 0.4 + 0.6 * (0.5 + 0.5 * sin(t - Double(index) * 0.9))
                        Circle()
                            .fill(PokerPalette.emerald.opacity(wave))
                            .frame(width: 4.5, height: 4.5)
                            .offset(y: reduceMotion ? 0 : -1.8 * wave)
                    }
                }
            }
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.68))
        }
    }
}

/// Static preview used inside Settings -> Dynamic Island -> Content.
struct NotchTexasHoldemStill: View {
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let strings = FeatureStrings.texasHoldem(l10n.language)
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                ForEach([PokerCard(rank: .ace, suit: .spades),
                         PokerCard(rank: .king, suit: .hearts),
                         PokerCard(rank: .queen, suit: .diamonds)], id: \.self) { card in
                    PokerCardView(card: card, size: .mini, scale: 0.95, fourColor: true, faceDownLabel: strings.faceDown)
                }
            }
            Text(strings.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

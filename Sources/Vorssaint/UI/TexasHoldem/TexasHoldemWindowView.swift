// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

@MainActor
struct TexasHoldemWindowView: View {
    @ObservedObject var service: TexasHoldemService
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredCard: Int?
    @State private var showingResult = false

    private var engine: TexasHoldemEngine { service.engine }
    private var strings: TexasHoldemStrings { FeatureStrings.texasHoldem(l10n.language) }
    private var transition: Animation? { reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.83) }

    var body: some View {
        VStack(spacing: 10) {
            hud
                .padding(.leading, 74)
            GeometryReader { proxy in
                table(in: TableLayout(size: proxy.size))
            }
            dock
        }
        .padding(.horizontal, 22)
        .padding(.top, 13)
        .padding(.bottom, 16)
        .frame(minWidth: 860, minHeight: 600)
        .background { ambient }
        .foregroundStyle(PokerPalette.ivory)
        .preferredColorScheme(.dark)
        .ignoresSafeArea()
        .onChange(of: engine.handNumber) { _, _ in
            hoveredCard = nil
            showingResult = false
        }
    }

    private var ambient: some View {
        ZStack {
            PokerPalette.color(0x090E11)
            RadialGradient(colors: [PokerPalette.color(0x0E1D19), PokerPalette.color(0x090E11)],
                           center: UnitPoint(x: 0.5, y: 0.49), startRadius: 32, endRadius: 555)
            RadialGradient(colors: [.clear, .black.opacity(0.38)],
                           center: .center, startRadius: 250, endRadius: 700)
        }
        .ignoresSafeArea()
    }

    private var hud: some View {
        HStack(spacing: 10) {
            Image(systemName: "suit.spade.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(PokerPalette.gold)
                .frame(width: 34, height: 34)
                .background(PokerPalette.gold.opacity(0.09), in: .rect(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(PokerPalette.gold.opacity(0.34), lineWidth: 0.8)
                }
                .accessibilityHidden(true)
            Text(strings.title)
                .font(.system(size: 25, weight: .semibold, design: .serif))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            hudPill("\(strings.chips(TexasHoldemEngine.smallBlind)) / \(strings.chips(TexasHoldemEngine.bigBlind))  ·  6-Max")
            hudPill(String(format: strings.handFormat, engine.handNumber))
            Spacer(minLength: 0)
            sessionBadge
            iconButton("questionmark", label: strings.rankings) { service.isShowingRankings.toggle() }
                .popover(isPresented: $service.isShowingRankings, arrowEdge: .bottom) {
                    PokerHandRankingsPopover(strings: strings)
                }
            iconButton(service.isSoundEnabled ? "speaker.wave.2" : "speaker.slash",
                       label: service.isSoundEnabled ? strings.mute : strings.unmute) {
                service.isSoundEnabled.toggle()
            }
            iconButton("plus.rectangle.on.rectangle", label: strings.newTable) { service.newTable() }
        }
        .padding(.horizontal, 10)
        .frame(height: 52)
        .background { glass(cornerRadius: 16) }
    }

    private func hudPill(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(PokerPalette.muted)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(.white.opacity(0.048), in: .capsule)
    }

    private var sessionBadge: some View {
        let profit = engine.sessionProfit
        let value = (profit < 0 ? "−" : profit > 0 ? "+" : "") + strings.chips(abs(profit))
        let color = profit < 0 ? PokerPalette.crimson : PokerPalette.emerald
        return HStack(spacing: 6) {
            Text(strings.session)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(PokerPalette.muted)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
                .contentTransition(.numericText(value: Double(profit)))
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(color.opacity(0.08), in: .capsule)
        .animation(transition, value: profit)
        .accessibilityElement(children: .combine)
    }

    private func iconButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(PokerPalette.gold)
                .frame(width: 29, height: 29)
                .background(.white.opacity(0.055), in: .rect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private struct TableLayout {
        let size: CGSize
        var width: CGFloat { size.width }
        var height: CGFloat { size.height }
        var scale: CGFloat { min(1, max(0.82, height / 455)) }
        var heroScale: CGFloat { min(1, max(0.82, height / 468)) }
        var centerX: CGFloat { width / 2 }
        var boardY: CGFloat { height * 0.466 }
        var heroCardsY: CGFloat { height - (47 + 56 * scale) }
        var wingX: CGFloat { max(83, width * 0.105) }

        func seat(_ id: Int) -> CGPoint {
            switch id {
            case 0: return .init(x: centerX, y: height - 27)
            case 1: return .init(x: wingX, y: boardY)
            case 2: return .init(x: width * 0.235, y: 32)
            case 3: return .init(x: centerX, y: 32)
            case 4: return .init(x: width * 0.765, y: 32)
            default: return .init(x: width - wingX, y: boardY)
            }
        }

        func cards(_ id: Int) -> CGPoint {
            let pod = seat(id)
            return .init(x: pod.x, y: pod.y + (id == 1 || id == 5 ? 53 : 50))
        }

        func chips(_ id: Int) -> CGPoint {
            let pod = seat(id)
            switch id {
            case 0: return .init(x: centerX + 109, y: heroCardsY - 1)
            case 1: return .init(x: pod.x + 113, y: boardY - 43)
            case 5: return .init(x: pod.x - 113, y: boardY - 43)
            case 3: return .init(x: centerX + 109, y: pod.y + 66)
            case 2: return .init(x: pod.x + 39, y: pod.y + 85)
            default: return .init(x: pod.x - 39, y: pod.y + 85)
            }
        }
    }

    private func table(in layout: TableLayout) -> some View {
        let best = engine.result?.bestCards ?? []
        return ZStack {
            PokerFeltSurface()
                .equatable()
                .frame(width: layout.width - 22, height: layout.height - 49)
                .position(x: layout.centerX, y: layout.height * 0.49)
            potBadge
                .position(x: layout.centerX, y: layout.boardY - (54 * layout.scale + 13))
            communityCards(scale: layout.scale, best: best)
                .position(x: layout.centerX, y: layout.boardY)
            if let result = engine.result {
                resultBanner(result)
                    .frame(maxWidth: layout.width * 0.64)
                    .position(x: layout.centerX, y: layout.boardY + (45 * layout.scale + 13))
                    .transition(.opacity)
            }
            ForEach(engine.seats) { seat in
                PokerSeatView(seat: seat, strings: strings,
                              isActive: seat.id == engine.activeSeat,
                              isWinner: engine.result?.winners.contains { $0.seat == seat.id } == true)
                    .position(layout.seat(seat.id))

                if seat.id != TexasHoldemEngine.hero, !seat.holeCards.isEmpty {
                    opponentCards(seat, best: best)
                        .id(engine.handNumber)
                        .position(layout.cards(seat.id))
                }
                if seat.streetBet > 0 {
                    chipPill(seat.streetBet, persona: seat.persona)
                        .position(layout.chips(seat.id))
                        .transition(.opacity.combined(with: .scale(scale: 0.75)))
                }
            }
            heroCards(scale: layout.heroScale, best: best)
                .id(engine.handNumber)
                .position(x: layout.centerX, y: layout.heroCardsY)
            if let hand = heroHand {
                Label(hand, systemImage: "suit.spade.fill")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(PokerPalette.gold)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(PokerPalette.color(0x0B1916), in: .capsule)
                    .overlay { Capsule().strokeBorder(PokerPalette.gold.opacity(0.24), lineWidth: 0.7) }
                    .position(x: layout.centerX + 154, y: layout.height - 28)
            }
        }
        .animation(transition, value: engine.board)
        .animation(transition, value: engine.street)
        .animation(transition, value: engine.seats.map(\.streetBet))
    }

    private var potBadge: some View {
        let total = engine.result?.amount ?? engine.pot
        return HStack(spacing: 8) {
            PokerChipMark(size: 18)
            Text(strings.pot)
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(PokerPalette.gold)
            Text(strings.chips(total))
                .font(.system(size: 18, weight: .semibold, design: .serif))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(total)))
            Rectangle().fill(PokerPalette.gold.opacity(0.22)).frame(width: 1, height: 13)
            Text(strings.streetName(engine.street))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(PokerPalette.muted)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background { glass(cornerRadius: 13, outline: PokerPalette.gold.opacity(0.32)) }
        .animation(transition, value: total)
        .accessibilityElement(children: .combine)
    }

    private func communityCards(scale: CGFloat, best: Set<PokerCard>) -> some View {
        HStack(spacing: 7 * scale) {
            ForEach(0..<5) { index in
                ZStack {
                    RoundedRectangle(cornerRadius: 9 * scale)
                        .fill(.black.opacity(0.19))
                    RoundedRectangle(cornerRadius: 9 * scale)
                        .strokeBorder(PokerPalette.gold.opacity(0.23),
                                      style: StrokeStyle(lineWidth: 0.8, dash: [3, 4]))
                    Image(systemName: "suit.spade")
                        .font(.system(size: 15 * scale, weight: .light))
                        .foregroundStyle(PokerPalette.gold.opacity(0.16))
                    if index < engine.board.count {
                        let card = engine.board[index]
                        PokerCardView(card: card, size: .board, scale: scale,
                                      isHighlighted: best.contains(card),
                                      isDimmed: !best.isEmpty && !best.contains(card),
                                      revealDelay: Double(index) * 0.075,
                                      faceDownLabel: strings.faceDown)
                            .transition(.opacity.combined(with: .offset(x: -18, y: -8)))
                    }
                }
                .frame(width: PokerCardView.Size.board.width * scale,
                       height: PokerCardView.Size.board.height * scale)
                .accessibilityHidden(index >= engine.board.count)
            }
        }
    }

    private func opponentCards(_ seat: PokerSeat, best: Set<PokerCard>) -> some View {
        HStack(spacing: 4) {
            ForEach(Array(seat.holeCards.enumerated()), id: \.offset) { index, card in
                let reveal = !best.isEmpty && !seat.isFolded
                PokerCardView(card: reveal ? card : nil, size: .mini, scale: 0.81,
                              isHighlighted: best.contains(card),
                              isDimmed: reveal && !best.contains(card),
                              revealDelay: 0.32 + Double(index) * 0.09,
                              faceDownLabel: strings.faceDown)
            }
        }
        .opacity(seat.isFolded ? 0.34 : 1)
    }

    private func heroCards(scale: CGFloat, best: Set<PokerCard>) -> some View {
        let hero = engine.seats[TexasHoldemEngine.hero]
        return HStack(spacing: -3) {
            ForEach(Array(hero.holeCards.enumerated()), id: \.offset) { index, card in
                PokerCardView(card: card, size: .hero, scale: scale,
                              isHighlighted: best.contains(card),
                              isDimmed: hero.isFolded || (!best.isEmpty && !best.contains(card)),
                              revealDelay: Double(index) * 0.13,
                              faceDownLabel: strings.faceDown)
                    .rotationEffect(.degrees(index == 0 ? -4 : 4))
                    .offset(y: hoveredCard == index && !reduceMotion ? -7 : 0)
                    .zIndex(hoveredCard == index ? 1 : 0)
                    .onHover { over in
                        if over || hoveredCard == index { hoveredCard = over ? index : nil }
                    }
                    .animation(transition, value: hoveredCard)
            }
        }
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

    private func chipPill(_ value: Int, persona: PokerPersona?) -> some View {
        let color = PokerPalette.color(persona?.themeColor ?? 0xE7C58F)
        return HStack(spacing: 4) {
            PokerChipMark(size: 12, tint: color)
            Text(strings.chips(value))
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(value)))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(PokerPalette.color(0x12251E), in: .capsule)
        .overlay { Capsule().strokeBorder(color.opacity(0.44), lineWidth: 0.7) }
        .shadow(color: .black.opacity(0.40), radius: 4, y: 2)
    }

    private func resultBanner(_ result: HandResult) -> some View {
        Button {
            showingResult.toggle()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "sparkle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PokerPalette.gold)
                ViewThatFits(in: .horizontal) {
                    Text(result.winners.map(winnerLine).joined(separator: "   ·   "))
                        .lineLimit(1)
                        .fixedSize()
                    Text(result.pots.contains { $0.winners.count > 1 } ? strings.splitPot : strings.settlement)
                }
                .font(.system(size: 11, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .semibold))
                    .foregroundStyle(PokerPalette.gold)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background { glass(cornerRadius: 10, outline: PokerPalette.gold.opacity(0.61)) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(result.winners.map(winnerLine).joined(separator: ", "))
        .popover(isPresented: $showingResult, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Text(strings.settlement)
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(PokerPalette.gold)
                ForEach(result.winners) { winner in
                    Text(winnerLine(winner)).font(.system(size: 12, weight: .medium))
                }
                Divider()
                ForEach(Array(result.pots.enumerated()), id: \.offset) { index, pot in
                    let name = index == 0 ? strings.mainPot : String(format: strings.sidePotFormat, index)
                    Text("\(name) \(strings.chips(pot.amount))  ·  \(pot.winners.map(playerName).joined(separator: ", "))")
                        .font(.system(size: 11))
                        .foregroundStyle(PokerPalette.muted)
                }
            }
            .padding(14)
            .foregroundStyle(PokerPalette.ivory)
            .background(PokerPalette.color(0x10201C))
        }
    }

    private func playerName(_ seat: Int) -> String {
        engine.seats[seat].persona.map(strings.personaName) ?? strings.hero
    }

    private func winnerLine(_ winner: HandResult.Winner) -> String {
        let line = String(format: strings.winFormat, playerName(winner.seat), strings.chips(winner.amount))
        guard let hand = winner.hand else { return line }
        return line + " · " + hand.localizedName(language: l10n.language)
    }

    private var dock: some View {
        Group {
            if let legal = engine.legalActions(for: TexasHoldemEngine.hero) {
                VStack(spacing: 9) {
                    if legal.canRaise { sizingRow(legal) }
                    HStack(spacing: 8) {
                        actionButton(strings.fold, key: "F", tone: .fold) { service.act(.fold) }
                            .disabled(!legal.canFold)
                        actionButton(legal.canCheck ? strings.check : String(format: strings.callFormat, strings.chips(legal.callAmount)),
                                     key: "C / ␣", tone: .secondary) { service.act(legal.canCheck ? .check : .call) }
                        if legal.canRaise {
                            actionButton(raiseTitle(legal), key: "R", tone: .primary) { service.act(.raise(to: service.raiseTo)) }
                        }
                    }
                }
                .padding(9)
                .frame(maxWidth: 735)
                .background { glass(cornerRadius: 19) }
            } else if engine.result != nil {
                let bust = engine.heroStack == 0
                actionButton(bust ? String(format: strings.rebuyFormat, strings.chips(TexasHoldemEngine.buyIn)) : strings.nextHand,
                             key: "↵ / ␣", tone: .primary) { service.nextHand() }
                    .frame(width: 230)
                    .padding(9)
                    .background { glass(cornerRadius: 19) }
            } else if let id = engine.activeSeat {
                thinking(playerName(id))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background { glass(cornerRadius: 20) }
            }
        }
        .frame(height: 100)
        .animation(transition, value: engine.activeSeat)
    }

    private func sizingRow(_ legal: LegalActions) -> some View {
        let fractionBase = engine.pot + legal.callAmount
        let choices = [
            (strings.minimum, legal.minRaiseTo),
            (strings.thirdPot, engine.currentBet + fractionBase / 3),
            (strings.halfPot, engine.currentBet + fractionBase / 2),
            (strings.twoThirdsPot, engine.currentBet + fractionBase * 2 / 3),
            (strings.pot, engine.currentBet + fractionBase),
            (strings.allIn, legal.maxRaiseTo)
        ]
        let selected = choices.firstIndex { legal.clampedRaise($0.1) == service.raiseTo }
        return HStack(spacing: 5) {
            ForEach(choices.indices, id: \.self) { index in
                Button {
                    service.setRaise(choices[index].1)
                } label: {
                    Text(choices[index].0)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(selected == index ? PokerPalette.gold : PokerPalette.muted)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background((selected == index ? PokerPalette.gold.opacity(0.13) : .white.opacity(0.055)),
                                    in: .capsule)
                }
                .buttonStyle(.plain)
            }
            if legal.minRaiseTo < legal.maxRaiseTo {
                Slider(value: Binding(get: { Double(service.raiseTo) }, set: { service.setRaise(Int($0.rounded())) }),
                       in: Double(legal.minRaiseTo)...Double(legal.maxRaiseTo))
                    .tint(PokerPalette.gold)
                    .controlSize(.small)
                    .padding(.leading, 7)
                    .accessibilityLabel(strings.betSize)
                    .accessibilityValue(strings.chips(service.raiseTo))
            } else {
                Spacer()
            }
            Text(strings.chips(service.raiseTo))
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(PokerPalette.gold)
                .frame(minWidth: 64, alignment: .trailing)
        }
    }

    private func raiseTitle(_ legal: LegalActions) -> String {
        let format = service.raiseTo == legal.maxRaiseTo ? strings.allInFormat
            : engine.currentBet == 0 ? strings.betFormat : strings.raiseFormat
        return String(format: format, strings.chips(service.raiseTo))
    }

    private func actionButton(_ title: String, key: String, tone: PokerActionButtonStyle.Tone,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Spacer(minLength: 0)
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(key)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(PokerPalette.ivory.opacity(0.82))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.28), in: .rect(cornerRadius: 4))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 9)
            .frame(height: 37)
        }
        .buttonStyle(PokerActionButtonStyle(tone: tone))
    }

    private func thinking(_ name: String) -> some View {
        HStack(spacing: 8) {
            TimelineView(.animation(minimumInterval: 1.0 / 18, paused: reduceMotion)) { timeline in
                let opacity = reduceMotion ? 1 : 0.65 + sin(timeline.date.timeIntervalSinceReferenceDate * 4) * 0.32
                Circle()
                    .fill(PokerPalette.emerald.opacity(opacity))
                    .frame(width: 6, height: 6)
                    .shadow(color: PokerPalette.emerald.opacity(opacity), radius: 4)
            }
            .accessibilityHidden(true)
            Text(String(format: strings.thinkingFormat, name))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(PokerPalette.muted)
        }
    }

    private func glass(cornerRadius: CGFloat, outline: Color = .white.opacity(0.13)) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return shape
            .fill(.ultraThinMaterial)
            .overlay {
                shape.fill(.linearGradient(colors: [PokerPalette.color(0x15231F).opacity(0.90),
                                                    PokerPalette.color(0x090F12).opacity(0.92)],
                                          startPoint: .top, endPoint: .bottom))
            }
            .overlay { shape.strokeBorder(outline, lineWidth: 0.8) }
            .shadow(color: .black.opacity(0.38), radius: 8, y: 4)
            .allowsHitTesting(false)
    }
}

private struct PokerActionButtonStyle: ButtonStyle {
    enum Tone {
        case fold, secondary, primary

        var colors: (top: UInt32, bottom: UInt32, edge: UInt32) {
            switch self {
            case .fold: return (0x482627, 0x2B181D, 0xAA6965)
            case .secondary: return (0x25483F, 0x142C2B, 0x699D8C)
            case .primary: return (0x198167, 0x146064, 0xE7C58F)
            }
        }
    }

    let tone: Tone

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9)
        configuration.label
            .foregroundStyle(PokerPalette.ivory)
            .background {
                shape.fill(.linearGradient(colors: [PokerPalette.color(tone.colors.top),
                                                    PokerPalette.color(tone.colors.bottom)],
                                          startPoint: .top, endPoint: .bottom))
            }
            .overlay {
                shape.strokeBorder(PokerPalette.color(tone.colors.edge).opacity(tone == .primary ? 0.63 : 0.36),
                                   lineWidth: 0.9)
            }
            .contentShape(shape)
            .brightness(configuration.isPressed ? -0.10 : 0)
    }
}

/// Static felt table surface cached via `drawingGroup()` so hover and slider
/// updates never re-tessellate the procedural velvet grain on every frame.
private struct PokerFeltSurface: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool { true }

    var body: some View {
        let rail = Capsule()
        ZStack {
            rail.fill(.linearGradient(stops: [
                .init(color: PokerPalette.color(0x62503A), location: 0),
                .init(color: PokerPalette.color(0x312821), location: 0.18),
                .init(color: PokerPalette.color(0x141615), location: 0.67),
                .init(color: PokerPalette.color(0x0A0D0E), location: 1)
            ], startPoint: .top, endPoint: .bottom))
            rail.inset(by: 3).strokeBorder(.black.opacity(0.50), lineWidth: 4)
            rail.inset(by: 7).strokeBorder(PokerPalette.gold.opacity(0.15), lineWidth: 0.8)
            rail.inset(by: 13).fill(
                .radialGradient(stops: [
                    .init(color: PokerPalette.color(0x176046), location: 0),
                    .init(color: PokerPalette.color(0x0D3E2E), location: 0.57),
                    .init(color: PokerPalette.color(0x07241A), location: 1)
                ], center: UnitPoint(x: 0.5, y: 0.38), startRadius: 12, endRadius: 475)
            )
            Canvas { context, size in
                var light = Path()
                var dark = Path()
                // Staggered threads give the felt a slight nap at native resolution.
                for row in 0..<Int(size.height / 3) {
                    for column in 0..<Int(size.width / 4) {
                        let variation = (row * 47 + column * 23 + (row ^ column) * 7) % 13
                        let rect = CGRect(x: Double(column * 4) + Double(variation % 4) * 0.72,
                                          y: Double(row * 3) + Double(variation % 3) * 0.57,
                                          width: variation < 4 ? 1.3 : 0.7, height: 0.55)
                        if variation < 5 { light.addRect(rect) }
                        else { dark.addRect(rect) }
                    }
                }
                context.fill(light, with: .color(.white.opacity(0.09)))
                context.fill(dark, with: .color(.black.opacity(0.17)))
            }
            .clipShape(rail.inset(by: 13))
            rail.inset(by: 13).strokeBorder(.black.opacity(0.35), lineWidth: 3.5)
            rail.inset(by: 23).strokeBorder(PokerPalette.gold.opacity(0.22), lineWidth: 0.8)
            rail.strokeBorder(.linearGradient(colors: [PokerPalette.gold.opacity(0.81),
                                                       PokerPalette.gold.opacity(0.18), .black.opacity(0.70)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: 1.2)
        }
        .drawingGroup()
        .shadow(color: .black.opacity(0.63), radius: 23, y: 15)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

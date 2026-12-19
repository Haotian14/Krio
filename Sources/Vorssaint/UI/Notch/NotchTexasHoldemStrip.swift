// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Closed-island Live Activity while a Texas Hold'em hand is in progress:
/// left wing shows Hero's two mini 4-color hole cards (plus a breathing dot
/// when it is Hero's turn), right wing shows the live pot amount.
struct NotchTexasHoldemStrip: View {
    @ObservedObject var service: NotchService
    var displayGeometry: NotchGeometry? = nil
    @ObservedObject private var poker = TexasHoldemService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let geometry = displayGeometry ?? service.compactActivityGeometry
        let height = geometry.compactActivityContentHeight
        let wing = geometry.compactActivityWingWidth
        let textSize = NotchTimerSupport.stripTextSize(height: height)
        let strings = FeatureStrings.texasHoldem(l10n.language)
        let hero = poker.engine.seats[TexasHoldemEngine.hero]
        let isHeroTurn = poker.engine.activeSeat == TexasHoldemEngine.hero
        let potText = strings.chips(poker.engine.pot)

        Button { service.openActivity(.texasHoldem) } label: {
            HStack(spacing: 0) {
                Group {
                    if wing >= 36, hero.holeCards.count == 2 {
                        HStack(spacing: 3) {
                            NotchMiniCardPip(card: hero.holeCards[0])
                            NotchMiniCardPip(card: hero.holeCards[1])
                            if isHeroTurn {
                                NotchHeroTurnDot(reduceMotion: reduceMotion)
                            }
                        }
                    } else if wing >= 24 {
                        Image(systemName: "suit.spade.fill")
                            .font(.system(size: NotchTimerSupport.stripIconSize(height: height), weight: .semibold))
                            .foregroundStyle(PokerPalette.emerald)
                    }
                }
                .padding(.leading, geometry.compactActivityEdgeInset(boxHeight: 16, radius: 4))
                .frame(width: wing, height: height, alignment: .leading)

                Color.clear.frame(width: geometry.compactActivityCameraGap)

                Group {
                    if wing >= 40 {
                        Text(potText)
                            .font(.system(size: textSize, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(isHeroTurn ? PokerPalette.emerald : PokerPalette.gold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .contentTransition(.numericText(value: Double(poker.engine.pot)))
                            .onChange(of: NotchAgentSupport.readingShape(potText)) { _, _ in
                                DispatchQueue.main.async { service.refreshPresentation() }
                            }
                    }
                }
                .padding(.trailing, geometry.compactActivityEdgeInset(boxHeight: textSize * 0.72, radius: 0))
                .frame(width: wing, height: height, alignment: .trailing)
            }
            .frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, geometry.compactActivityHorizontalPadding)
        .padding(.top, geometry.compactActivityTopPadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(strings.title)
        .accessibilityValue(potText)
        .accessibilityHint(FeatureStrings.notch(l10n.language).open)
        .accessibilityIdentifier("notch.texasHoldem")
    }
}

/// Capsule-mode Live Activity on displays without a physical camera cutout.
struct NotchCapsuleTexasHoldemStrip: View {
    @ObservedObject var service: NotchService
    let size: CGSize
    var displayGeometry: NotchGeometry? = nil
    @ObservedObject private var poker = TexasHoldemService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let strings = FeatureStrings.texasHoldem(l10n.language)
        let hero = poker.engine.seats[TexasHoldemEngine.hero]
        let isHeroTurn = poker.engine.activeSeat == TexasHoldemEngine.hero
        let potText = strings.chips(poker.engine.pot)

        NotchCapsuleRow(size: size, geometry: displayGeometry ?? service.geometry) {
            HStack(spacing: 5) {
                if hero.holeCards.count == 2 {
                    HStack(spacing: 2.5) {
                        NotchMiniCardPip(card: hero.holeCards[0])
                        NotchMiniCardPip(card: hero.holeCards[1])
                    }
                } else {
                    Image(systemName: "suit.spade.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(PokerPalette.emerald)
                }
                if isHeroTurn {
                    NotchHeroTurnDot(reduceMotion: reduceMotion)
                }
                Text(potText)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isHeroTurn ? PokerPalette.emerald : PokerPalette.gold)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.numericText(value: Double(poker.engine.pot)))
                    .onChange(of: NotchAgentSupport.readingShape(potText)) { _, _ in
                        DispatchQueue.main.async { service.refreshPresentation() }
                    }
            }
            .contentShape(Rectangle())
            .onTapGesture { service.openActivity(.texasHoldem) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(strings.title)
        .accessibilityValue(potText)
        .accessibilityHint(FeatureStrings.notch(l10n.language).open)
    }
}

private struct NotchMiniCardPip: View {
    let card: PokerCard

    private var suitColor: Color {
        switch card.suit {
        case .spades: return PokerPalette.color(0x181C24)
        case .hearts: return PokerPalette.color(0xD92D3A)
        case .diamonds: return PokerPalette.color(0x1D63D8)
        case .clubs: return PokerPalette.color(0x15804B)
        }
    }

    var body: some View {
        HStack(spacing: 0.5) {
            Text(card.rank.display)
                .font(.system(size: 8.5, weight: .bold, design: .rounded))
            Text(card.suit.symbol)
                .font(.system(size: 7.5, weight: .semibold))
        }
        .foregroundStyle(suitColor)
        .padding(.horizontal, 3)
        .frame(height: 15)
        .background(PokerPalette.color(0xF8F5EE), in: RoundedRectangle(cornerRadius: 3.5, style: .continuous))
    }
}

private struct NotchHeroTurnDot: View {
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 16, paused: reduceMotion)) { timeline in
            let pulse = reduceMotion ? 0.9 : 0.45 + 0.55 * (0.5 + 0.5 * sin(timeline.date.timeIntervalSinceReferenceDate * 4.2))
            Circle()
                .fill(PokerPalette.emerald.opacity(pulse))
                .frame(width: 5, height: 5)
                .shadow(color: PokerPalette.emerald.opacity(pulse), radius: 3)
        }
    }
}

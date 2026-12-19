// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct PokerSeatView: View {
    let seat: PokerSeat
    let strings: TexasHoldemStrings
    let isActive: Bool
    let isWinner: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 17) }
    private var accent: Color { PokerPalette.color(seat.persona?.themeColor ?? 0xE7C58F) }

    var body: some View {
        HStack(spacing: 9) {
            avatar
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Text(seat.persona.map(strings.personaName) ?? strings.hero)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(PokerPalette.ivory)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                    Spacer(minLength: 0)
                    Text(seat.position.rawValue)
                        .font(.system(size: 8, weight: .bold, design: .monospaced))
                        .tracking(0.35)
                        .foregroundStyle(PokerPalette.gold)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(PokerPalette.gold.opacity(0.10), in: .rect(cornerRadius: 4))
                }
                HStack(spacing: 4) {
                    Text(strings.chips(seat.stack))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PokerPalette.muted)
                        .monospacedDigit()
                        .fixedSize()
                    Spacer(minLength: 0)
                    if seat.isAllIn {
                        Text(strings.allIn.uppercased())
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(PokerPalette.gold)
                            .lineLimit(1)
                    } else if let action = seat.lastAction {
                        Text(strings.actionName(action))
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }
        }
        .padding(.horizontal, 9)
        .frame(width: 156, height: 54)
        .background {
            shape.fill(.ultraThinMaterial)
            shape.fill(.linearGradient(colors: [PokerPalette.color(0x162923).opacity(0.78),
                                               PokerPalette.color(0x080F12).opacity(0.94)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay {
            shape.strokeBorder(.linearGradient(colors: [.white.opacity(0.22), .white.opacity(0.055)],
                                               startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .overlay {
            if isActive || isWinner { turnGlow }
        }
        .overlay(alignment: .bottomTrailing) {
            if seat.position == .button {
                dealerButton.offset(x: 7, y: 6)
            }
        }
        .opacity(seat.isFolded ? 0.42 : 1)
        .shadow(color: .black.opacity(0.45), radius: 8, y: 5)
        .accessibilityElement(children: .combine)
    }

    private var avatar: some View {
        ZStack {
            Circle().fill(.linearGradient(colors: [accent.opacity(0.39), accent.opacity(0.12)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().strokeBorder(accent.opacity(0.46), lineWidth: 0.8)
            if let persona = seat.persona {
                Text(persona.badge).font(.system(size: 15, weight: .semibold, design: .serif))
            } else {
                Image(systemName: "suit.spade.fill").font(.system(size: 13, weight: .semibold))
            }
        }
        .foregroundStyle(accent)
        .frame(width: 31, height: 31)
        .accessibilityHidden(true)
    }

    private var dealerButton: some View {
        Text("D")
            .font(.system(size: 11, weight: .black, design: .serif))
            .foregroundStyle(PokerPalette.color(0x362616))
            .frame(width: 22, height: 22)
            .background(.linearGradient(colors: [PokerPalette.ivory, PokerPalette.gold],
                                        startPoint: .top, endPoint: .bottom), in: .circle)
            .overlay { Circle().inset(by: 2).strokeBorder(.black.opacity(0.30), lineWidth: 0.65) }
            .shadow(color: .black.opacity(0.48), radius: 3, y: 2)
            .accessibilityLabel(strings.dealer)
    }

    private var turnGlow: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !isActive || reduceMotion)) { timeline in
            let pulse = isActive && !reduceMotion ? 0.72 + 0.23 * sin(timeline.date.timeIntervalSinceReferenceDate * 3.6) : 0.90
            shape.strokeBorder(
                .linearGradient(colors: [PokerPalette.gold.opacity(pulse),
                                         PokerPalette.emerald.opacity(0.30 * pulse)],
                                startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.3
            )
            .shadow(color: PokerPalette.gold.opacity(0.48 * pulse), radius: 7)
            .overlay(alignment: .topLeading) {
                if isActive {
                    Circle().fill(PokerPalette.gold.opacity(pulse))
                        .frame(width: 6, height: 6)
                        .shadow(color: PokerPalette.gold, radius: 5)
                        .padding(.leading, 16)
                        .offset(y: -2.5)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct PokerChipMark: View {
    var size: CGFloat = 16
    var tint = PokerPalette.gold

    var body: some View {
        ZStack {
            Circle().fill(tint.opacity(0.11))
            Circle().strokeBorder(tint.opacity(0.76), lineWidth: 1)
            Circle().inset(by: size * 0.23).strokeBorder(tint.opacity(0.43), lineWidth: 0.7)
            ForEach(0..<6) { index in
                Capsule().fill(tint)
                    .frame(width: 1.5, height: size * 0.18)
                    .offset(y: -size * 0.37)
                    .rotationEffect(.degrees(Double(index) * 60))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

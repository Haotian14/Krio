// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

enum PokerPalette {
    static let gold = color(0xE7C58F)
    static let ivory = color(0xF6EEDE)
    static let muted = color(0xA1B2AB)
    static let emerald = color(0x83E2BB)
    static let crimson = color(0xFFA6A7)

    static func color(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255,
              blue: Double(hex & 255) / 255)
    }
}

struct PokerCardView: View {
    enum Size {
        case hero, board, mini

        var width: CGFloat {
            switch self {
            case .hero: return 68
            case .board: return 64
            case .mini: return 34
            }
        }

        var height: CGFloat {
            switch self {
            case .hero: return 96
            case .board: return 90
            case .mini: return 48
            }
        }
    }

    var card: PokerCard?
    var size: Size
    var scale: CGFloat = 1
    var isHighlighted = false
    var isDimmed = false
    var fourColor = false
    var shimmer = false
    var revealDelay: Double = 0
    var faceDownLabel: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shownCard: PokerCard?
    @State private var flip = 0.0
    @State private var shimmerPhase: CGFloat = -1.3

    private var width: CGFloat { size.width * scale }
    private var height: CGFloat { size.height * scale }
    private var displaysImmediately: Bool { reduceMotion || (size == .mini && revealDelay == 0) }
    private var outline: RoundedRectangle { RoundedRectangle(cornerRadius: size == .mini ? 5 : 10 * scale) }

    var body: some View {
        ZStack {
            if let visibleCard = displaysImmediately ? card : shownCard { face(visibleCard) }
            else { back }
        }
        .frame(width: width, height: height)
        .overlay {
            if shimmer && !reduceMotion {
                LinearGradient(
                    colors: [.clear, PokerPalette.gold.opacity(0.42), .white.opacity(0.48), PokerPalette.gold.opacity(0.28), .clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: width * 0.72)
                .rotationEffect(.degrees(22))
                .offset(x: shimmerPhase * width * 1.45)
                .allowsHitTesting(false)
            }
        }
        .clipShape(outline)
        .overlay {
            outline.strokeBorder(isHighlighted ? PokerPalette.gold : .white.opacity(0.23),
                                 lineWidth: isHighlighted ? 2 : 0.8)
        }
        .rotation3DEffect(.degrees(flip), axis: (x: 0, y: 1, z: 0), perspective: 0.42)
        .shadow(color: .black.opacity(0.45), radius: 6 * scale, y: 4 * scale)
        .shadow(color: PokerPalette.gold.opacity(isHighlighted ? 0.63 : 0), radius: 9 * scale)
        .opacity(isDimmed ? 0.51 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.map { "\($0.rank.display) \($0.suit.symbol)" } ?? faceDownLabel)
        .task(id: card) { await reveal(card) }
        .onChange(of: shimmer) { _, active in
            guard active, !reduceMotion else {
                shimmerPhase = -1.3
                return
            }
            shimmerPhase = -1.3
            withAnimation(.easeInOut(duration: 0.95).delay(0.12)) {
                shimmerPhase = 1.45
            }
        }
    }

    private func inkColor(for suit: PokerCard.Suit) -> Color {
        if fourColor {
            switch suit {
            case .spades: return PokerPalette.color(0x181C24)
            case .hearts: return PokerPalette.color(0xD92D3A)
            case .diamonds: return PokerPalette.color(0x1D63D8)
            case .clubs: return PokerPalette.color(0x15804B)
            }
        }
        return PokerPalette.color(suit.isRed ? 0xD92D3A : 0x181C24)
    }

    @ViewBuilder
    private func face(_ card: PokerCard) -> some View {
        let ink = inkColor(for: card.suit)
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [PokerPalette.color(0xFDFCF9), PokerPalette.color(0xEFEAE0)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            outline.inset(by: 0.6).strokeBorder(
                LinearGradient(colors: [.white.opacity(0.75), .white.opacity(0.0)],
                               startPoint: .top, endPoint: .center),
                lineWidth: 0.75
            )
            Text(card.suit.symbol)
                .font(.system(size: width * (size == .mini ? 0.67 : 0.63), weight: .regular, design: .serif))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .offset(x: width * 0.03, y: height * 0.075)
            VStack(spacing: -width * 0.055) {
                Text(card.rank.display)
                    .font(.system(size: width * 0.29, weight: .bold, design: .serif))
                Text(card.suit.symbol)
                    .font(.system(size: width * 0.19, weight: .semibold))
            }
            .padding(.leading, width * 0.13)
            .padding(.top, height * 0.055)
        }
        .foregroundStyle(ink)
    }

    private var back: some View {
        ZStack {
            LinearGradient(colors: [PokerPalette.color(0x192837), PokerPalette.color(0x090F1C)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, bounds in
                let pitch = max(5, bounds.width / 5)
                let countX = Int(bounds.width / pitch) + 2
                let countY = Int(bounds.height / (pitch * 0.65)) + 2
                var lattice = Path()
                for row in -1..<countY {
                    for column in -1..<countX {
                        let x = CGFloat(column) * pitch + (row.isMultiple(of: 2) ? 0 : pitch / 2)
                        let y = CGFloat(row) * pitch * 0.65
                        lattice.move(to: CGPoint(x: x, y: y - pitch * 0.32))
                        lattice.addLine(to: CGPoint(x: x + pitch * 0.43, y: y))
                        lattice.addLine(to: CGPoint(x: x, y: y + pitch * 0.32))
                        lattice.addLine(to: CGPoint(x: x - pitch * 0.43, y: y))
                        lattice.closeSubpath()
                    }
                }
                context.stroke(lattice, with: .color(PokerPalette.gold.opacity(0.26)), lineWidth: 0.55)
            }
            outline.inset(by: width * 0.095).stroke(PokerPalette.gold.opacity(0.63), lineWidth: 0.7)
            Text("♠")
                .font(.system(size: width * 0.40, weight: .medium, design: .serif))
                .foregroundStyle(PokerPalette.gold)
                .frame(width: width * 0.53, height: width * 0.53)
                .background(PokerPalette.color(0x14202E), in: .rect(cornerRadius: 3))
                .overlay {
                    RoundedRectangle(cornerRadius: 3).strokeBorder(PokerPalette.gold.opacity(0.42), lineWidth: 0.6)
                }
        }
    }

    @MainActor
    private func reveal(_ card: PokerCard?) async {
        guard shownCard != card else {
            flip = 0
            return
        }
        guard !displaysImmediately, card != nil else {
            shownCard = card
            flip = 0
            return
        }
        if revealDelay > 0 {
            try? await Task.sleep(for: .seconds(revealDelay))
            guard !Task.isCancelled else { return }
        }
        withAnimation(.easeIn(duration: 0.13)) { flip = 90 }
        try? await Task.sleep(for: .seconds(0.13))
        guard !Task.isCancelled else { return }
        shownCard = card
        flip = -90
        withAnimation(.spring(response: 0.29, dampingFraction: 0.79)) { flip = 0 }
    }
}

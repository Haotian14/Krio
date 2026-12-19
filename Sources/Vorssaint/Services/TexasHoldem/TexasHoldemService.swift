// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

@MainActor
final class TexasHoldemService: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = TexasHoldemService()

    @Published private(set) var engine = TexasHoldemEngine()
    @Published private(set) var raiseTo = TexasHoldemEngine.bigBlind
    @Published var isSoundEnabled = false
    @Published var isShowingRankings = false

    private var window: NSWindow?
    private var aiTask: Task<Void, Never>?
    private var isIslandVisible = false

    private override init() { super.init() }

    var hasLiveActivity: Bool {
        engine.handNumber > 0
            && engine.activeSeat != nil
            && !engine.seats[TexasHoldemEngine.hero].isFolded
    }

    func setIslandVisible(_ visible: Bool) {
        isIslandVisible = visible
        if visible {
            if engine.handNumber == 0 { nextHand() }
            scheduleAI()
        } else if window?.isVisible != true || window?.isMiniaturized == true {
            cancelAI()
        }
    }

    func show(allowsIsland: Bool = true) {
        guard AppFeature.texasHoldem.isAvailable else { return }
        if allowsIsland, NotchService.shared.showTexasHoldem() {
            return
        }
        let window = window ?? makeWindow()
        window.title = FeatureStrings.texasHoldem(L10n.shared.language).title
        if window.isMiniaturized { window.deminiaturize(nil) }
        if engine.handNumber == 0 { nextHand() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        scheduleAI()
    }

    func hide() {
        pause()
        window?.close()
    }

    func toggle() {
        if window?.isVisible == true, window?.isMiniaturized == false { hide() }
        else { show() }
    }

    func windowWillClose(_ notification: Notification) { pause() }
    func windowDidMiniaturize(_ notification: Notification) { pause() }
    func windowDidDeminiaturize(_ notification: Notification) {
        scheduleAI()
    }

    func newTable() {
        cancelAI()
        var game = TexasHoldemEngine()
        game.startHand()
        update(game)
        play(.init("Tink"))
    }

    func nextHand() {
        var game = engine
        guard game.activeSeat == nil else { return }
        if game.heroStack == 0 { game.rebuyHero() }
        guard game.startHand() else { return }
        cancelAI()
        update(game)
        play(.init("Tink"))
    }

    func setRaise(_ amount: Int) {
        guard let legal = engine.legalActions(for: TexasHoldemEngine.hero), legal.canRaise else { return }
        raiseTo = legal.clampedRaise(amount)
    }

    func act(_ action: PokerAction) {
        apply(action, seat: TexasHoldemEngine.hero)
    }

    private func apply(_ action: PokerAction, seat: Int) {
        var game = engine
        guard game.act(action, seat: seat) else { return }
        update(game)
        play(.init(game.result == nil ? "Tink" : "Glass"))
    }

    private func update(_ game: TexasHoldemEngine) {
        engine = game
        if let legal = game.legalActions(for: TexasHoldemEngine.hero) {
            raiseTo = legal.minRaiseTo
        }
        scheduleAI()
        NotchService.shared.refreshPresentation()
    }

    private func makeWindow() -> NSWindow {
        let window = TexasHoldemWindow(
            contentRect: NSRect(x: 0, y: 0, width: 980, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.identifier = NSUserInterfaceItemIdentifier("TexasHoldem")
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.minSize = NSSize(width: 860, height: 600)
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(srgbRed: 9 / 255, green: 14 / 255, blue: 17 / 255, alpha: 1)
        window.contentView = NSHostingView(rootView: TexasHoldemWindowView(service: self))
        window.delegate = self
        window.onGameKey = { [weak self] key, isRepeat in
            guard let self, !self.isShowingRankings else { return false }
            return self.handleKey(key, isRepeat: isRepeat)
        }
        window.center()
        self.window = window
        return window
    }

    private func scheduleAI() {
        let hostVisible = isIslandVisible || (window?.isVisible == true && window?.isMiniaturized == false)
        guard aiTask == nil, hostVisible,
              let seat = engine.activeSeat, seat != TexasHoldemEngine.hero else { return }
        aiTask = Task { [weak self] in
            let delay = Double.random(in: 0.45...0.80)
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            self.aiTask = nil
            guard self.engine.activeSeat == seat else { return }
            var random = SystemRandomNumberGenerator()
            if let action = PokerAI.action(in: self.engine, seat: seat, using: &random) {
                self.apply(action, seat: seat)
            }
        }
    }

    private func cancelAI() {
        aiTask?.cancel()
        aiTask = nil
    }

    private func pause() {
        cancelAI()
        isShowingRankings = false
    }

    func handleKey(_ key: String, isRepeat: Bool) -> Bool {
        if isRepeat { return ["f", "c", "r", "\r", "\u{3}", " "].contains(key) }
        if engine.result != nil, ["\r", "\u{3}", " "].contains(key) {
            nextHand()
            return true
        }
        guard let legal = engine.legalActions(for: TexasHoldemEngine.hero) else { return false }
        switch key {
        case "f" where legal.canFold: act(.fold)
        case "c", " ": act(legal.canCheck ? .check : .call)
        case "r" where legal.canRaise: act(.raise(to: raiseTo))
        default: return false
        }
        return true
    }

    private func play(_ name: NSSound.Name) {
        if isSoundEnabled { NSSound(named: name)?.play() }
    }
}

private final class TexasHoldemWindow: NSWindow {
    var onGameKey: ((String, Bool) -> Bool)?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, isKeyWindow,
           event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty,
           let key = event.charactersIgnoringModifiers?.lowercased(),
           onGameKey?(key, event.isARepeat) == true { return }
        super.sendEvent(event)
    }
}

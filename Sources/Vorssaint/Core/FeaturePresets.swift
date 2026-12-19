// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The one starting point for the Features hub. Applying it installs Kris's
/// set and uninstalls anything else that is still offered. Features outside
/// that set are not offered for installation at all.
enum FeaturePreset: String, CaseIterable, Identifiable {
    case kris

    var id: String { rawValue }

    /// A clean install starts from Kris's set before any feature binding
    /// runs. Updates keep every existing availability choice, and an
    /// interrupted setup keeps the selection already applied on its purpose
    /// step.
    static func prepareFirstRunAvailability(in defaults: UserDefaults = .standard,
                                            preserving configuredKeys: Set<String> = []) {
        guard !defaults.bool(forKey: DefaultsKey.hasOnboarded),
              defaults.integer(forKey: DefaultsKey.onboardingStep) == 0
        else { return }
        let selected = FeaturePreset.kris.features
        for feature in AppFeature.allCases where !configuredKeys.contains(feature.availabilityKey) {
            defaults.set(selected.contains(feature), forKey: feature.availabilityKey)
        }
        applyRecommendedSettings(in: defaults)
    }

    /// The choices Kris actually uses, written when the preset is applied and
    /// on a clean install. Availability is handled separately; this is the
    /// shape of the features once they are on.
    static func applyRecommendedSettings(in defaults: UserDefaults = .standard) {
        for (key, value) in recommendedSettings {
            defaults.set(value, forKey: key)
        }
    }

    static let recommendedSettings: [String: Any] = [
        DefaultsKey.switcherSimpleMode: true,
        DefaultsKey.switcherTitleList: false,
        DefaultsKey.switcherIconRowMode: true,
        DefaultsKey.switcherAppearanceDelay: 150,
        DefaultsKey.menuBarIconSymbol: "rainbow",
        DefaultsKey.launchAtLoginWanted: true,
        DefaultsKey.notchEnabled: true,
        DefaultsKey.notchVolume: true,
        DefaultsKey.notchBrightness: true,
        DefaultsKey.notchKeyboardLight: true,
        DefaultsKey.notchMicrophone: true,
        DefaultsKey.notchBattery: true,
        DefaultsKey.notchAccessoriesEnabled: true,
        DefaultsKey.notchClipboard: false,
        DefaultsKey.notchCapture: true,
        DefaultsKey.notchTrackChange: true,
        DefaultsKey.notchInputSource: false,
        DefaultsKey.notchHiddenModules: "controls",
        DefaultsKey.notchModuleOrder: "music,clipboard,captures,system,notifications,scratchpad,agents,timer,controls,mixer,files,tools,calendar,camera,downloads,watch",
        DefaultsKey.notchLyricsOnline: true,
        DefaultsKey.notchKeyboardLightControlHidden: true,
        DefaultsKey.notchScratchpadControlHidden: true,
        DefaultsKey.screenshotHideVorssaintWindows: false,
        DefaultsKey.panelShowKeepAwake: false,
        DefaultsKey.panelShowControls: false,
    ]

    /// Turns off every feature the product no longer offers, including on an
    /// install that already finished setup.
    static func withdrawUnlistedFeatures(in defaults: UserDefaults = .standard) {
        for feature in AppFeature.allCases where !feature.isOffered
            && defaults.bool(forKey: feature.availabilityKey) {
            defaults.set(false, forKey: feature.availabilityKey)
        }
    }

    /// The features the preset keeps installed.
    var features: Set<AppFeature> { AppFeature.productFeatures }

    /// Enable keys switched on along with the install, so the preset's
    /// features actually work instead of arriving as more toggles to find.
    var enableKeys: [String] {
        [DefaultsKey.switcherEnabled, DefaultsKey.notchEnabled]
    }

    var symbolName: String { "star.fill" }
}

/// The honest, curated cost label each feature earns in the hub: what the
/// feature keeps alive WHILE IT IS ON. Uninstalled features load nothing at
/// all, which is the hub's own promise. Static by design — pretending to
/// measure per-feature cost live would be theater.
enum FeatureEnergyProfile: String {
    /// Nothing at rest: on-demand tools, shortcut-driven actions and
    /// system-notification listeners.
    case idle
    /// A mouse event tap (scrolls, clicks or pointer moves).
    case mouse
    /// A pointer gesture that works with either a trackpad or mouse.
    case pointer
    /// A keyboard event tap.
    case keyboard
    /// Both input taps.
    case inputs
    /// Samples or polls on an interval while active or visible.
    case periodic
}

extension AppFeature {
    var energyProfile: FeatureEnergyProfile {
        switch self {
        case .scrollInverter, .scrollHorizontal, .scrollZoom, .focusFollowsMouse, .smoothScroll, .linearScroll, .scrollSpeed, .windowMaximizer, .middleClick,
             .mouseNavigation, .mouseButtonShortcuts, .mouseClickDebounce,
             .dockPreview, .dockClick, .shelf:
            return .mouse
        case .keyboardDebounce, .finderCutPaste, .finderRename, .quitWindowProtection, .musicBlock:
            return .keyboard
        // The switcher's tap also takes clicks and scrolls, and the Super key
        // stamps its modifiers on mouse presses from a second tap.
        case .switcher, .superKey, .textSnippets, .autoQuit:
            return .inputs
        case .windowLayout:
            let edgeSnapRuns = UserDefaults.standard.bool(forKey: DefaultsKey.windowEdgeSnapEnabled)
                && !WindowEdgeSnapZone.enabledZones(
                    from: UserDefaults.standard.string(
                        forKey: DefaultsKey.windowEdgeSnapDisabledZones)
                ).isEmpty
            let pointerTapRuns = UserDefaults.standard.bool(forKey: DefaultsKey.windowGestureEnabled)
                || edgeSnapRuns
            let modifierTapRuns = UserDefaults.standard.bool(forKey: DefaultsKey.windowDirectionalEnabled)
                && UserDefaults.standard.string(forKey: DefaultsKey.windowDirectionalShortcut)
                    .flatMap(WindowDirectionalTrigger.init(storageValue:))
                    .map { if case .modifiers = $0 { return true }; return false } == true
            if modifierTapRuns { return .inputs }
            return pointerTapRuns ? .pointer : .idle
        case .radialMenu:
            // A side button or the trackpad tap on any wheel keeps an input
            // tap running; shortcut-only costs nothing at rest.
            return RadialMenuSupport.opensFromMouseOrTrackpad(
                UserDefaults.standard.data(forKey: DefaultsKey.radialMenuProfiles))
                ? .mouse : .idle
        case .notchNotifications, .notchGestures, .notchTimer, .notchQueue, .notchDownloads: return .idle
        // It reads only while something is being watched, and stops on its own.
        case .notchWatch: return .idle
        // A blink every few seconds and a visit every few minutes, both
        // drawn by Core Animation, with one timer waiting for the next visit.
        case .notchMascot: return .periodic
        case .notchAccessories: return .periodic
        // Log changes arrive as file events; a timer keeps countdowns and
        // limits current while the section is on.
        case .notch, .notchCalendar, .notchLyrics, .notchLiveEqualizer, .notchAgents: return .periodic
        case .clipboardHistory, .urlCleaner, .extraBrightness,
             .monitorCPU, .monitorGPU, .monitorMemory,
             .monitorNetwork, .monitorDisk, .monitorPower, .connectedDevices:
            return .periodic
        case .mixer:
            return UserDefaults.standard.bool(forKey: DefaultsKey.preciseVolumeRollerEnabled)
                ? .keyboard : .idle
        case .brightness:
            // Following the pointer, the overlay and a finer step answer the
            // brightness keys from a tap. Like Accessibility, the island's own
            // notices are counted under the island.
            let defaults = UserDefaults.standard
            return defaults.bool(forKey: DefaultsKey.brightnessKeysEnabled)
                || defaults.bool(forKey: DefaultsKey.brightnessOSDEnabled)
                || (defaults.bool(forKey: DefaultsKey.displayVolumeEnabled)
                    && defaults.bool(forKey: DefaultsKey.displayVolumeKeysEnabled))
                || BrightnessSupport.KeyStep.sanitized(
                    defaults.string(forKey: DefaultsKey.brightnessKeyStep)) != .standard
                ? .keyboard : .idle
        case .mouseAcceleration, .spacesOrder, .pastePlain, .finderNewFile, .soundOutputSwitcher, .audioPriority, .micMute,
             .bluetoothSleep, .keepAwake, .quickLauncher, .quickToggles, .quitApps, .colorPicker,
             .screenOCR, .cleaningMode, .mediaTools, .cleaner, .uninstaller, .homebrew, .screenshot,
             .cameraPreview, .scratchpad, .commandBar, .screenRecorder, .wallpaper, .fanControl,
             .diskImageInstaller, .killProcess, .portManager, .texasHoldem:
            return .idle
        case .appUpdates:
            // The list is on demand; only a background schedule keeps a timer.
            return AppUpdatesSupport.CheckFrequency.sanitized(
                UserDefaults.standard.string(forKey: DefaultsKey.appUpdatesCheckFrequency)) == .off
                ? .idle : .periodic
        }
    }
}

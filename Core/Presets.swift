// Les presets : ce que chaque touche devrait faire, selon la marque du clavier.
//
// Pour les claviers Apple, c'est ce qui est imprimé sur les touches. Pour les autres, c'est une supposition :
// un clavier n'annonce ni ses icônes ni l'ordre de ses touches. Tout peut être changé dans le panneau.

import Foundation

struct Preset {
    let id: String
    let name: String
    let keys: [KeyAction]      // F1 à F12

    static let all: [Preset] = [
        Preset(id: "apple", name: "Apple",
               keys: [.brightnessDown, .brightnessUp, .missionControl, .spotlight, .dictation, .doNotDisturb,
                      .previous, .play, .next, .mute, .volumeDown, .volumeUp]),
        Preset(id: "apple2015", name: "Apple (2015)",
               keys: [.brightnessDown, .brightnessUp, .missionControl, .launchpad, .plain, .plain,
                      .previous, .play, .next, .mute, .volumeDown, .volumeUp]),
        // Guide du Signature K848 et des claviers récents ; F5, F6 (éclairage) et F8 (capture) restent telles quelles.
        Preset(id: "logitech", name: "Logitech",
               keys: [.brightnessDown, .brightnessUp, .missionControl, .launchpad, .plain, .plain,
                      .dictation, .plain, .play, .mute, .volumeDown, .volumeUp]),
        // Guide des ThinkPad et du TrackPoint Keyboard II ; F4 (micro) et F7 à F12 n'ont pas d'équivalent.
        Preset(id: "lenovo", name: "ThinkPad",
               keys: [.mute, .volumeDown, .volumeUp, .plain, .brightnessDown, .brightnessUp,
                      .plain, .plain, .plain, .plain, .plain, .plain]),
        // La rangée Fn la plus courante des claviers mécaniques et multimédias sans marque.
        Preset(id: "pc", name: "PC multimedia",
               keys: [.plain, .volumeDown, .volumeUp, .mute, .plain, .previous, .play, .next,
                      .plain, .plain, .plain, .plain]),
    ]

    static func find(_ id: String) -> Preset { all.first { $0.id == id } ?? all[0] }

    /// Le preset proposé d'office.
    static func guess(for k: ConnectedKeyboard) -> Preset {
        if k.isApple { return find(k.model?.layout == .classic ? "apple2015" : "apple") }
        switch k.brand {
        case .lenovo: return find("lenovo")
        case .logitech: return find("logitech")
        case .generic: return find("pc")
        default: return find("apple")      // pas d'icônes connues : les places habituelles d'un Mac
        }
    }
}

// MARK: - ⌃ ⌥ ⌘

enum ModifierPreset: String, CaseIterable, Codable {
    case unchanged        // Ctrl = ⌃, Windows = ⌘, Alt = ⌥ (macOS par défaut)
    case macPositions     // ⌘ à côté de la barre d'espace, comme sur un Mac
    case windowsHabits    // Ctrl + C copie, comme sous Windows

    var pairs: [KeyPair] {
        let control: UInt64 = 0xE0, alt: UInt64 = 0xE2, windows: UInt64 = 0xE3
        let rightControl: UInt64 = 0xE4, rightWindows: UInt64 = 0xE7, menu: UInt64 = 0x65
        func pair(_ a: UInt64, _ b: UInt64) -> KeyPair { KeyPair(from: Usage.key(a), to: Usage.key(b)) }
        switch self {
        case .unchanged: return []
        // AltGr reste ⌥ : c'est elle qui donne @, #, { … ; Menu devient le ⌘ de droite.
        case .macPositions: return [pair(windows, alt), pair(alt, windows), pair(menu, rightWindows)]
        case .windowsHabits: return [pair(control, windows), pair(windows, control), pair(rightControl, rightWindows)]
        }
    }

    /// Sur un clavier PC, Windows et Alt sont inversées par rapport à ⌥ et ⌘.
    static func guess(for k: ConnectedKeyboard) -> ModifierPreset {
        if k.isApple || k.modifiersSetInMacOS { return .unchanged }       // déjà réglées dans macOS : ne pas inverser deux fois
        if k.name.lowercased().contains("mac") { return .unchanged }
        if k.brand == .keychron { return .unchanged }                     // interrupteur Mac / Windows sur le clavier
        if k.brand == .logitech && (k.isBluetooth || k.name.contains("Receiver")) { return .unchanged }   // s'adaptent au Mac
        return .macPositions
    }
}

// MARK: - Touches isolées

enum OtherKey: String, CaseIterable {
    case capsLock, printScreen, scrollLock, pause, insert, menu

    var code: UInt64 {
        switch self {
        case .capsLock: return Usage.key(0x39)
        case .printScreen: return Usage.key(0x46)
        case .scrollLock: return Usage.key(0x47)
        case .pause: return Usage.key(0x48)
        case .insert: return Usage.key(0x49)
        case .menu: return Usage.key(0x65)
        }
    }

    var title: String {
        switch self {
        case .capsLock: return L("Caps Lock")
        case .printScreen: return L("Print Screen")
        case .scrollLock: return L("Scroll Lock")
        case .pause: return L("Pause key")
        case .insert: return L("Insert")
        case .menu: return L("Menu key")
        }
    }

    /// Un clavier Apple n'a que Verr. maj.
    static func on(_ k: ConnectedKeyboard) -> [OtherKey] { k.isApple ? [.capsLock] : allCases }
}

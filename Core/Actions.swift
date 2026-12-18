// Ce qu'une touche peut faire. Codes HID : page d'usage dans les 32 bits de poids fort, usage dans les autres,
// comme l'attend la propriété « UserKeyMapping » (Apple, note technique TN2450).

import Foundation

enum Usage {
    static func key(_ u: UInt64) -> UInt64 { 0x07 << 32 | u }          // clavier
    static func consumer(_ u: UInt64) -> UInt64 { 0x0C << 32 | u }     // multimédia
    static func apple(_ u: UInt64) -> UInt64 { 0xFF01 << 32 | u }      // page clavier propre à Apple

    /// F1 = 0x3A … F12 = 0x45.
    static func function(_ n: Int) -> UInt64 { key(0x39 + UInt64(n)) }
}

enum BrightnessCodes: String { case standard, apple }

/// Les noms sont enregistrés dans les réglages : ne pas les renommer.
enum KeyAction: String, CaseIterable, Codable {
    case plain, nothing
    case brightnessDown, brightnessUp, missionControl, launchpad, showDesktop, spotlight, dictation, doNotDisturb
    case previous, play, next, mute, volumeDown, volumeUp
    case escape, forwardDelete, home, end, pageUp, pageDown
    case command, option, control, fn

    /// nil : la touche garde son rôle d'origine.
    func code(os: OSVersion, brightness: BrightnessCodes) -> UInt64? {
        // Dictée et Ne pas déranger ont reçu leur touche avec macOS 11.3 ; Spotlight a un code plus ancien.
        let recent = os >= OSVersion(11, 3)
        switch self {
        case .plain: return nil
        case .nothing: return Usage.key(0)
        case .brightnessDown: return brightness == .standard ? Usage.consumer(0x70) : Usage.apple(0x21)
        case .brightnessUp: return brightness == .standard ? Usage.consumer(0x6F) : Usage.apple(0x20)
        case .missionControl: return Usage.apple(0x10)
        case .showDesktop: return Usage.apple(0x11)
        case .launchpad: return Usage.apple(0x04)
        case .spotlight: return recent ? Usage.consumer(0x221) : Usage.apple(0x01)
        case .dictation: return recent ? Usage.consumer(0xCF) : nil
        case .doNotDisturb: return recent ? 0x01 << 32 | 0x9B : nil
        case .previous: return Usage.consumer(0xB4)
        case .play: return Usage.consumer(0xCD)
        case .next: return Usage.consumer(0xB3)
        case .mute: return Usage.consumer(0xE2)
        case .volumeDown: return Usage.consumer(0xEA)
        case .volumeUp: return Usage.consumer(0xE9)
        case .escape: return Usage.key(0x29)
        case .forwardDelete: return Usage.key(0x4C)
        case .home: return Usage.key(0x4A)
        case .end: return Usage.key(0x4D)
        case .pageUp: return Usage.key(0x4B)
        case .pageDown: return Usage.key(0x4E)
        case .command: return Usage.key(0xE3)
        case .option: return Usage.key(0xE2)
        case .control: return Usage.key(0xE0)
        case .fn: return 0xFF << 32 | 0x03
        }
    }

    /// SF Symbol affiché sur la touche ; vide : on écrit F5.
    var symbol: String {
        switch self {
        case .plain: return ""
        case .nothing: return "nosign"
        case .brightnessDown: return "sun.min.fill"
        case .brightnessUp: return "sun.max.fill"
        case .missionControl: return "rectangle.3.group"
        case .launchpad: return "square.grid.3x3.fill"
        case .showDesktop: return "menubar.dock.rectangle"
        case .spotlight: return "magnifyingglass"
        case .dictation: return "mic.fill"
        case .doNotDisturb: return "moon.fill"
        case .previous: return "backward.fill"
        case .play: return "playpause.fill"
        case .next: return "forward.fill"
        case .mute: return "speaker.slash.fill"
        case .volumeDown: return "speaker.wave.1.fill"
        case .volumeUp: return "speaker.wave.3.fill"
        case .escape: return "escape"
        case .forwardDelete: return "delete.right"
        case .home: return "arrow.up.left"
        case .end: return "arrow.down.right"
        case .pageUp: return "arrow.up.to.line"
        case .pageDown: return "arrow.down.to.line"
        case .command: return "command"
        case .option: return "option"
        case .control: return "control"
        case .fn: return "globe"
        }
    }

    var title: String {
        switch self {
        case .plain: return L("Unchanged")
        case .nothing: return L("Nothing")
        case .brightnessDown: return L("Brightness down")
        case .brightnessUp: return L("Brightness up")
        case .missionControl: return "Mission Control"
        case .launchpad: return "Launchpad"
        case .showDesktop: return L("Show desktop")
        case .spotlight: return "Spotlight"
        case .dictation: return L("Dictation")
        case .doNotDisturb: return L("Do Not Disturb")
        case .previous: return L("Previous track")
        case .play: return L("Play / Pause")
        case .next: return L("Next track")
        case .mute: return L("Mute")
        case .volumeDown: return L("Volume down")
        case .volumeUp: return L("Volume up")
        case .escape: return L("Escape")
        case .forwardDelete: return L("Forward delete")
        case .home: return L("Home")
        case .end: return L("End")
        case .pageUp: return L("Page Up")
        case .pageDown: return L("Page Down")
        case .command: return "⌘ Command"
        case .option: return "⌥ Option"
        case .control: return "⌃ Control"
        case .fn: return "Fn"
        }
    }
}

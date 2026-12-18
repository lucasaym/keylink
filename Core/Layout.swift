// Réglages d'un clavier et table de touches qui en résulte. Logique pure.

import Foundation

enum TopRowMode: String, Codable { case media, function }

/// Réglages d'un clavier. nil = choix automatique de KeyLink.
struct KeyboardConfig: Equatable, Codable {
    var mode: FixMode = .automatic
    var topRow: TopRowMode = .media
    var preset: String?
    var changes: [String: KeyAction] = [:]      // « 5 » : F5 modifiée par l'utilisateur
    var modifiers: ModifierPreset?
    var others: [String: KeyAction] = [:]       // clé : OtherKey.rawValue
    var swapISO = false
}

struct KeyPair: Equatable {
    let from: UInt64
    let to: UInt64
}

/// Les touches effectives d'un clavier : presets et modifications réunis.
struct KeyLayout {
    let preset: Preset
    let modifiers: ModifierPreset
    let top: [KeyAction]
    let config: KeyboardConfig

    init(_ k: ConnectedKeyboard, _ config: KeyboardConfig) {
        let chosen = config.preset.map { Preset.find($0) } ?? Preset.guess(for: k)
        preset = chosen
        modifiers = config.modifiers ?? ModifierPreset.guess(for: k)
        top = (1...12).map { config.changes[String($0)] ?? chosen.keys[$0 - 1] }
        self.config = config
    }

    /// Fn + flèches, Fn + Supprimer, Fn + Retour : macOS ne les traduit pas sur un clavier Apple inconnu.
    static let fnNavigation = [
        KeyPair(from: Usage.key(0x52), to: Usage.key(0x4B)),   // ↑ → page précédente
        KeyPair(from: Usage.key(0x51), to: Usage.key(0x4E)),   // ↓ → page suivante
        KeyPair(from: Usage.key(0x50), to: Usage.key(0x4A)),   // ← → début
        KeyPair(from: Usage.key(0x4F), to: Usage.key(0x4D)),   // → → fin
        KeyPair(from: Usage.key(0x2A), to: Usage.key(0x4C)),   // ⌫ → ⌦
        KeyPair(from: Usage.key(0x28), to: Usage.key(0x58)),   // ↩ → Entrée
    ]

    /// La table à poser à un instant donné. Fn enfoncée inverse la rangée du haut, comme sur un Mac récent.
    func mapping(_ verdict: Verdict, os: OSVersion, brightness: BrightnessCodes, fnDown: Bool) -> [KeyPair] {
        if verdict == .ignored { return [] }
        var pairs = Dictionary(modifiers.pairs.map { ($0.from, $0.to) }, uniquingKeysWith: { $1 })
        if config.swapISO {
            pairs[Usage.key(0x35)] = Usage.key(0x64)
            pairs[Usage.key(0x64)] = Usage.key(0x35)
        }
        // Un choix explicite sur une touche l'emporte sur le preset ⌃ ⌥ ⌘.
        for (name, action) in config.others {
            guard let key = OtherKey(rawValue: name), let code = action.code(os: os, brightness: brightness) else { continue }
            pairs[key.code] = code
        }
        // Clavier géré par macOS : sa rangée du haut est déjà traduite, on n'y touche pas.
        if verdict != .native {
            if (config.topRow == .media) != fnDown {
                for (i, action) in top.enumerated() {
                    if let code = action.code(os: os, brightness: brightness) { pairs[Usage.function(i + 1)] = code }
                }
            }
            if fnDown { for p in KeyLayout.fnNavigation { pairs[p.from] = p.to } }
        }
        return pairs.map { KeyPair(from: $0.key, to: $0.value) }.sorted { $0.from < $1.from }
    }
}

// Historique des versions, affiché dans « À propos ».
// Rédigé en anglais et en français ; les autres langues affichent l'anglais.

import Foundation

struct ChangelogEntry {
    let version: String
    let date: String          // AAAA-MM-JJ
    let en: [String]
    let fr: [String]
}

enum Changelog {
    static func items(_ e: ChangelogEntry) -> [String] {
        L10n.shared.code == "fr" ? e.fr : e.en
    }

    static let entries: [ChangelogEntry] = [
        ChangelogEntry(version: "0.1.0", date: "2026-12-18", en: [
            "First version: brightness, volume, playback, Mission Control, Spotlight, Dictation and Do Not Disturb keys on a Magic Keyboard newer than macOS.",
            "Keyboards from other brands too: a preset guessed from the brand, then any key can be changed.",
            "⌃ ⌥ ⌘ in Mac or Windows order, and the < and @ keys of European keyboards.",
            "Fn gives the real F1 to F12, Page Up/Down, Home, End and forward delete.",
            "Advice for this Mac, Intel or Apple silicon.",
        ], fr: [
            "Première version : touches de luminosité, volume, lecture, Mission Control, Spotlight, Dictée et Ne pas déranger sur un Magic Keyboard plus récent que macOS.",
            "Les claviers des autres marques aussi : un preset deviné d'après la marque, puis chaque touche se change.",
            "⌃ ⌥ ⌘ dans l'ordre Mac ou Windows, et les touches < et @ des claviers européens.",
            "Fn donne les vraies F1 à F12, page précédente et suivante, début, fin et suppression vers la droite.",
            "Un conseil pour ce Mac, Intel ou Apple silicon.",
        ]),
    ]
}

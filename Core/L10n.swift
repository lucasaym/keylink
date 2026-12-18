// Langues de l'interface.
//
// L'anglais est la langue source et la langue par défaut : les clés sont les phrases anglaises.
// Chaque autre langue est un fichier Resources/i18n/<code>.json : { "phrase anglaise": "traduction" }.
// Une phrase absente d'un fichier reste en anglais. Les variables s'écrivent %@ (ou %1$@, %2$@
// quand la langue change l'ordre) ; `tools/check_i18n.py` vérifie que chaque traduction garde les
// mêmes variables que l'anglais.

import Foundation

struct AppLanguage {
    let code: String         // "en", "fr", "zh-Hans"…
    let flag: String         // drapeau affiché dans le menu
    let name: String         // nom de la langue dans la langue elle-même

    var menuTitle: String { "\(flag)  \(name)" }
}

final class L10n {
    static let shared = L10n()

    static let languages: [AppLanguage] = [
        AppLanguage(code: "en", flag: "🇬🇧", name: "English"),
        AppLanguage(code: "fr", flag: "🇫🇷", name: "Français"),
    ]
    static let defaultCode = "en"
    /// Réglage spécial : la langue du système si elle est proposée, sinon l'anglais.
    static let systemSetting = "system"

    private let lock = NSLock()
    private var table: [String: String] = [:]
    private var current = "en"

    var code: String { lock.lock(); defer { lock.unlock() }; return current }
    /// Code de langue effectif pour un réglage ("system", "fr", code inconnu…).
    static func resolve(_ setting: String) -> String {
        if setting == systemSetting {
            for pref in Locale.preferredLanguages {   // ex. « fr-FR », « zh-Hans-CN », « pt-BR »
                if pref == "zh" || pref.hasPrefix("zh-CN") || pref.hasPrefix("zh-SG") { return "zh-Hans" }
                if let match = languages.first(where: { pref == $0.code || pref.hasPrefix($0.code + "-") }) {
                    return match.code
                }
            }
            return defaultCode
        }
        return languages.contains(where: { $0.code == setting }) ? setting : defaultCode
    }

    /// Charge la langue demandée (le fichier JSON est lu une seule fois par changement).
    func use(_ setting: String) {
        let c = L10n.resolve(setting)
        var t: [String: String] = [:]
        if c != L10n.defaultCode {
            if let url = Bundle.main.url(forResource: c, withExtension: "json", subdirectory: "i18n"),
               let data = try? Data(contentsOf: url),
               let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: String] {
                t = obj
            } else {
                log("langue \(c) : fichier i18n/\(c).json introuvable ou illisible, anglais utilisé")
            }
        }
        lock.lock()
        current = c
        table = t
        lock.unlock()
    }

    func text(_ key: String) -> String {
        lock.lock(); defer { lock.unlock() }
        return table[key] ?? key
    }

    /// Nombre de variables %@ / %n$@ dans une phrase.
    static func placeholderCount(_ s: String) -> Int {
        var count = 0
        var chars = Array(s.unicodeScalars)[...]
        while let i = chars.firstIndex(of: "%") {
            let rest = chars[(i + 1)...]
            if rest.first == "%" {
                chars = rest.dropFirst()
                continue
            }
            if rest.first == "@" {
                count += 1
            } else if let d = rest.firstIndex(where: { !CharacterSet.decimalDigits.contains($0) }),
                      d > rest.startIndex, rest[d] == "$", d + 1 < rest.endIndex, rest[d + 1] == "@" {
                count += 1
            }
            chars = rest
        }
        return count
    }
}

/// Marque une phrase anglaise gardée telle quelle pour être traduite plus tard avec L()
/// (l'outil de vérification des traductions la trouve ainsi).
func LKey(_ key: String) -> String { key }

/// Phrase traduite.
func L(_ key: String) -> String {
    L10n.shared.text(key)
}

/// Phrase traduite avec des variables (toutes passées en texte, %@).
/// Si une traduction n'a pas le bon nombre de variables, on retombe sur l'anglais plutôt que de planter.
func L(_ key: String, _ args: String...) -> String {
    Lv(key, args)
}

/// Même chose avec les variables dans un tableau.
func Lv(_ key: String, _ args: [String]) -> String {
    if args.isEmpty { return L10n.shared.text(key) }
    var format = L10n.shared.text(key)
    if L10n.placeholderCount(format) != args.count { format = key }
    if L10n.placeholderCount(format) != args.count { return key }
    return String(format: format, arguments: args.map { $0 as CVarArg })
}

// MARK: - Slogan

/// Une seule phrase traduite ; la partie entre [crochets], les mains neuves, est mise en valeur.
enum Tagline {
    static let key = LKey("🧟 Frankenstein-style: [brand-new hands], old body.")

    static var parts: [(text: String, highlighted: Bool)] {
        var parts: [(text: String, highlighted: Bool)] = []
        var current = ""
        for ch in L(key) {
            if ch == "[" || ch == "]" {
                if !current.isEmpty { parts.append((current, ch == "]")) }
                current = ""
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { parts.append((current, false)) }
        return parts
    }
    static var plain: String { parts.map { $0.text }.joined() }
}

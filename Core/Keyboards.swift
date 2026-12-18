// Qui a besoin de KeyLink, et pourquoi. Logique pure, sans AppKit : testée par tools/test_logic.sh.
//
// Les Magic Keyboard envoient de simples F1 à F12 : c'est macOS qui les traduit en luminosité, volume…
// Il ne le fait que si le pilote du clavier fournit une table Fn (« FnFunctionUsageMap »). Sur un macOS
// plus ancien que le clavier, cette table manque. C'est donc elle qui décide, pas la puce du Mac :
// un Mac Apple silicon resté sous macOS 14 a le même problème qu'un iMac Intel.
// La puce, elle, décide du conseil : mettre à jour quand c'est possible, garder KeyLink sinon.
//
// Un clavier d'une autre marque n'a jamais cette table : KeyLink lui applique un preset (Core/Presets.swift).

import Foundation

// MARK: - macOS et Mac

struct OSVersion: Comparable, Equatable {
    let major: Int
    let minor: Int

    init(_ major: Int, _ minor: Int = 0) { self.major = major; self.minor = minor }

    static func < (a: OSVersion, b: OSVersion) -> Bool {
        a.major != b.major ? a.major < b.major : a.minor < b.minor
    }
    /// « 15.1 », « 11.3 », « 26 ».
    var text: String { minor == 0 ? "\(major)" : "\(major).\(minor)" }
}

enum Chip: String { case intel, appleSilicon }

struct MacInfo {
    var model: String        // « iMac17,1 »
    var chip: Chip
    var os: OSVersion

    /// Les Mac Intel qui acceptent macOS 15 (liste de compatibilité d'Apple pour Sequoia).
    static let intelModelsForMacOS15: Set<String> = [
        "iMac19,1", "iMac19,2", "iMac20,1", "iMac20,2", "iMacPro1,1", "Macmini8,1", "MacPro7,1", "MacBookAir9,1",
        "MacBookPro15,1", "MacBookPro15,2", "MacBookPro15,3", "MacBookPro15,4",
        "MacBookPro16,1", "MacBookPro16,2", "MacBookPro16,3", "MacBookPro16,4",
    ]

    /// Ce Mac peut-il installer cette version de macOS ? nil : KeyLink ne le sait pas.
    func canInstall(_ wanted: OSVersion) -> Bool? {
        if os >= wanted || chip == .appleSilicon { return true }
        if wanted.major == 15 { return MacInfo.intelModelsForMacOS15.contains(model) }
        return nil
    }
}

// MARK: - Claviers Apple

enum TopRowLayout { case classic, modern }

struct AppleKeyboard {
    let product: Int
    let name: String
    let needs: OSVersion     // premier macOS qui connaît ce clavier
    let touchID: Bool
    let layout: TopRowLayout

    static let known: [AppleKeyboard] = [
        AppleKeyboard(product: 0x0267, name: "Magic Keyboard (2015)", needs: OSVersion(10, 11), touchID: false, layout: .classic),
        AppleKeyboard(product: 0x026C, name: "Magic Keyboard (2017, num. pad)", needs: OSVersion(10, 12), touchID: false, layout: .classic),
        AppleKeyboard(product: 0x029C, name: "Magic Keyboard (2021)", needs: OSVersion(11, 3), touchID: false, layout: .modern),
        AppleKeyboard(product: 0x029A, name: "Magic Keyboard (2021, Touch ID)", needs: OSVersion(11, 3), touchID: true, layout: .modern),
        AppleKeyboard(product: 0x029F, name: "Magic Keyboard (2021, num. pad)", needs: OSVersion(11, 3), touchID: true, layout: .modern),
        AppleKeyboard(product: 0x0320, name: "Magic Keyboard (USB-C)", needs: OSVersion(15, 1), touchID: false, layout: .modern),
        AppleKeyboard(product: 0x0321, name: "Magic Keyboard (USB-C, Touch ID)", needs: OSVersion(15, 1), touchID: true, layout: .modern),
        AppleKeyboard(product: 0x0322, name: "Magic Keyboard (USB-C, num. pad)", needs: OSVersion(15, 1), touchID: true, layout: .modern),
    ]

    static func find(_ product: Int) -> AppleKeyboard? { known.first { $0.product == product } }
}

// MARK: - Autres marques

/// Reconnues à leur numéro de fabricant USB (les mêmes que dans le noyau Linux, hid-ids.h).
enum Brand: String {
    case apple = "Apple", logitech = "Logitech", lenovo = "Lenovo", microsoft = "Microsoft", dell = "Dell", hp = "HP"
    case keychron = "Keychron", corsair = "Corsair", razer = "Razer", steelseries = "SteelSeries", asus = "ASUS", cherry = "Cherry"
    case generic = ""          // fabricants de puces pour claviers sans marque
    case unknown = " "

    static let vendors: [Int: Brand] = [
        0x05AC: .apple, 0x004C: .apple, 0x046D: .logitech, 0x17EF: .lenovo, 0x045E: .microsoft, 0x413C: .dell, 0x03F0: .hp,
        0x3434: .keychron, 0x1B1C: .corsair, 0x1532: .razer, 0x1038: .steelseries, 0x0B05: .asus, 0x046A: .cherry,
        0x258A: .generic, 0x1EA7: .generic,
    ]
}

/// Un clavier branché, tel que macOS le décrit (plusieurs services possibles pour un même clavier).
struct ConnectedKeyboard {
    var vendor: Int
    var product: Int
    var name: String
    var transport: String
    var builtIn: Bool
    var hasFnMap: Bool
    var services: [UInt64]
    var driver: String
    var modifiersSetInMacOS = false      // Réglages Système › Clavier › Touches de modification

    var brand: Brand { Brand.vendors[vendor] ?? .unknown }
    var isApple: Bool { brand == .apple }
    var isBluetooth: Bool { transport.contains("Bluetooth") }
    var model: AppleKeyboard? { isApple ? AppleKeyboard.find(product) : nil }
    /// Clé des réglages. Apple : le même clavier a deux fabricants (USB, Bluetooth), seul le modèle compte.
    var key: String { isApple ? String(format: "apple-%04x", product) : String(format: "%04x-%04x", vendor, product) }

    /// Claviers dont KeyLink s'occupe : externes et réels. Sont écartés les claviers virtuels (Karabiner…)
    /// et les clés de sécurité, qui se présentent comme des claviers.
    var isEligible: Bool {
        if builtIn || vendor == 0 || vendor == 0x1050 { return false }
        let n = name.lowercased()
        if n.contains("virtual") || n.contains("karabiner") { return false }
        return transport.contains("USB") || isBluetooth
    }

    /// Pour la ligne d'état : « Magic Keyboard » plutôt que « Magic Keyboard with Touch ID and Numeric Keypad ».
    var shortName: String { isApple && name.hasPrefix("Magic Keyboard") ? "Magic Keyboard" : displayName }

    var displayName: String {
        if isApple { return name.isEmpty ? (model?.name ?? "Apple Keyboard") : name }
        let maker = brand.rawValue.trimmingCharacters(in: .whitespaces)
        if name.isEmpty { return maker.isEmpty ? L("Keyboard") : maker }
        return maker.isEmpty || name.lowercased().contains(maker.lowercased()) ? name : "\(maker) \(name)"
    }
}

// MARK: - Décision

enum FixMode: String, CaseIterable, Codable { case automatic, always, never }

enum Verdict: Equatable {
    case native              // macOS sait faire : ne rien toucher
    case fix                 // clavier Apple que macOS ne connaît pas
    case adapted             // autre marque : preset appliqué
    case forced              // réparé parce que l'utilisateur le demande
    case ignored             // laissé tel quel parce que l'utilisateur le demande

    var isActive: Bool { self == .fix || self == .adapted || self == .forced }
}

func verdict(for k: ConnectedKeyboard, os: OSVersion, mode: FixMode) -> Verdict {
    switch mode {
    case .never: return .ignored
    case .always: return k.isApple ? .forced : .adapted
    case .automatic:
        if !k.isApple { return .adapted }
        if k.hasFnMap { return .native }
        // Modèle connu et macOS assez récent : on fait confiance à Apple, même si la table n'est pas visible.
        if let m = k.model, os >= m.needs { return .native }
        return .fix
    }
}

/// Ce que KeyLink conseille pour ce Mac, selon la puce et le macOS.
enum Advice: Equatable {
    case nothing                     // aucun clavier Apple à réparer
    case updateAppleSilicon(OSVersion)   // la mise à jour règle tout, Touch ID compris
    case updateIntel(OSVersion)          // la mise à jour règle la rangée du haut
    case permanent(OSVersion)            // Mac Intel bloqué avant : KeyLink reste la solution
    case unknown                     // modèle inconnu : pas de conseil de version

    var suggestsUpdate: Bool {
        switch self {
        case .updateAppleSilicon, .updateIntel: return true
        default: return false
        }
    }
}

func adviceFor(mac: MacInfo, fixed: [ConnectedKeyboard]) -> Advice {
    let fixed = fixed.filter { $0.isApple }      // aucun macOS n'apprendra les touches d'un clavier d'une autre marque
    if fixed.isEmpty { return .nothing }
    guard let wanted = fixed.compactMap({ $0.model?.needs }).max(), wanted > mac.os else { return .unknown }
    if mac.chip == .appleSilicon { return .updateAppleSilicon(wanted) }
    switch mac.canInstall(wanted) {
    case .some(true): return .updateIntel(wanted)
    case .some(false): return .permanent(wanted)
    case .none: return .unknown
    }
}

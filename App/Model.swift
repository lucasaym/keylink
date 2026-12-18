// L'état montré par le panneau. Le moteur (Engine.swift) le remplit et exécute les demandes :
// le panneau ne connaît ni IOKit ni AppKit, ce qui permet aussi de l'afficher avec des données fictives.

import Foundation
import SwiftUI

/// Réglages enregistrés.
struct Settings: Equatable {
    var enabled = true
    var fnSwitches = false            // demande l'autorisation Surveillance de l'entrée : choix explicite
    var brightness: BrightnessCodes = .standard
    var keyboards: [String: KeyboardConfig] = [:]   // par modèle de clavier

    func config(for k: ConnectedKeyboard) -> KeyboardConfig { keyboards[k.key] ?? KeyboardConfig() }

    static func load(_ d: UserDefaults = .standard) -> Settings {
        var s = Settings()
        if d.object(forKey: "enabled") != nil { s.enabled = d.bool(forKey: "enabled") }
        s.fnSwitches = d.bool(forKey: "fnSwitches")
        s.brightness = BrightnessCodes(rawValue: d.string(forKey: "brightness") ?? "") ?? .standard
        if let data = d.data(forKey: "keyboards"),
           let saved = try? JSONDecoder().decode([String: KeyboardConfig].self, from: data) { s.keyboards = saved }
        return s
    }

    func save(_ d: UserDefaults = .standard) {
        d.set(enabled, forKey: "enabled")
        d.set(fnSwitches, forKey: "fnSwitches")
        d.set(brightness.rawValue, forKey: "brightness")
        if let data = try? JSONEncoder().encode(keyboards) { d.set(data, forKey: "keyboards") }
    }
}

/// Un clavier, la décision de KeyLink et le résultat.
struct KeyboardStatus: Identifiable {
    var keyboard: ConnectedKeyboard
    var verdict: Verdict
    var refused = false               // macOS a refusé la table de touches
    var id: String { keyboard.key }
    var displayName: String { keyboard.displayName }
}

final class KeyLinkModel: ObservableObject {
    @Published var settings: Settings { didSet { if settings != oldValue { onSettings?(settings) } } }
    @Published var mac: MacInfo
    @Published var keyboards: [KeyboardStatus] = []
    @Published var selected: String?        // clavier affiché dans les sections Rangée du haut et Touches
    @Published var editedKey = 1            // touche F choisie dans la rangée
    @Published var fnAllowed = false
    @Published var launchAtLogin = false
    @Published var openSection = "" { didSet { onOpenSection?(openSection) } }
    @Published var showAbout = false
    @Published var notice: String?
    @Published var language = L10n.defaultCode

    var onSettings: ((Settings) -> Void)?
    var onOpenSection: ((String) -> Void)?
    var onLaunchAtLogin: ((Bool) -> Void)?
    var onLanguage: ((String) -> Void)?
    var onAllowFn: (() -> Void)?
    var onSoftwareUpdate: (() -> Void)?
    var onExport: (() -> Void)?
    var onLogs: (() -> Void)?
    var onQuit: (() -> Void)?

    private var noticeWork: DispatchWorkItem?

    init(settings: Settings, mac: MacInfo) {
        self.settings = settings
        self.mac = mac
    }

    // MARK: Lecture

    var active: [KeyboardStatus] { keyboards.filter { $0.verdict.isActive } }
    var working: Bool { settings.enabled && active.contains { !$0.refused } }
    var refused: Bool { settings.enabled && active.contains { $0.refused } }
    /// Le clavier affiché : celui qu'on a choisi, sinon le premier dont KeyLink s'occupe.
    var current: KeyboardStatus? { keyboards.first { $0.id == selected } ?? active.first ?? keyboards.first }
    var advice: Advice { adviceFor(mac: mac, fixed: active.map { $0.keyboard }) }

    func layout(_ k: ConnectedKeyboard) -> KeyLayout { KeyLayout(k, settings.config(for: k)) }

    enum Light { case good, idle, off, problem }
    var light: Light {
        if !settings.enabled { return .off }
        if refused { return .problem }
        return keyboards.isEmpty ? .idle : .good
    }
    var statusTitle: String {
        if !settings.enabled { return L("Paused") }
        if refused { return L("macOS refused the fix") }
        guard let k = current else { return L("Waiting for a keyboard") }
        switch k.verdict {
        case .fix, .forced: return L("Fixing %@", k.keyboard.shortName)
        case .adapted: return L("%@ adapted", k.keyboard.shortName)
        case .native: return L("Nothing to fix")
        case .ignored: return L("%@ left as is", k.keyboard.shortName)
        }
    }

    // MARK: Actions

    func toggleSection(_ id: String) { openSection = openSection == id ? "" : id }

    /// Change les réglages d'un clavier ; revenir à tout automatique efface son entrée.
    func edit(_ k: ConnectedKeyboard, _ change: (inout KeyboardConfig) -> Void) {
        var config = settings.config(for: k)
        change(&config)
        settings.keyboards[k.key] = config == KeyboardConfig() ? nil : config
    }

    func setFnSwitches(_ on: Bool) {
        settings.fnSwitches = on
        if on && !fnAllowed { onAllowFn?() }
    }

    func setLaunchAtLogin(_ on: Bool) {
        launchAtLogin = on
        onLaunchAtLogin?(on)
    }

    func setLanguage(_ setting: String) {
        L10n.shared.use(setting)
        onLanguage?(setting)
        language = setting      // en dernier : le panneau se redessine avec la nouvelle langue déjà chargée
    }

    func flash(_ text: String) {
        notice = text
        noticeWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.notice = nil }
        noticeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: work)
    }
}

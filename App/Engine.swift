// Le moteur : surveille les claviers, décide (Core/Keyboards.swift), pose les tables de touches (HID/KLHID.c).
// Tout se passe sur le fil principal.

import AppKit

final class Engine {
    private static weak var current: Engine?     // les rappels C ne peuvent rien capturer

    let model: KeyLinkModel
    private var mapped: [UInt64: Set<UInt64>] = [:]   // par service, les touches que KeyLink a modifiées
    private var fnDown = false
    private var fnDevices: [UInt32] = []         // claviers dont on écoute la touche Fn
    private var scans: [DispatchWorkItem] = []

    init(model: KeyLinkModel) {
        self.model = model
        Engine.current = self
    }

    func start() {
        model.onSettings = { [weak self] settings in
            settings.save()
            self?.settingsChanged()
        }
        scan()
        KLWatchDevices { Engine.current?.devicesChanged() }
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.devicesChanged() }
        }
    }

    /// Retire les tables posées : KeyLink fermé, le clavier redevient comme avant.
    func stop() {
        stopFn()
        for service in mapped.keys { setMap(service, []) }
        mapped = [:]
        log("arrêt : tables retirées")
    }

    // MARK: - Claviers

    /// Un branchement prend un instant (le pilote s'attache après le périphérique) : deux passages.
    private func devicesChanged() {
        scans.forEach { $0.cancel() }
        scans = [0.4, 2.0].map { delay in
            let work = DispatchWorkItem { [weak self] in self?.scan() }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            return work
        }
    }

    static func connectedKeyboards() -> [ConnectedKeyboard] {
        let raw = (KLCopyKeyboards() as NSArray) as? [[String: Any]] ?? []
        var list: [ConnectedKeyboard] = []
        for d in raw {
            let id = (d["id"] as? NSNumber)?.uint64Value ?? 0
            var k = ConnectedKeyboard(vendor: (d["vendor"] as? NSNumber)?.intValue ?? 0,
                                      product: (d["product"] as? NSNumber)?.intValue ?? 0,
                                      name: d["name"] as? String ?? "",
                                      transport: d["transport"] as? String ?? "",
                                      builtIn: (d["builtIn"] as? NSNumber)?.boolValue ?? false,
                                      hasFnMap: (d["fnMap"] as? NSNumber)?.boolValue ?? false,
                                      services: [id], driver: d["driver"] as? String ?? "")
            k.modifiersSetInMacOS = modifiersSet(vendor: k.vendor, product: k.product)
            // Un même clavier peut apparaître plusieurs fois (plusieurs interfaces, ou câble et Bluetooth).
            if let i = list.firstIndex(where: { $0.vendor == k.vendor && $0.product == k.product }) {
                list[i].services.append(id)
                list[i].hasFnMap = list[i].hasFnMap || k.hasFnMap
            } else {
                list.append(k)
            }
        }
        return list
    }

    /// L'utilisateur a-t-il déjà réglé ⌃ ⌥ ⌘ de ce clavier dans macOS ? (Réglages Système › Clavier)
    private static func modifiersSet(vendor: Int, product: Int) -> Bool {
        let key = "com.apple.keyboard.modifiermapping.\(vendor)-\(product)-0" as CFString
        let value = CFPreferencesCopyValue(key, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
        return (value as? [Any])?.isEmpty == false
    }

    func scan() {
        let before = model.keyboards.map { "\($0.keyboard.services) \($0.verdict)" }
        var seen: Set<String> = []
        model.keyboards = Engine.connectedKeyboards()
            .filter { $0.isEligible && seen.insert($0.key).inserted }
            .map { KeyboardStatus(keyboard: $0, verdict: verdict(for: $0, os: model.mac.os, mode: model.settings.config(for: $0).mode)) }
        if model.keyboards.map({ "\($0.keyboard.services) \($0.verdict)" }) != before {
            for k in model.keyboards {
                log("clavier \(k.keyboard.key) « \(k.displayName) » \(k.keyboard.transport), pilote \(k.keyboard.driver), table Fn \(k.keyboard.hasFnMap ? "présente" : "absente") → \(k.verdict), preset \(model.layout(k.keyboard).preset.id), ⌃⌥⌘ \(model.layout(k.keyboard).modifiers)")
            }
            if model.keyboards.isEmpty { log("aucun clavier externe") }
        }
        updateFn()
        apply()
    }

    private func settingsChanged() {
        for i in model.keyboards.indices {
            let k = model.keyboards[i].keyboard
            model.keyboards[i].verdict = verdict(for: k, os: model.mac.os, mode: model.settings.config(for: k).mode)
        }
        log("réglages : \(model.settings)")
        updateFn()
        apply()
    }

    // MARK: - Tables de touches

    private func apply() {
        for i in model.keyboards.indices {
            let k = model.keyboards[i]
            let pairs = !model.settings.enabled ? [] : model.layout(k.keyboard)
                .mapping(k.verdict, os: model.mac.os, brightness: model.settings.brightness, fnDown: fnDown && k.keyboard.isApple)
            var refused = false
            for service in k.keyboard.services where !pairs.isEmpty || mapped[service] != nil {
                mapped[service, default: []].formUnion(pairs.map { $0.from })
                let result = setMap(service, pairs)
                refused = refused || (!pairs.isEmpty && result == 0)      // 0 : KLMappingFailed
            }
            if model.keyboards[i].refused != refused {
                model.keyboards[i].refused = refused
                log("clavier \(k.keyboard.key) : table \(refused ? "refusée" : "acceptée")")
            }
        }
    }

    @discardableResult
    private func setMap(_ service: UInt64, _ pairs: [KeyPair]) -> Int32 {
        let flat = pairs.flatMap { [$0.from, $0.to] }
        let managed = Array(mapped[service] ?? [])     // les réglages hidutil faits ailleurs, sur d'autres touches, restent
        return KLSetMapping(service, flat, Int32(pairs.count), managed, Int32(managed.count))
    }

    // MARK: - Touche Fn

    var inputAccess: Int { Int(KLInputAccess()) }     // 0 accordée, 1 refusée, 2 jamais demandée

    func refreshAccess() {
        let allowed = inputAccess == 0
        if model.fnAllowed != allowed { model.fnAllowed = allowed }
        updateFn()
    }

    func requestFnAccess() {
        if inputAccess == 2 { KLRequestInputAccess() } else { SystemSettings.openInputMonitoring() }
    }

    private func updateFn() {
        let wanted = model.settings.enabled && model.settings.fnSwitches && inputAccess == 0
            ? model.active.filter { $0.keyboard.isApple }.flatMap { [UInt32($0.keyboard.vendor), UInt32($0.keyboard.product)] } : []
        guard wanted != fnDevices else { return }
        stopFn()
        guard !wanted.isEmpty else { return }
        let error = KLFnStart(wanted, Int32(wanted.count / 2)) { down in Engine.current?.fnChanged(down) }
        fnDevices = wanted
        log("touche Fn : écoute de \(wanted.count / 2) clavier(s)" + (error == 0 ? "" : String(format: ", erreur 0x%08x", UInt32(bitPattern: error))))
    }

    private func stopFn() {
        guard !fnDevices.isEmpty else { return }
        KLFnStop()
        fnDevices = []
        fnDown = false
    }

    private func fnChanged(_ down: Bool) {
        guard down != fnDown else { return }
        fnDown = down
        apply()
    }
}

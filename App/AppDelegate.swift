// KeyLink — app de barre de menus.
//
//   KeyLink.app/Contents/MacOS/KeyLink --diagnose    décrit les claviers dans le Terminal, sans rien changer

import AppKit
import Combine

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = KeyLinkModel(settings: Settings.load(), mac: AppInfo.mac)
    private lazy var engine = Engine(model: model)
    private var statusBar: StatusBarController?
    private var watch: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let me = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: AppInfo.bundleID)
        if others.contains(where: { $0.processIdentifier != me }) { exit(0) }   // déjà ouvert

        Log.shared.setup(role: "KeyLink")
        let defaults = UserDefaults.standard
        let language = defaults.string(forKey: "language") ?? L10n.systemSetting
        L10n.shared.use(language)
        model.language = language
        model.openSection = defaults.string(forKey: "openSection") ?? "keyboards"
        LoginItem.repair()
        model.launchAtLogin = LoginItem.isOn
        connect(defaults)

        let bar = StatusBarController(model: model)
        statusBar = bar
        bar.willOpen = { [weak self] in
            self?.engine.refreshAccess()
            self?.model.launchAtLogin = LoginItem.isOn
        }
        watch = model.objectWillChange.receive(on: DispatchQueue.main).sink { [weak bar] _ in
            bar?.refresh()
        }

        engine.start()
        engine.refreshAccess()
        if !defaults.bool(forKey: "welcomed") {       // premier lancement : on montre où est l'app
            defaults.set(true, forKey: "welcomed")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { bar.showPanel() }
        }
    }

    private func connect(_ defaults: UserDefaults) {
        model.onOpenSection = { defaults.set($0, forKey: "openSection") }
        model.onLanguage = { defaults.set($0, forKey: "language") }
        model.onLaunchAtLogin = { [weak self] on in
            if let problem = LoginItem.set(on) {
                self?.model.flash(problem)
                self?.model.launchAtLogin = LoginItem.isOn
            }
        }
        model.onAllowFn = { [weak self] in self?.engine.requestFnAccess() }
        model.onSoftwareUpdate = { SystemSettings.openSoftwareUpdate() }
        model.onLogs = { NSWorkspace.shared.open(Log.directory) }
        model.onExport = { [weak self] in
            guard let self = self else { return }
            let text = Diagnostics.summary(settings: self.model.settings, inputAccess: self.engine.inputAccess)
            self.model.flash(Diagnostics.export(text) ?? L("Diagnostics saved to the Desktop."))
        }
        model.onQuit = { NSApp.terminate(nil) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine.stop()
    }
}

@main
@MainActor
enum KeyLinkApp {
    private static let delegate = AppDelegate()      // NSApplication ne retient pas son délégué

    static func main() {
        if CommandLine.arguments.contains("--diagnose") {
            print(Diagnostics.summary(settings: Settings.load(), inputAccess: Int(KLInputAccess())))
            return
        }
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

// Ce qui touche à macOS hors clavier : réglages système, ouverture de session, diagnostics.

import AppKit
import SwiftUI

/// L'icône de l'app dans le panneau.
struct AppIconImage: View {
    let size: CGFloat
    var body: some View {
        Image(nsImage: NSApp.applicationIconImage).resizable().interpolation(.high).frame(width: size, height: size)
    }
}

enum SystemSettings {
    static func openInputMonitoring() { open("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") }

    static func openSoftwareUpdate() {
        if #available(macOS 13.0, *) {
            open("x-apple.systempreferences:com.apple.Software-Update-Settings.extension")
        } else {
            open("x-apple.systempreferences:com.apple.preferences.softwareupdate")
        }
    }

    private static func open(_ address: String) {
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}

/// ~/Library/LaunchAgents/com.lucasaymard.keylink.plist : pris en compte à la prochaine ouverture de session,
/// avec relance après un plantage (mais pas après « Quitter »). Marche de la même façon sur macOS 12 et après.
enum LoginItem {
    static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(AppInfo.bundleID).plist")
    }
    static var isOn: Bool { FileManager.default.fileExists(atPath: url.path) }

    /// Retourne un message si quelque chose a échoué.
    static func set(_ on: Bool) -> String? {
        do {
            if !on {
                if isOn { try FileManager.default.removeItem(at: url) }
                log("ouverture de session : agent retiré")
                return nil
            }
            guard let exe = Bundle.main.executablePath else { return L("App path not found") }
            let plist: [String: Any] = [
                "Label": AppInfo.bundleID,
                "ProgramArguments": [exe],
                "RunAtLoad": true,
                "KeepAlive": ["SuccessfulExit": false],
                "LimitLoadToSessionType": "Aqua",
                "ProcessType": "Interactive",
                "ThrottleInterval": 5,
            ]
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: url, options: .atomic)
            log("ouverture de session : agent installé (\(exe))")
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// L'app a pu être déplacée depuis : l'agent doit pointer vers la bonne copie.
    static func repair() {
        guard isOn, let exe = Bundle.main.executablePath, let data = try? Data(contentsOf: url),
              let plist = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any],
              (plist["ProgramArguments"] as? [String])?.first != exe else { return }
        _ = set(true)
    }
}

enum Diagnostics {
    /// Tous les claviers, y compris ceux que KeyLink ignore. Aucune frappe, aucun numéro de série.
    static func summary(settings: Settings, inputAccess: Int) -> String {
        let mac = AppInfo.mac
        var lines = [
            "KeyLink \(AppInfo.version)",
            "Mac: \(mac.model), \(mac.chip.rawValue), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)",
            "Input Monitoring: \(["granted", "denied", "never asked"].indices.contains(inputAccess) ? ["granted", "denied", "never asked"][inputAccess] : "?")",
            "Open at login: \(LoginItem.isOn)",
            "Settings: \(settings)",
            "",
        ]
        let keyboards = Engine.connectedKeyboards()
        if keyboards.isEmpty { lines.append("No keyboard found.") }
        for k in keyboards {
            lines.append("Keyboard \"\(k.name)\"")
            lines.append(String(format: "  vendor 0x%04x, product 0x%04x, %@", k.vendor, k.product, k.transport))
            lines.append("  model: \(k.model?.name ?? "unknown to KeyLink"), driver: \(k.driver), built-in: \(k.builtIn)")
            lines.append("  Fn table in macOS: \(k.hasFnMap ? "yes" : "NO")")
            if k.isEligible {
                let layout = KeyLayout(k, settings.config(for: k))
                lines.append("  verdict: \(verdict(for: k, os: mac.os, mode: settings.config(for: k).mode))")
                lines.append("  preset: \(layout.preset.id), modifiers: \(layout.modifiers), set in macOS: \(k.modifiersSetInMacOS)")
                lines.append("  keys: \(layout.top.map { $0.rawValue }.joined(separator: " "))")
            } else {
                lines.append("  verdict: built-in, virtual or security key, left alone")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Un zip sur le Bureau (ou dans le dossier des journaux si le Bureau est refusé).
    static func export(_ summary: String) -> String? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let name = "KeyLink Diagnostics \(f.string(from: Date()))"
        let work = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            try summary.write(to: work.appendingPathComponent("diagnostics.txt"), atomically: true, encoding: .utf8)
            try Log.shared.tail(maxBytes: 4 * 1024 * 1024)
                .write(to: work.appendingPathComponent("KeyLink.log"), atomically: true, encoding: .utf8)
        } catch {
            return error.localizedDescription
        }
        let desktop = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
        for folder in [desktop, Log.directory] {
            let zip = folder.appendingPathComponent(name + ".zip")
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            p.arguments = ["-c", "-k", "--keepParent", work.path, zip.path]
            p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { continue }
            p.waitUntilExit()
            if p.terminationStatus == 0 {
                NSWorkspace.shared.activateFileViewerSelecting([zip])
                try? FileManager.default.removeItem(at: work)
                return nil
            }
            log("diagnostics : échec vers \(folder.path)")
        }
        NSWorkspace.shared.activateFileViewerSelecting([work])
        return L("The zip could not be written: here are the files.")
    }
}

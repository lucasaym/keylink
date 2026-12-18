// L'icône de la barre de menus : clic = panneau, clic droit = l'essentiel.

import AppKit
import SwiftUI

@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let model: KeyLinkModel
    var willOpen: (() -> Void)?

    init(model: KeyLinkModel) {
        self.model = model
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        let hosting = NSHostingController(rootView: PanelView(model: model))
        if #available(macOS 13.0, *) { hosting.sizingOptions = [] }   // taille fixe : jamais de redimensionnement
        popover.contentViewController = hosting
        popover.contentSize = PanelView.size
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        if let button = statusItem.button {
            let icon = Bundle.main.image(forResource: "StatusIcon")
                ?? NSImage(systemSymbolName: "keyboard", accessibilityDescription: AppInfo.name)
            icon?.isTemplate = true
            icon?.size = NSSize(width: 18, height: 18)
            button.image = icon
            button.target = self
            button.action = #selector(StatusBarController.clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        refresh()
    }

    /// Atténuée tant qu'aucun clavier n'est réparé.
    func refresh() {
        statusItem.button?.appearsDisabled = !model.working
        statusItem.button?.toolTip = "\(AppInfo.name) — \(model.statusTitle)"
    }

    @objc private func clicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showQuickMenu()
        } else if popover.isShown {
            popover.performClose(nil)
        } else {
            showPanel()
        }
    }

    func showPanel() {
        guard let button = statusItem.button else { return }
        willOpen?()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func showQuickMenu() {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector, _ key: String = "") {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            menu.addItem(item)
        }
        add(model.settings.enabled ? L("Pause KeyLink") : L("Resume KeyLink"), #selector(StatusBarController.quickToggle))
        if let k = model.current?.keyboard {
            add(model.settings.config(for: k).topRow == .media ? L("Switch the top row to F1 to F12")
                : L("Switch the top row to brightness, volume…"), #selector(StatusBarController.quickTopRow))
        }
        menu.addItem(.separator())
        add(L("Quit KeyLink"), #selector(StatusBarController.quickQuit), "q")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func quickToggle() { model.settings.enabled.toggle() }
    @objc private func quickTopRow() {
        guard let k = model.current?.keyboard else { return }
        model.edit(k) { $0.topRow = $0.topRow == .media ? .function : .media }
    }
    @objc private func quickQuit() { model.onQuit?() }

    func popoverDidClose(_ notification: Notification) {
        model.notice = nil
        model.showAbout = false
    }
}

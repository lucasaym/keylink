// Panneau de la barre de menus (SwiftUI dans un NSPopover), repris d'iMacLink, en vert.
//
// Compilable avec les seuls Command Line Tools, dès macOS 12 : pas de @State, de macros ni de ViewThatFits.
// Tout l'état vit dans KeyLinkModel.

import SwiftUI

let brandGreen = Color(red: 0.18, green: 0.72, blue: 0.44)
let brandDeep = Color(red: 0.04, green: 0.53, blue: 0.35)
let brandGradient = LinearGradient(colors: [brandGreen, brandDeep], startPoint: .topLeading, endPoint: .bottomTrailing)

// MARK: - Briques d'interface
//
// Le panneau a une taille fixe (PanelView.size) : il ne se redimensionne jamais, il défile à l'intérieur.

struct Card<Content: View>: View {
    var minHeight: CGFloat? = nil
    let content: Content
    init(minHeight: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.minHeight = minHeight
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 7) { content }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.055)))
    }
}

struct SectionCard<Content: View>: View {
    @ObservedObject var model: KeyLinkModel
    let id: String
    let icon: String
    let title: String
    let summary: String
    let content: Content

    init(model: KeyLinkModel, id: String, icon: String, title: String, summary: String,
         @ViewBuilder content: () -> Content) {
        self.model = model; self.id = id; self.icon = icon; self.title = title; self.summary = summary
        self.content = content()
    }

    var isOpen: Bool { model.openSection == id }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { withAnimation(.easeInOut(duration: 0.15)) { model.toggleSection(id) } }) {
                HStack(spacing: 10) {
                    IconBadge(symbol: icon)
                    Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1).layoutPriority(1)
                    Spacer(minLength: 6)
                    if !isOpen {
                        Text(summary).font(.system(size: 12)).foregroundColor(.secondary)
                            .lineLimit(1).truncationMode(.tail)
                    }
                    Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.secondary)
                        .frame(width: 12)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isOpen {
                VStack(alignment: .leading, spacing: 11) { content }
                    .padding(.top, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.055)))
        .id(id)   // repère pour faire défiler jusqu'à la section ouverte
    }
}

struct IconBadge: View {
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 22, height: 22)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(brandGradient))
    }
}

struct ValueRow: View {
    let label: String
    let value: String
    var detail: String = ""
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).font(.system(size: 12)).foregroundColor(.secondary)
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(width: 96, alignment: .leading)
            Text(value).font(.system(size: 12, weight: .medium)).monospacedDigit()
                .lineLimit(1).truncationMode(.middle)
            if !detail.isEmpty {
                Text(detail).font(.system(size: 11)).foregroundColor(.secondary).monospacedDigit()
                    .lineLimit(1).truncationMode(.tail)
            }
            Spacer(minLength: 0)
        }
    }
}

struct ToggleRow: View {
    let title: String
    var detail: String = ""
    let isOn: Binding<Bool>
    var enabled = true
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                if !detail.isEmpty {
                    Text(detail).font(.system(size: 11)).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Toggle("", isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }
}

/// Un choix : menu déroulant de largeur fixe à droite du titre, ou boutons segmentés sous le titre.
struct PickerRow<Value: Hashable>: View {
    let title: String
    let selection: Binding<Value>
    let options: [(Value, String)]
    var segmented = false
    var enabled = true

    var body: some View {
        Group {
            if segmented {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                    picker.pickerStyle(.segmented)
                }
            } else {
                HStack(spacing: 10) {
                    Text(title).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    picker.pickerStyle(.menu).frame(width: 178, alignment: .trailing)
                }
            }
        }
        .controlSize(.small)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }

    private var picker: some View {
        Picker("", selection: selection) {
            ForEach(options.indices, id: \.self) { i in
                Text(options[i].1).tag(options[i].0)
            }
        }
        .labelsHidden()
    }
}

struct Note: View {
    let text: String
    var color: Color = .secondary
    var body: some View {
        Text(text).font(.system(size: 11)).foregroundColor(color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Banner: View {
    let symbol: String
    let text: String
    let button: String
    let action: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundColor(.orange).font(.system(size: 14, weight: .semibold))
            Text(text).font(.system(size: 11.5)).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(button, action: action).controlSize(.small)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.orange.opacity(0.14)))
    }
}

struct SmallButton: View {
    let title: String
    let symbol: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 12)).lineLimit(1)
            }
        }
        .controlSize(.small)
    }
}

/// Deux boutons côte à côte ; le texte rétrécit un peu plutôt que de déborder.
struct ButtonPair: View {
    let first: SmallButton
    let second: SmallButton
    var body: some View {
        HStack(spacing: 8) { first; second; Spacer(minLength: 0) }
            .minimumScaleFactor(0.75)
    }
}

/// Le slogan, partie mise en valeur en vert.
struct TaglineText: View {
    var size: CGFloat = 11
    /// Sans ce champ, SwiftUI croit la vue inchangée après un changement de langue et garde l'ancienne.
    var lang = L10n.shared.code
    var body: some View {
        Tagline.parts.reduce(Text(verbatim: "")) { acc, part in
            acc + Text(verbatim: part.text)
                .font(.system(size: size, weight: part.highlighted ? .semibold : .regular).italic())
                .foregroundColor(part.highlighted ? brandGreen : .secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// La rangée du haut telle qu'elle fonctionne en ce moment : en vert, les touches posées par KeyLink.
/// Avec `onPick`, un clic sur une touche la choisit pour la modifier.
struct TopRowStrip: View {
    let keys: [KeyAction]
    let mode: TopRowMode
    let lit: Bool
    var picked: Int?
    var onPick: ((Int) -> Void)?

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...12, id: \.self) { n in
                if let pick = onPick {
                    Button(action: { pick(n) }) { cap(n) }.buttonStyle(.plain).help(keys[n - 1].title)
                } else {
                    cap(n)
                }
            }
        }
    }

    private func cap(_ n: Int) -> some View {
        let action = keys[n - 1]
        // Pendant le choix des touches, on montre toujours leur rôle, même si la rangée est réglée sur F1 à F12.
        let media = (mode == .media || onPick != nil) && action != .plain
        return VStack(spacing: 2) {
            if media {
                Image(systemName: action.symbol).font(.system(size: 9.5, weight: .semibold)).frame(height: 12)
                Text(verbatim: "F\(n)").font(.system(size: 7.5, weight: .medium)).opacity(0.75)
            } else {
                Text(verbatim: "F\(n)").font(.system(size: 10, weight: .semibold))
            }
        }
        .foregroundColor(lit && media ? .white : .secondary)
        .frame(maxWidth: .infinity)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(lit && media ? AnyShapeStyle(brandGradient) : AnyShapeStyle(Color.primary.opacity(0.08))))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .stroke(Color.primary.opacity(picked == n ? 0.85 : 0), lineWidth: 2))
        .contentShape(Rectangle())
    }
}

// MARK: - Panneau

struct PanelView: View {
    @ObservedObject var model: KeyLinkModel

    static let size = CGSize(width: 380, height: 640)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if model.showAbout {
                AboutView(model: model)
            } else {
                banners
                statusCard
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 8) {
                            keyboardsSection
                            topRowSection
                            keysSection
                            macSection
                            advancedSection
                        }
                        .padding(.bottom, 6)
                    }
                    // Une section ouverte en bas de liste remonte d'elle-même.
                    .onChange(of: model.openSection) { id in
                        guard !id.isEmpty else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                            withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .top) }
                        }
                    }
                }
            }
            footer
        }
        .padding(14)
        .frame(width: PanelView.size.width, height: PanelView.size.height, alignment: .top)
        .overlay(alignment: .bottom) { noticeToast }
        .tint(brandGreen)
    }

    // MARK: En-tête

    private var lightColor: Color {
        switch model.light {
        case .good: return .green
        case .idle: return .orange
        case .problem: return .red
        case .off: return .secondary
        }
    }

    private var header: some View {
        HStack(spacing: 11) {
            AppIconImage(size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: AppInfo.name).font(.system(size: 16, weight: .bold))
                HStack(spacing: 6) {
                    Circle().fill(lightColor).frame(width: 7, height: 7)
                    Text(model.statusTitle).font(.system(size: 11.5)).foregroundColor(.secondary)
                        .lineLimit(1).truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: { model.settings.enabled.toggle() }) {
                Image(systemName: "power")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(model.settings.enabled
                        ? AnyShapeStyle(brandGradient) : AnyShapeStyle(Color.gray.opacity(0.55))))
            }
            .buttonStyle(.plain)
            .help(model.settings.enabled ? L("Pause KeyLink") : L("Resume KeyLink"))
        }
    }

    /// Un seul bandeau à la fois, le plus important d'abord.
    @ViewBuilder private var banners: some View {
        if model.refused {
            Banner(symbol: "exclamationmark.triangle.fill",
                   text: L("macOS refused the key table. Export the diagnostics to find out why."),
                   button: L("Export…")) { model.onExport?() }
        } else if model.settings.enabled && model.settings.fnSwitches && !model.fnAllowed {
            Banner(symbol: "globe",
                   text: L("For the Fn key, allow KeyLink in Input Monitoring, then reopen it."),
                   button: L("Settings…")) { model.onAllowFn?() }
        } else if model.working && !model.launchAtLogin {
            Banner(symbol: "arrow.clockwise",
                   text: L("macOS forgets the fix when it restarts. Open KeyLink at login?"),
                   button: L("Turn On")) { model.setLaunchAtLogin(true) }
        }
    }

    /// Message temporaire posé par-dessus le bas du panneau : il ne pousse rien.
    @ViewBuilder private var noticeToast: some View {
        if let n = model.notice {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill").foregroundColor(brandGreen)
                Text(n).font(.system(size: 11.5)).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.regularMaterial))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(brandGreen.opacity(0.5), lineWidth: 1))
            .padding(.horizontal, 14)
            .padding(.bottom, 74)
        }
    }

    // MARK: État

    private var chipName: String { model.mac.chip == .intel ? "Intel" : "Apple silicon" }

    private var statusCard: some View {
        Card {
            if let k = model.current {
                ValueRow(label: L("Keyboard"), value: k.keyboard.model?.name ?? k.displayName)
                ValueRow(label: "macOS", value: "\(model.mac.os.text) (\(chipName))", detail: needsDetail(k))
                ValueRow(label: L("Top row"), value: topRowState(k))
                if k.keyboard.model?.touchID == true {
                    ValueRow(label: "Touch ID", value: touchIDState(k))
                }
            } else {
                Text(L("Plug in a keyboard or pair it in Bluetooth settings, Apple or not: KeyLink spots it by itself."))
                    .font(.system(size: 12)).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ValueRow(label: "macOS", value: "\(model.mac.os.text) (\(chipName))")
            }
            if let k = model.current {
                TopRowStrip(keys: model.layout(k.keyboard).top, mode: model.settings.config(for: k.keyboard).topRow,
                            lit: model.settings.enabled && k.verdict.isActive && !k.refused)
            }
        }
    }

    private func needsDetail(_ k: KeyboardStatus) -> String {
        guard let m = k.keyboard.model, model.mac.os < m.needs else { return "" }
        return L("made for %@+", m.needs.text)
    }

    private func topRowState(_ k: KeyboardStatus) -> String {
        if k.verdict == .native { return L("Handled by macOS") }
        if k.refused { return L("Refused by macOS") }
        if !k.verdict.isActive || !model.settings.enabled { return L("Left as is") }
        return k.verdict == .adapted ? L("%@ preset", model.layout(k.keyboard).preset.name) : L("Fixed by KeyLink")
    }

    private func touchIDState(_ k: KeyboardStatus) -> String {
        if model.mac.chip == .intel { return L("Needs Apple silicon") }
        return k.verdict == .native ? L("Handled by macOS") : L("After updating macOS")
    }

    // MARK: Claviers

    private var keyboardsSummary: String {
        if model.keyboards.isEmpty { return L("None") }
        if !model.settings.enabled { return L("Paused") }
        return model.active.isEmpty ? L("Nothing to fix") : L("%@ active", String(model.active.count))
    }

    private var keyboardsSection: some View {
        SectionCard(model: model, id: "keyboards", icon: "keyboard.fill", title: L("Keyboards"), summary: keyboardsSummary) {
            if model.keyboards.isEmpty {
                Note(text: L("No external keyboard is connected."))
            }
            ForEach(model.keyboards) { k in keyboardRow(k) }
        }
    }

    private func keyboardRow(_ k: KeyboardStatus) -> some View {
        let isCurrent = model.current?.id == k.id
        return VStack(alignment: .leading, spacing: 6) {
            Button(action: { model.selected = k.id }) {
                HStack(spacing: 8) {
                    Image(systemName: k.refused ? "xmark.circle.fill" : (isCurrent ? "checkmark.circle.fill" : "circle"))
                        .foregroundColor(k.refused ? .orange : (isCurrent ? brandGreen : .secondary))
                    Text(verbatim: k.displayName).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(verbatim: k.keyboard.transport).font(.system(size: 11)).foregroundColor(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L("Show this keyboard's settings below"))
            Note(text: explanation(k))
            PickerRow(title: L("KeyLink on this keyboard"),
                      selection: Binding(get: { model.settings.config(for: k.keyboard).mode },
                                         set: { mode in model.edit(k.keyboard) { $0.mode = mode } }),
                      options: k.keyboard.isApple
                        ? [(FixMode.automatic, L("Automatic")), (.always, L("Always")), (.never, L("Never"))]
                        : [(FixMode.automatic, L("On")), (.never, L("Off"))])
        }
    }

    private func explanation(_ k: KeyboardStatus) -> String {
        let os = model.mac.os.text
        switch k.verdict {
        case .native: return L("macOS %@ knows this keyboard: KeyLink leaves its top row alone.", os)
        case .ignored: return L("Left as is, at your request.")
        case .forced: return L("Fixed at your request, even if macOS knows it.")
        case .adapted:
            return L("Not an Apple keyboard: keys guessed from the brand (%@). Change what doesn't match yours.",
                     Preset.guess(for: k.keyboard).name)
        case .fix:
            if let m = k.keyboard.model {
                return L("This keyboard needs macOS %@. On macOS %@, its top row only sends F1 to F12.", m.needs.text, os)
            }
            return L("Model unknown to KeyLink and to macOS %@: the current Apple layout is used.", os)
        }
    }

    /// Nom du clavier en tête des sections qui le concernent, utile dès qu'il y en a deux.
    @ViewBuilder private func keyboardName(_ k: KeyboardStatus) -> some View {
        if model.keyboards.count > 1 {
            Text(verbatim: k.displayName).font(.system(size: 11.5, weight: .semibold)).foregroundColor(brandGreen).lineLimit(1)
        }
    }

    // MARK: Rangée du haut

    private var topRowSection: some View {
        SectionCard(model: model, id: "toprow", icon: "sun.max.fill", title: L("Top row"),
                    summary: model.current.map { model.layout($0.keyboard).preset.name } ?? "") {
            if let k = model.current {
                keyboardName(k)
                if k.verdict.isActive { topRowControls(k.keyboard) } else { Note(text: explanation(k)) }
            } else {
                Note(text: L("No external keyboard is connected."))
            }
        }
    }

    @ViewBuilder private func topRowControls(_ k: ConnectedKeyboard) -> some View {
        let config = model.settings.config(for: k)
        let layout = model.layout(k)
        Group {
            PickerRow(title: L("Preset"),
                      selection: Binding(get: { config.preset ?? "" },
                                         set: { id in model.edit(k) { $0.preset = id.isEmpty ? nil : id } }),
                      options: [("", L("Auto (%@)", Preset.guess(for: k).name))] + Preset.all.map { ($0.id, $0.name) })
            Note(text: L("Click a key to change what it does."))
            TopRowStrip(keys: layout.top, mode: config.topRow, lit: true, picked: model.editedKey,
                        onPick: { model.editedKey = $0 })
            keyPicker(k, layout)
        }
        Group {
            PickerRow(title: k.isApple ? L("Without Fn, the top row does") : L("The top row does"),
                      selection: Binding(get: { config.topRow }, set: { mode in model.edit(k) { $0.topRow = mode } }),
                      options: [(TopRowMode.media, L("Brightness, volume…")), (.function, L("F1 to F12"))], segmented: true)
            if k.isApple { fnControls } else {
                Note(text: L("On other brands, Fn stays inside the keyboard: macOS never sees it. To get F1 to F12 back, switch here or right-click the menu bar icon."))
            }
        }
    }

    @ViewBuilder private func keyPicker(_ k: ConnectedKeyboard, _ layout: KeyLayout) -> some View {
        let n = model.editedKey
        PickerRow(title: "F\(n)",
                  selection: Binding(get: { layout.top[n - 1] },
                                     set: { action in
                                         model.edit(k) { $0.changes[String(n)] = action == layout.preset.keys[n - 1] ? nil : action }
                                     }),
                  options: KeyAction.allCases.map { ($0, $0.title) })
        if !layout.config.changes.isEmpty {
            SmallButton(title: L("Back to the preset"), symbol: "arrow.uturn.backward", action: { model.edit(k) { $0.changes = [:] } })
        }
    }

    @ViewBuilder private var fnControls: some View {
        ToggleRow(title: L("Use the Fn key"),
                  detail: L("Fn switches the top row to its other role. Fn + arrows: Page Up, Page Down, Home, End. Fn + Delete erases forward."),
                  isOn: Binding(get: { model.settings.fnSwitches }, set: { model.setFnSwitches($0) }))
        if model.settings.fnSwitches && !model.fnAllowed {
            HStack(spacing: 8) {
                Note(text: L("Input Monitoring permission missing: Fn is ignored."), color: .orange)
                Button(L("Allow…")) { model.onAllowFn?() }.controlSize(.small)
            }
        }
        Note(text: L("KeyLink only receives the Fn key, never what you type."))
    }

    // MARK: ⌃ ⌥ ⌘ et touches isolées

    private func modifierName(_ m: ModifierPreset) -> String {
        switch m {
        case .unchanged: return L("Unchanged")
        case .macPositions: return "Mac"
        case .windowsHabits: return "Windows"
        }
    }

    private func modifierNote(_ m: ModifierPreset) -> String {
        switch m {
        case .unchanged: return L("Ctrl is ⌃, Windows is ⌘, Alt is ⌥.")
        case .macPositions: return L("⌘ sits next to the space bar: Alt becomes ⌘ and Windows becomes ⌥. AltGr still types special characters.")
        case .windowsHabits: return L("Ctrl + C copies, as on Windows: Ctrl becomes ⌘ and Windows becomes ⌃.")
        }
    }

    private var keysSection: some View {
        SectionCard(model: model, id: "keys", icon: "command", title: L("Other keys"),
                    summary: model.current.map { modifierName(model.layout($0.keyboard).modifiers) } ?? "") {
            if let k = model.current {
                keyboardName(k)
                if k.verdict == .ignored { Note(text: explanation(k)) } else { keyControls(k.keyboard) }
            } else {
                Note(text: L("No external keyboard is connected."))
            }
        }
    }

    @ViewBuilder private func keyControls(_ k: ConnectedKeyboard) -> some View {
        let config = model.settings.config(for: k)
        Group {
            PickerRow(title: "⌃  ⌥  ⌘",
                      selection: Binding(get: { config.modifiers?.rawValue ?? "" },
                                         set: { raw in model.edit(k) { $0.modifiers = ModifierPreset(rawValue: raw) } }),
                      options: [("", L("Auto (%@)", modifierName(ModifierPreset.guess(for: k))))]
                        + ModifierPreset.allCases.map { ($0.rawValue, modifierName($0)) })
            Note(text: modifierNote(model.layout(k).modifiers))
            if k.modifiersSetInMacOS {
                Note(text: L("Already set in macOS's Keyboard settings: Auto leaves them alone."))
            }
            ToggleRow(title: L("Swap the < and @ keys"),
                      detail: L("If macOS reverses the key left of 1 and the one right of Shift (European keyboards)."),
                      isOn: Binding(get: { config.swapISO }, set: { on in model.edit(k) { $0.swapISO = on } }))
        }
        ForEach(OtherKey.on(k), id: \.rawValue) { key in
            PickerRow(title: key.title,
                      selection: Binding(get: { config.others[key.rawValue] ?? .plain },
                                         set: { action in model.edit(k) { $0.others[key.rawValue] = action == .plain ? nil : action } }),
                      options: KeyAction.allCases.map { ($0, $0.title) })
        }
    }

    // MARK: Ce Mac

    private var adviceText: String {
        switch model.advice {
        case .nothing:
            if model.keyboards.isEmpty { return L("Connect a keyboard to see what this Mac needs.") }
            return model.keyboards.contains { $0.keyboard.isApple }
                ? L("macOS handles the connected Apple keyboards: no update needed.")
                : L("No macOS version learns another brand's keys: KeyLink is useful on any Mac, Intel or Apple silicon.")
        case .updateAppleSilicon(let v):
            return L("On Apple silicon, the real cure is macOS %@ or later: it handles everything, Touch ID included. KeyLink fills in until then.", v.text)
        case .updateIntel(let v):
            return L("This Intel Mac can install macOS %@, which knows this keyboard. KeyLink fills in until then.", v.text)
        case .permanent(let v):
            return L("This Intel Mac can't install macOS %@, the first version that knows this keyboard. KeyLink is the lasting solution.", v.text)
        case .unknown:
            return L("KeyLink doesn't know which macOS supports this keyboard: it keeps fixing it.")
        }
    }

    private var macSection: some View {
        SectionCard(model: model, id: "mac", icon: "desktopcomputer", title: L("This Mac"), summary: chipName) {
            ValueRow(label: L("Model"), value: model.mac.model, detail: chipName)
            Text(adviceText).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if model.advice.suggestsUpdate {
                SmallButton(title: L("Software Update…"), symbol: "arrow.down.circle", action: { model.onSoftwareUpdate?() })
            }
            if model.mac.chip == .intel && model.keyboards.contains(where: { $0.keyboard.model?.touchID == true }) {
                Note(text: L("A keyboard's Touch ID only works with Apple silicon: no app can add it to an Intel Mac."))
            }
            ToggleRow(title: L("Open KeyLink at login"),
                      detail: L("macOS forgets the fix when it restarts."),
                      isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
        }
    }

    // MARK: Avancé

    private var advancedSection: some View {
        SectionCard(model: model, id: "advanced", icon: "slider.horizontal.3", title: L("Advanced"), summary: "") {
            PickerRow(title: L("Brightness codes"),
                      selection: Binding(get: { model.settings.brightness }, set: { model.settings.brightness = $0 }),
                      options: [(BrightnessCodes.standard, L("Standard")), (.apple, "Apple")])
            Note(text: L("If F1 and F2 do nothing, try the other choice."))
            HStack(spacing: 8) {
                Image(systemName: model.fnAllowed ? "checkmark.circle.fill" : "minus.circle.fill")
                    .foregroundColor(model.fnAllowed ? .green : .secondary)
                Text(L("Input Monitoring (Fn key only)")).font(.system(size: 12))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !model.fnAllowed { Button(L("Open…")) { model.onAllowFn?() }.controlSize(.small) }
            }
            ButtonPair(first: SmallButton(title: L("Export diagnostics…"), symbol: "square.and.arrow.up", action: { model.onExport?() }),
                       second: SmallButton(title: L("Logs"), symbol: "folder", action: { model.onLogs?() }))
        }
    }

    // MARK: Pied : slogan, langue, version (→ À propos), quitter

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            TaglineText()
            HStack(spacing: 8) {
                Picker("", selection: Binding(get: { model.language }, set: { model.setLanguage($0) })) {
                    Text(verbatim: "🌐  " + L("System language")).tag(L10n.systemSetting)
                    ForEach(L10n.languages.indices, id: \.self) { i in
                        Text(verbatim: L10n.languages[i].menuTitle).tag(L10n.languages[i].code)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .controlSize(.small)
                .frame(width: 170)
                Spacer(minLength: 4)
                Button(action: { model.showAbout.toggle() }) {
                    HStack(spacing: 3) {
                        Image(systemName: model.showAbout ? "xmark.circle" : "info.circle")
                        Text(verbatim: "v\(AppInfo.version)").monospacedDigit()
                    }
                    .font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
                .help(L("About KeyLink"))
                Button(L("Quit")) { model.onQuit?() }.controlSize(.small)
            }
        }
    }
}

// MARK: - À propos

struct AboutView: View {
    @ObservedObject var model: KeyLinkModel

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: { model.showAbout = false }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text(L("Back"))
                    }
                    .font(.system(size: 12))
                }
                .buttonStyle(.borderless)

                HStack(spacing: 12) {
                    AppIconImage(size: 60)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: AppInfo.name).font(.system(size: 18, weight: .bold))
                        Text(L("Version %@", AppInfo.version)).font(.system(size: 12)).foregroundColor(.secondary)
                        Text(L("Created by %@", AppInfo.author)).font(.system(size: 12, weight: .medium))
                    }
                }
                TaglineText(size: 12)
                Text(L("What's new")).font(.system(size: 13, weight: .semibold))
                ForEach(Changelog.entries.indices, id: \.self) { i in
                    ChangelogBlock(entry: Changelog.entries[i])
                }
                Text(L("Open-source prototype, no warranty. Not affiliated with Apple.") + " © \(AppInfo.year) \(AppInfo.author)")
                    .font(.system(size: 11)).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ChangelogBlock: View {
    let entry: ChangelogEntry
    var lang = L10n.shared.code   // même raison que TaglineText
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(verbatim: entry.version).font(.system(size: 12.5, weight: .semibold)).monospacedDigit()
                Text(verbatim: entry.date).font(.system(size: 11)).foregroundColor(.secondary).monospacedDigit()
            }
            ForEach(Changelog.items(entry).indices, id: \.self) { j in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: "•").foregroundColor(brandGreen)
                    Text(Changelog.items(entry)[j]).font(.system(size: 11.5))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.045)))
    }
}

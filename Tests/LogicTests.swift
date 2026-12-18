// Tests de la logique (Core/), sans clavier ni AppKit.

import Testing
@testable import KeyLinkCore     // module assemblé par tools/test_logic.sh

private func keyboard(_ vendor: Int, _ product: Int, _ name: String = "", transport: String = "USB", fnMap: Bool = false) -> ConnectedKeyboard {
    ConnectedKeyboard(vendor: vendor, product: product, name: name, transport: transport, builtIn: false, hasFnMap: fnMap, services: [1], driver: "")
}
private let monterey = OSVersion(12, 7), sequoia = OSVersion(15, 1)
private let usbC = keyboard(0x05AC, 0x0320), thinkpad = keyboard(0x17EF, 0x60EE)
private func map(_ k: ConnectedKeyboard, _ c: KeyboardConfig = KeyboardConfig(), os: OSVersion = OSVersion(12, 7), fn: Bool = false) -> [UInt64: UInt64] {
    let v = verdict(for: k, os: os, mode: c.mode)
    return Dictionary(uniqueKeysWithValues: KeyLayout(k, c).mapping(v, os: os, brightness: .standard, fnDown: fn).map { ($0.from, $0.to) })
}

@Test func verdicts() {
    #expect(verdict(for: usbC, os: monterey, mode: .automatic) == .fix)
    #expect(verdict(for: usbC, os: sequoia, mode: .automatic) == .native)
    #expect(verdict(for: keyboard(0x05AC, 0x0320, fnMap: true), os: monterey, mode: .automatic) == .native)
    #expect(verdict(for: keyboard(0x004C, 0x0267), os: monterey, mode: .automatic) == .native)
    #expect(verdict(for: keyboard(0x05AC, 0x0999), os: monterey, mode: .automatic) == .fix)
    #expect(verdict(for: thinkpad, os: sequoia, mode: .automatic) == .adapted)
    #expect(verdict(for: thinkpad, os: sequoia, mode: .never) == .ignored)
}

@Test func appleMapping() {
    let m = map(usbC)
    #expect(m.count == 12)
    #expect(m[0x70000003A] == 0xC00000070 && m[0x70000003B] == 0xC0000006F)
    #expect(m[0x700000044] == 0xC000000EA && m[0x700000045] == 0xC000000E9)
    #expect(map(usbC, os: sequoia).isEmpty)
}

@Test func fnGivesTheOtherRole() {
    let m = map(usbC, fn: true)
    #expect(m[0x700000044] == nil && m[0x700000052] == 0x70000004B && m.count == 6)
    var c = KeyboardConfig(); c.topRow = .function
    #expect(map(usbC, c).isEmpty)
    #expect(map(usbC, c, fn: true).count == 18)
}

@Test func otherBrands() {
    let m = map(thinkpad)
    #expect(m[0x70000003A] == 0xC000000E2)                                    // F1 = muet
    #expect(m[0x7000000E2] == 0x7000000E3 && m[0x7000000E3] == 0x7000000E2)   // Alt et Windows
    #expect(m[0x7000000E6] == nil)                                            // AltGr intacte
    var set = thinkpad; set.modifiersSetInMacOS = true
    #expect(map(set)[0x7000000E2] == nil)
    #expect(Preset.guess(for: keyboard(0x046D, 1)).id == "logitech")
    #expect(Preset.guess(for: keyboard(0x413C, 1)).id == "apple")
    #expect(ModifierPreset.guess(for: keyboard(0x046D, 1, "MX Keys", transport: "Bluetooth Low Energy")) == .unchanged)
}

@Test func changesWin() {
    var c = KeyboardConfig()
    c.changes["1"] = .play; c.changes["2"] = .plain; c.others["capsLock"] = .escape; c.swapISO = true; c.others["menu"] = .fn
    let m = map(thinkpad, c)
    #expect(m[0x70000003A] == 0xC000000CD && m[0x70000003B] == nil)
    #expect(m[0x700000039] == 0x700000029 && m[0x700000035] == 0x700000064 && m[0x700000064] == 0x700000035)
    #expect(m[0x700000065] == 0xFF00000003)
}

@Test func nativeKeyboardKeepsItsTopRow() {
    var c = KeyboardConfig(); c.changes["1"] = .play; c.others["capsLock"] = .escape
    #expect(map(usbC, c, os: sequoia) == [0x700000039: 0x700000029])
}

@Test func presetsAreComplete() { for p in Preset.all { #expect(p.keys.count == 12) } }

@Test func eligibility() {
    #expect(!keyboard(0x1050, 0x0407, "YubiKey").isEligible)
    #expect(!keyboard(0x16C0, 0x27DB, "Karabiner DriverKit VirtualHIDKeyboard").isEligible)
    #expect(thinkpad.isEligible)
    #expect(keyboard(0x05AC, 0x0320).key == keyboard(0x004C, 0x0320, transport: "Bluetooth").key)
}

@Test func adviceByChip() {
    func a(_ model: String, _ chip: Chip, _ os: OSVersion, _ k: ConnectedKeyboard) -> Advice { adviceFor(mac: MacInfo(model: model, chip: chip, os: os), fixed: [k]) }
    #expect(a("iMac17,1", .intel, monterey, usbC) == .permanent(sequoia))
    #expect(a("iMac20,1", .intel, monterey, usbC) == .updateIntel(sequoia))
    #expect(a("Mac16,1", .appleSilicon, OSVersion(14, 5), usbC) == .updateAppleSilicon(sequoia))
    #expect(a("iMac17,1", .intel, monterey, thinkpad) == .nothing)
}

/// Relevé réel du 18/12/2026 (hidutil list) : iMac17,1 sous macOS 12.7.6, un clavier connu et un trop récent.
@Test func realIMac() {
    let old = keyboard(0x004C, 0x0267, "Magic Keyboard", transport: "Bluetooth", fnMap: true)
    let new = keyboard(0x05AC, 0x0322, "Magic Keyboard with Touch ID and Numeric Keypad")
    #expect(verdict(for: old, os: monterey, mode: .automatic) == .native)
    #expect(verdict(for: new, os: monterey, mode: .automatic) == .fix)
    #expect(new.model?.touchID == true && map(new).count == 12 && map(old).isEmpty)
    #expect(adviceFor(mac: MacInfo(model: "iMac17,1", chip: .intel, os: monterey), fixed: [new]) == .permanent(sequoia))
}

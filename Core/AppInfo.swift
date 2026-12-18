// Identité de l'app et description du Mac.

import Foundation

enum AppInfo {
    static let name = "KeyLink"
    static let bundleID = "com.lucasaymard.keylink"
    static let author = "Lucas Aymard"
    static let year = "2026"
    static let website = "https://github.com/lucasaym"

    /// Écrite une seule fois, dans build.sh (VERSION).
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    static let machineModel = Sysctl.string("hw.model") ?? "Mac"

    static var mac: MacInfo {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        // hw.optional.arm64 reste vrai si l'app tourne sous Rosetta, contrairement à l'architecture du binaire.
        let arm = Sysctl.int("hw.optional.arm64") == 1
        return MacInfo(model: machineModel, chip: arm ? .appleSilicon : .intel, os: OSVersion(v.majorVersion, v.minorVersion))
    }
}

enum Sysctl {
    #if canImport(Darwin)
    static func string(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }
    static func int(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
    }
    #else
    static func string(_ name: String) -> String? { nil }   // aperçu du panneau hors macOS
    static func int(_ name: String) -> Int? { nil }
    #endif
}

import AppKit
import CoreGraphics
import Foundation

/// Klavye modifier tuşlarını platform-bağımsız ve JSON-serileştirilebilir şekilde temsil eder.
public struct ModifierFlags: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt

    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    public static let command = ModifierFlags(rawValue: 1 << 0)
    public static let shift   = ModifierFlags(rawValue: 1 << 1)
    public static let option  = ModifierFlags(rawValue: 1 << 2)
    public static let control = ModifierFlags(rawValue: 1 << 3)

    public static let allSupported: ModifierFlags = [.command, .shift, .option, .control]

    public init(cgEventFlags: CGEventFlags) {
        var result: ModifierFlags = []
        if cgEventFlags.contains(.maskCommand) { result.insert(.command) }
        if cgEventFlags.contains(.maskShift) { result.insert(.shift) }
        if cgEventFlags.contains(.maskAlternate) { result.insert(.option) }
        if cgEventFlags.contains(.maskControl) { result.insert(.control) }
        self = result
    }

    public init(nsEventFlags: NSEvent.ModifierFlags) {
        var result: ModifierFlags = []
        if nsEventFlags.contains(.command) { result.insert(.command) }
        if nsEventFlags.contains(.shift) { result.insert(.shift) }
        if nsEventFlags.contains(.option) { result.insert(.option) }
        if nsEventFlags.contains(.control) { result.insert(.control) }
        self = result
    }

    public var cgEventFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if contains(.command) { flags.insert(.maskCommand) }
        if contains(.shift) { flags.insert(.maskShift) }
        if contains(.option) { flags.insert(.maskAlternate) }
        if contains(.control) { flags.insert(.maskControl) }
        return flags
    }

    /// macOS standart sırasıyla sembol gösterimi: ⌃⌥⇧⌘
    public var displaySymbols: String {
        var symbols = ""
        if contains(.control) { symbols += "⌃" }
        if contains(.option) { symbols += "⌥" }
        if contains(.shift) { symbols += "⇧" }
        if contains(.command) { symbols += "⌘" }
        return symbols
    }

    /// Kural eşleştirme önceliği için kaç modifier içerdiğini döndürür.
    public var specificityCount: Int {
        var count = 0
        if contains(.command) { count += 1 }
        if contains(.shift) { count += 1 }
        if contains(.option) { count += 1 }
        if contains(.control) { count += 1 }
        return count
    }
}

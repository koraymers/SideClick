import Foundation
import IOKit
import IOKit.hid

/// High-level pointing device category shown in the Devices settings view (`US-8.1`, `US-8.2`).
public enum InputDeviceCategory: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    case externalMouse
    case trackpad
    case magicMouse

    public var id: String { rawValue }

    public var displayTitle: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage = .current) -> String {
        switch self {
        case .externalMouse:
            return DevicesStrings.text(.categoryExternalMouse, language: language)
        case .trackpad:
            return DevicesStrings.text(.categoryTrackpad, language: language)
        case .magicMouse:
            return DevicesStrings.text(.categoryMagicMouse, language: language)
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .externalMouse:
            return "computermouse"
        case .trackpad:
            return "rectangle.and.hand.point.up.left"
        case .magicMouse:
            return "magicmouse"
        }
    }
}

/// Stable, serializable identity for a connected mouse, Magic Mouse, or trackpad.
public struct DeviceIdentity: Codable, Identifiable, Equatable, Hashable, Sendable {
    /// Reserved key for the built-in Trackpad system row (`US-8.2`).
    public static let builtInTrackpadKey = "system:trackpad"
    /// Reserved key for the Apple Magic Mouse system row (`US-8.2`).
    public static let appleMagicMouseKey = "system:magic-mouse"

    /// Stable normalized identifier (`deviceKey`).
    public let id: String
    public let vendorID: Int
    public let productID: Int
    public let productName: String
    public let category: InputDeviceCategory

    public var deviceKey: String { id }

    public init(
        id: String? = nil,
        vendorID: Int,
        productID: Int,
        productName: String,
        category: InputDeviceCategory
    ) {
        let trimmedName = productName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty ? category.localizedTitle(language: .english) : trimmedName
        let trimmedID = id?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.id = trimmedID.isEmpty
            ? Self.makeDeviceKey(vendorID: vendorID, productID: productID, productName: resolvedName)
            : trimmedID
        self.vendorID = max(0, vendorID)
        self.productID = max(0, productID)
        self.productName = resolvedName
        self.category = category
    }

    /// Generates a deterministic, case-insensitive device key from hardware vendor/product numbers and name.
    public static func makeDeviceKey(vendorID: Int, productID: Int, productName: String) -> String {
        let clampedVendor = max(0, vendorID)
        let clampedProduct = max(0, productID)
        let collapsedName = productName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: "-")
        let safeName = collapsedName.isEmpty ? "unknown" : collapsedName
        return String(format: "%04x:%04x:%@", clampedVendor, clampedProduct, safeName)
    }
}

/// Per-device scroll direction and button override profile (`US-8.1`, `US-8.2`).
public struct DeviceProfile: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var deviceKey: String
    public var displayName: String
    public var category: InputDeviceCategory
    /// `nil` inherits global vertical reverse scroll setting; `true`/`false` overrides it for this device.
    public var reverseVerticalScroll: Bool?
    /// `nil` inherits global horizontal reverse scroll setting; `true`/`false` overrides it for this device.
    public var reverseHorizontalScroll: Bool?
    /// Per-device button overrides (`2...31` only; left/right clicks are never remapped).
    public var buttonOverrides: [Int: AppButtonOverride]

    public init(
        id: UUID = UUID(),
        deviceKey: String,
        displayName: String,
        category: InputDeviceCategory,
        reverseVerticalScroll: Bool? = nil,
        reverseHorizontalScroll: Bool? = nil,
        buttonOverrides: [Int: AppButtonOverride] = [:]
    ) {
        self.id = id
        self.deviceKey = deviceKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDisplay = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.displayName = trimmedDisplay.isEmpty ? category.localizedTitle() : trimmedDisplay
        self.category = category
        self.reverseVerticalScroll = reverseVerticalScroll
        self.reverseHorizontalScroll = reverseHorizontalScroll
        self.buttonOverrides = buttonOverrides.filter { MouseButtonLabel.isRemappable($0.key) }
    }

    /// Returns `true` if this profile overrides vertical scroll, horizontal scroll, or at least one button.
    public var hasCustomizations: Bool {
        if reverseVerticalScroll != nil || reverseHorizontalScroll != nil {
            return true
        }
        return buttonOverrides.values.contains { override in
            switch override {
            case .inheritGlobal:
                return false
            case .disabled, .custom:
                return true
            }
        }
    }

    /// Returns a sanitized copy preserving only safe remappable buttons (`2...31`).
    public func sanitized() -> DeviceProfile {
        DeviceProfile(
            id: id,
            deviceKey: deviceKey,
            displayName: displayName,
            category: category,
            reverseVerticalScroll: reverseVerticalScroll,
            reverseHorizontalScroll: reverseHorizontalScroll,
            buttonOverrides: buttonOverrides.filter { MouseButtonLabel.isRemappable($0.key) }
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case deviceKey
        case displayName
        case category
        case reverseVerticalScroll
        case reverseHorizontalScroll
        case buttonOverrides
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.deviceKey = (try container.decode(String.self, forKey: .deviceKey))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.category = try container.decodeIfPresent(InputDeviceCategory.self, forKey: .category) ?? .externalMouse
        let decodedDisplayName = (try container.decodeIfPresent(String.self, forKey: .displayName) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.displayName = decodedDisplayName.isEmpty ? self.category.localizedTitle() : decodedDisplayName
        self.reverseVerticalScroll = try container.decodeIfPresent(Bool.self, forKey: .reverseVerticalScroll)
        self.reverseHorizontalScroll = try container.decodeIfPresent(Bool.self, forKey: .reverseHorizontalScroll)

        if let stringKeyed = try? container.decodeIfPresent([String: AppButtonOverride].self, forKey: .buttonOverrides) {
            var decoded: [Int: AppButtonOverride] = [:]
            decoded.reserveCapacity(stringKeyed.count)
            for (rawKey, override) in stringKeyed {
                if let buttonNumber = Int(rawKey), MouseButtonLabel.isRemappable(buttonNumber) {
                    decoded[buttonNumber] = override
                }
            }
            self.buttonOverrides = decoded
        } else if let intKeyed = try container.decodeIfPresent([Int: AppButtonOverride].self, forKey: .buttonOverrides) {
            self.buttonOverrides = intKeyed.filter { MouseButtonLabel.isRemappable($0.key) }
        } else {
            self.buttonOverrides = [:]
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(deviceKey, forKey: .deviceKey)
        try container.encode(displayName, forKey: .displayName)
        try container.encode(category, forKey: .category)
        try container.encodeIfPresent(reverseVerticalScroll, forKey: .reverseVerticalScroll)
        try container.encodeIfPresent(reverseHorizontalScroll, forKey: .reverseHorizontalScroll)
        let stringKeyed = Dictionary(
            uniqueKeysWithValues: buttonOverrides
                .filter { MouseButtonLabel.isRemappable($0.key) }
                .map { (String($0.key), $0.value) }
        )
        try container.encode(stringKeyed, forKey: .buttonOverrides)
    }
}

/// Persistent configuration container for Phase 4 Device Profiles & Per-Device Scroll Direction.
/// Defaults OFF (`isEnabled == false`) to preserve existing SideClick behavior until opted in.
public struct DeviceProfilesConfig: Codable, Equatable, Sendable {
    private static let builtInTrackpadRowID = UUID(uuidString: "51DE0001-0000-4000-8000-000000000001")!
    private static let appleMagicMouseRowID = UUID(uuidString: "51DE0002-0000-4000-8000-000000000002")!

    public static let defaults = DeviceProfilesConfig()

    public var isEnabled: Bool
    public var profiles: [DeviceProfile]

    public init(
        isEnabled: Bool = false,
        profiles: [DeviceProfile] = []
    ) {
        self.isEnabled = isEnabled
        self.profiles = profiles.map { $0.sanitized() }
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case profiles
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        let decodedProfiles = try container.decodeIfPresent([DeviceProfile].self, forKey: .profiles) ?? []
        self.profiles = decodedProfiles.map { $0.sanitized() }
    }

    /// Dedicated Built-in Trackpad and Apple Magic Mouse rows for `US-8.2` per-device scroll direction controls.
    public static func defaultSystemDeviceRows(language: AppLanguage = .current) -> [DeviceProfile] {
        [
            DeviceProfile(
                id: builtInTrackpadRowID,
                deviceKey: DeviceIdentity.builtInTrackpadKey,
                displayName: DevicesStrings.text(.categoryTrackpad, language: language),
                category: .trackpad,
                reverseVerticalScroll: nil,
                reverseHorizontalScroll: nil,
                buttonOverrides: [:]
            ),
            DeviceProfile(
                id: appleMagicMouseRowID,
                deviceKey: DeviceIdentity.appleMagicMouseKey,
                displayName: DevicesStrings.text(.categoryMagicMouse, language: language),
                category: .magicMouse,
                reverseVerticalScroll: nil,
                reverseHorizontalScroll: nil,
                buttonOverrides: [:]
            )
        ]
    }

    /// Returns `true` when any custom external-mouse profile or customized system device row exists.
    public var hasCustomDeviceProfiles: Bool {
        profiles.contains { profile in
            if profile.category == .externalMouse {
                return true
            }
            return profile.hasCustomizations
        }
    }

    /// Per `US-8.1`: hides multi-device profile clutter when a user has at most one external mouse
    /// and has not created custom device profiles.
    public var shouldHideProfileClutter: Bool {
        shouldHideProfileClutter(connectedExternalMouseCount: 1)
    }

    /// Evaluates `US-8.1` clutter hiding given the live count of connected external mice.
    public func shouldHideProfileClutter(connectedExternalMouseCount: Int) -> Bool {
        max(0, connectedExternalMouseCount) <= 1 && !hasCustomDeviceProfiles
    }

    /// Evaluates `US-8.1` clutter hiding given the current list of detected devices.
    public func shouldHideProfileClutter(connectedDevices: [DeviceIdentity]) -> Bool {
        let externalMouseCount = connectedDevices.filter { $0.category == .externalMouse }.count
        return shouldHideProfileClutter(connectedExternalMouseCount: externalMouseCount)
    }

    /// Looks up the matching `DeviceProfile` for a `deviceKey` (exact match preferred, then case-insensitive).
    public func profile(forKey deviceKey: String) -> DeviceProfile? {
        let trimmed = deviceKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let exact = profiles.first(where: { $0.deviceKey == trimmed }) {
            return exact
        }
        return profiles.first(where: {
            $0.deviceKey.caseInsensitiveCompare(trimmed) == .orderedSame
        })
    }

    /// Looks up the matching `DeviceProfile` for a detected `DeviceIdentity`, falling back to the
    /// dedicated Trackpad / Magic Mouse system rows for `US-8.2`.
    public func profile(for device: DeviceIdentity) -> DeviceProfile? {
        if let direct = profile(forKey: device.deviceKey) {
            return direct
        }
        switch device.category {
        case .trackpad:
            return profile(forKey: DeviceIdentity.builtInTrackpadKey)
                ?? profiles.first(where: { $0.category == .trackpad })
        case .magicMouse:
            return profile(forKey: DeviceIdentity.appleMagicMouseKey)
                ?? profiles.first(where: { $0.category == .magicMouse })
        case .externalMouse:
            return nil
        }
    }

    /// Returns a sanitized copy deduplicating profiles by case-insensitive `deviceKey` (first wins).
    public func sanitized() -> DeviceProfilesConfig {
        var seenKeys = Set<String>()
        var uniqueProfiles: [DeviceProfile] = []
        uniqueProfiles.reserveCapacity(profiles.count)
        for profile in profiles {
            let clean = profile.sanitized()
            let key = clean.deviceKey.lowercased()
            guard !key.isEmpty, seenKeys.insert(key).inserted else { continue }
            uniqueProfiles.append(clean)
        }
        return DeviceProfilesConfig(isEnabled: isEnabled, profiles: uniqueProfiles)
    }
}

/// Pure, zero-I/O rule resolver enforcing strict **`App > Device > Global`** precedence for buttons
/// and **`Device > Global`** precedence for scroll direction (`US-8.1`, `US-8.2`).
public enum DevicePrecedenceResolver: Sendable {
    /// Resolves the effective button action for `buttonNumber` following strict **`App > Device > Global`** precedence:
    /// 1. Non-remappable buttons (Left `0`, Right `1`, or outside `2...31`) always return `nil`.
    /// 2. App profile override:
    ///    - `.custom(action)` -> returns `action` (overrides Device and Global).
    ///    - `.disabled` -> returns `nil` (suppresses Device and Global).
    ///    - `.inheritGlobal` or missing -> falls through to Device profile.
    /// 3. Device profile override:
    ///    - `.custom(action)` -> returns `action` (overrides Global).
    ///    - `.disabled` -> returns `nil` (suppresses Global).
    ///    - `.inheritGlobal` or missing -> falls through to Global mappings.
    /// 4. Global mappings: first enabled, unmodified mapping matching `buttonNumber`.
    public static func resolveButtonAction(
        buttonNumber: Int,
        appProfile: AppButtonProfile?,
        deviceProfile: DeviceProfile?,
        globalMappings: [ButtonMapping]
    ) -> ShortcutAction? {
        guard MouseButtonLabel.isRemappable(buttonNumber) else {
            return nil
        }

        if let appOverride = appProfile?.buttonOverrides[buttonNumber] {
            switch appOverride {
            case .custom(let action):
                return action
            case .disabled:
                return nil
            case .inheritGlobal:
                break
            }
        }

        if let deviceOverride = deviceProfile?.buttonOverrides[buttonNumber] {
            switch deviceOverride {
            case .custom(let action):
                return action
            case .disabled:
                return nil
            case .inheritGlobal:
                break
            }
        }

        for mapping in globalMappings {
            guard mapping.isEnabled else { continue }
            guard mapping.trigger.buttonNumber == buttonNumber else { continue }
            guard mapping.trigger.modifiers.intersection(.allSupported).isEmpty else { continue }
            return mapping.action
        }

        return nil
    }

    /// Resolves vertical and horizontal reverse scroll direction following **`Device > Global`** precedence (`US-8.2`).
    /// When a device profile sets `reverseVerticalScroll` or `reverseHorizontalScroll` to `nil`,
    /// that axis inherits the corresponding global `ScrollConfig` toggle.
    public static func resolveScrollDirection(
        deviceProfile: DeviceProfile?,
        globalScroll: ScrollConfig
    ) -> (reverseVertical: Bool, reverseHorizontal: Bool) {
        let reverseVertical = deviceProfile?.reverseVerticalScroll ?? globalScroll.reverseScrollEnabled
        let reverseHorizontal = deviceProfile?.reverseHorizontalScroll ?? globalScroll.reverseHorizontalEnabled
        return (reverseVertical: reverseVertical, reverseHorizontal: reverseHorizontal)
    }
}

/// Zero-TCC IOKit pointing-device watcher (`US-8.1`, `US-8.2`).
///
/// Uses `IOServiceGetMatchingServices`, `IORegistryEntryCreateCFProperties`, and `IONotificationPort`
/// strictly for read-only metadata discovery — NEVER opens an `IOHIDManager` or `IOHIDDevice`, so macOS
/// never triggers an Input Monitoring permission prompt.
public final class IOHIDDeviceWatcher: @unchecked Sendable {
    /// Apple USB & internal Vendor ID (`0x05AC`) and Bluetooth SIG Apple Vendor ID (`0x004C`).
    public static let appleVendorIDs: Set<Int> = [0x05AC, 0x004C]
    /// Known Apple Magic Mouse product IDs (Magic Mouse 1, Magic Mouse 2, Magic Mouse USB-C).
    public static let appleMagicMouseProductIDs: Set<Int> = [0x030D, 0x0269, 0x0323]
    /// Known Apple standalone & built-in Trackpad product IDs (Magic Trackpad 1/2/3/USB-C).
    public static let appleTrackpadProductIDs: Set<Int> = [0x030E, 0x0265, 0x0324]

    private let lock = NSLock()
    private let watcherQueue = DispatchQueue(label: "com.sideclick.devices.iohid-watcher", qos: .utility)
    private var detectedDevicesStorage: [DeviceIdentity] = []
    private var onDevicesChangedStorage: (@Sendable ([DeviceIdentity]) -> Void)?
    private var notificationPort: IONotificationPortRef?
    private var addedIterator: io_iterator_t = 0
    private var removedIterator: io_iterator_t = 0
    private var debounceWorkItem: DispatchWorkItem?

    public init() {}

    deinit {
        stop()
    }

    /// Snapshot of currently connected pointing devices (thread-safe).
    public var detectedDevices: [DeviceIdentity] {
        lock.lock()
        let snapshot = detectedDevicesStorage
        lock.unlock()
        return snapshot
    }

    /// Invoked whenever the connected pointing-device list changes.
    public var onDevicesChanged: (@Sendable ([DeviceIdentity]) -> Void)? {
        get {
            lock.lock()
            let callback = onDevicesChangedStorage
            lock.unlock()
            return callback
        }
        set {
            lock.lock()
            onDevicesChangedStorage = newValue
            lock.unlock()
        }
    }

    /// Performs an initial scan and starts listening for USB/Bluetooth hot-plug notifications without TCC prompts.
    public func start() {
        _ = refreshNow()

        lock.lock()
        if notificationPort != nil {
            lock.unlock()
            return
        }
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else {
            lock.unlock()
            return
        }
        IONotificationPortSetDispatchQueue(port, watcherQueue)
        self.notificationPort = port
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        var addIter: io_iterator_t = 0
        if let addMatch = IOServiceMatching(kIOHIDDeviceKey),
           IOServiceAddMatchingNotification(
               port,
               kIOFirstMatchNotification,
               addMatch,
               Self.ioServiceCallback,
               selfPtr,
               &addIter
           ) == KERN_SUCCESS {
            Self.drainIterator(addIter)
            self.addedIterator = addIter
        }

        var remIter: io_iterator_t = 0
        if let remMatch = IOServiceMatching(kIOHIDDeviceKey),
           IOServiceAddMatchingNotification(
               port,
               kIOTerminatedNotification,
               remMatch,
               Self.ioServiceCallback,
               selfPtr,
               &remIter
           ) == KERN_SUCCESS {
            Self.drainIterator(remIter)
            self.removedIterator = remIter
        }
        lock.unlock()
    }

    /// Stops IOKit hot-plug monitoring and releases all IOKit notification resources.
    public func stop() {
        lock.lock()
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        let addIter = addedIterator
        let remIter = removedIterator
        let port = notificationPort
        addedIterator = 0
        removedIterator = 0
        notificationPort = nil
        lock.unlock()

        if addIter != 0 {
            IOObjectRelease(addIter)
        }
        if remIter != 0 {
            IOObjectRelease(remIter)
        }
        if let port {
            IONotificationPortDestroy(port)
        }
    }

    /// Re-scans the IORegistry for pointing devices immediately and notifies listeners if the list changed.
    @discardableResult
    public func refreshNow() -> [DeviceIdentity] {
        let scanned = Self.scanConnectedDevices()
        var didChange = false
        var callback: (@Sendable ([DeviceIdentity]) -> Void)?

        lock.lock()
        if detectedDevicesStorage != scanned {
            detectedDevicesStorage = scanned
            didChange = true
            callback = onDevicesChangedStorage
        }
        lock.unlock()

        if didChange, let callback {
            DispatchQueue.main.async {
                callback(scanned)
            }
        }
        return scanned
    }

    /// Pure device classifier distinguishing Apple Trackpad, Apple Magic Mouse, and external mice.
    public static func classifyDevice(
        vendorID: Int,
        productID: Int,
        productName: String
    ) -> InputDeviceCategory {
        let normalizedName = productName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let isAppleVendor = appleVendorIDs.contains(vendorID)

        if normalizedName.contains("magic mouse") {
            return .magicMouse
        }
        if isAppleVendor && appleMagicMouseProductIDs.contains(productID) {
            return .magicMouse
        }

        if normalizedName.contains("trackpad")
            || normalizedName.contains("touchpad")
            || normalizedName.contains("touch pad") {
            return .trackpad
        }
        if isAppleVendor && appleTrackpadProductIDs.contains(productID) {
            return .trackpad
        }

        return .externalMouse
    }

    /// Performs a read-only, zero-TCC scan of connected pointing devices via `IOServiceGetMatchingServices`.
    public static func scanConnectedDevices() -> [DeviceIdentity] {
        guard let matching = IOServiceMatching(kIOHIDDeviceKey) else {
            return []
        }

        var iterator: io_iterator_t = 0
        let status = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)
        guard status == KERN_SUCCESS, iterator != 0 else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        var byKey: [String: DeviceIdentity] = [:]

        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            defer { IOObjectRelease(service) }

            var propsRef: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let props = propsRef?.takeRetainedValue() as? [String: Any] else {
                continue
            }

            let rawProductName = (props[kIOHIDProductKey as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let lowerName = rawProductName.lowercased()

            guard isPointingService(properties: props, lowerProductName: lowerName) else {
                continue
            }

            // Skip virtual/helper drivers or unrelated audio peripherals.
            if lowerName.contains("virtual") || lowerName == "headset" {
                continue
            }

            let vendorID = (props[kIOHIDVendorIDKey as String] as? NSNumber)?.intValue ?? 0
            let productID = (props[kIOHIDProductIDKey as String] as? NSNumber)?.intValue ?? 0
            let category = classifyDevice(
                vendorID: vendorID,
                productID: productID,
                productName: rawProductName
            )
            let identity = DeviceIdentity(
                vendorID: vendorID,
                productID: productID,
                productName: rawProductName,
                category: category
            )

            byKey[identity.deviceKey] = identity
        }

        return byKey.values.sorted { lhs, rhs in
            let lhsOrder = Self.categorySortOrder(lhs.category)
            let rhsOrder = Self.categorySortOrder(rhs.category)
            if lhsOrder != rhsOrder {
                return lhsOrder < rhsOrder
            }
            let nameCompare = lhs.productName.localizedCaseInsensitiveCompare(rhs.productName)
            if nameCompare != .orderedSame {
                return nameCompare == .orderedAscending
            }
            return lhs.deviceKey < rhs.deviceKey
        }
    }

    // MARK: - Private IOKit Helpers

    private static func isPointingService(
        properties: [String: Any],
        lowerProductName: String
    ) -> Bool {
        let primaryUsagePage = (properties[kIOHIDPrimaryUsagePageKey as String] as? NSNumber)?.intValue
        let primaryUsage = (properties[kIOHIDPrimaryUsageKey as String] as? NSNumber)?.intValue

        if primaryUsagePage == Int(kHIDPage_GenericDesktop),
           let primaryUsage,
           primaryUsage == Int(kHIDUsage_GD_Mouse) || primaryUsage == Int(kHIDUsage_GD_Pointer) {
            return true
        }

        if primaryUsagePage == Int(kHIDPage_Digitizer),
           primaryUsage == Int(kHIDUsage_Dig_TouchPad) {
            return true
        }

        if let usagePairs = properties[kIOHIDDeviceUsagePairsKey as String] as? [[String: Any]] {
            for pair in usagePairs {
                let page = (pair[kIOHIDDeviceUsagePageKey as String] as? NSNumber)?.intValue
                let usage = (pair[kIOHIDDeviceUsageKey as String] as? NSNumber)?.intValue
                if page == Int(kHIDPage_GenericDesktop),
                   let usage,
                   usage == Int(kHIDUsage_GD_Mouse) || usage == Int(kHIDUsage_GD_Pointer) {
                    return true
                }
                if page == Int(kHIDPage_Digitizer), usage == Int(kHIDUsage_Dig_TouchPad) {
                    return true
                }
            }
        }

        if lowerProductName.contains("trackpad") || lowerProductName.contains("magic mouse") {
            return true
        }

        return false
    }

    private static func categorySortOrder(_ category: InputDeviceCategory) -> Int {
        switch category {
        case .trackpad: return 0
        case .magicMouse: return 1
        case .externalMouse: return 2
        }
    }

    private static let ioServiceCallback: IOServiceMatchingCallback = { refcon, iterator in
        IOHIDDeviceWatcher.drainIterator(iterator)
        guard let refcon else { return }
        let watcher = Unmanaged<IOHIDDeviceWatcher>.fromOpaque(refcon).takeUnretainedValue()
        watcher.scheduleDebouncedRefresh()
    }

    private static func drainIterator(_ iterator: io_iterator_t) {
        guard iterator != 0 else { return }
        while true {
            let service = IOIteratorNext(iterator)
            guard service != 0 else { break }
            IOObjectRelease(service)
        }
    }

    private func scheduleDebouncedRefresh() {
        lock.lock()
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            _ = self?.refreshNow()
        }
        debounceWorkItem = work
        lock.unlock()
        watcherQueue.asyncAfter(deadline: .now() + .milliseconds(300), execute: work)
    }
}

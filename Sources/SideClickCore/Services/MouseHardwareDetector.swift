import AppKit
import Foundation
import IOKit
import IOKit.hid

/// Bağlı fiziksel harici farenin IOKit HID tanımlayıcısından okunan donanım özeti.
public struct DetectedMouseHardware: Equatable, Sendable {
    public let productName: String
    public let transport: String
    public let vendorID: Int
    public let productID: Int
    /// Sol (0) ve Sağ (1) tık dahil 0-tabanlı (`CGEvent` `mouseEventButtonNumber` uyumlu) desteklenen tüm tuşlar (`0...31`).
    public let supportedButtonNumbers: Set<Int>

    public static let logitechVendorID: Int = 0x046D

    public init(
        productName: String,
        transport: String,
        vendorID: Int = 0,
        productID: Int = 0,
        supportedButtonNumbers: Set<Int>
    ) {
        self.productName = productName
        self.transport = transport
        self.vendorID = vendorID
        self.productID = productID
        self.supportedButtonNumbers = supportedButtonNumbers.filter { $0 >= 0 && $0 <= 31 }
    }

    /// Sol ve sağ tık dahil toplam fiziksel buton sayısı.
    public var totalButtonCount: Int {
        supportedButtonNumbers.count
    }

    /// Özelleştirilebilir (Sol=0 ve Sağ=1 hariç, `2...31` aralığındaki) donanım tuşları.
    public var remappableButtonNumbers: [Int] {
        supportedButtonNumbers.filter { MouseButtonLabel.isRemappable($0) }.sorted()
    }

    /// Sol ve sağ tık haricindeki ekstra/özelleştirilebilir fiziksel tuş sayısı.
    public var extraButtonCount: Int {
        remappableButtonNumbers.count
    }

    /// Bağlı farenin Logitech markalı bir donanım olup olmadığını belirler.
    public var isLogitech: Bool {
        if vendorID == Self.logitechVendorID {
            return true
        }
        let lower = productName.lowercased()
        let markers = [
            "logitech", "logi ", "mx master", "mx anywhere", "mx vertical",
            "mx ergo", "m720", "m650", "m590", "m575", "lift vertical",
            "pebble", "pop mouse", "g pro", "g502", "g305", "g703", "g903",
            "superlight", "logi bolt", "unifying"
        ]
        return markers.contains { lower.contains($0) }
    }

    public func supports(buttonNumber: Int) -> Bool {
        supportedButtonNumbers.contains(buttonNumber)
    }
}

/// İzin istemi (TCC / Input Monitoring popup'ı) tetiklemeden salt-okunur `IORegistry` (`IOHIDDevice`)
/// üzerinden bağlı harici fareleri ve fiziksel tuş sayılarını otomatik algılayan,
/// USB / Bluetooth tak-çıkar ve uyku-uyanma olaylarını canlı dinleyen donanım algılayıcısı.
public final class MouseHardwareDetector: @unchecked Sendable {
    private let lock = NSLock()
    private var detectedMiceStorage: [DetectedMouseHardware] = []
    private var notificationPort: IONotificationPortRef?
    private var addedIterator: io_iterator_t = 0
    private var removedIterator: io_iterator_t = 0
    private var debounceWorkItem: DispatchWorkItem?
    private var wakeObserver: NSObjectProtocol?

    public var onHardwareChanged: (@Sendable ([DetectedMouseHardware], DetectedMouseHardware?) -> Void)?

    public init() {}

    deinit {
        stopMonitoring()
    }

    /// Şu an bağlı olan tüm harici fareler (en çok tuşlu birincil fare ilk sırada).
    public var detectedMice: [DetectedMouseHardware] {
        lock.lock()
        let copy = detectedMiceStorage
        lock.unlock()
        return copy
    }

    /// Görsel şemada baz alınacak birincil harici fare (birden fazla alıcı/fare varsa en kapsamlı tuş kümesine sahip olan).
    public var primaryMouse: DetectedMouseHardware? {
        lock.lock()
        let first = detectedMiceStorage.first
        lock.unlock()
        return first
    }

    /// Tüm bağlı harici farelerin desteklediği birleşik 0-tabanlı tuş kümesi (`nil` ise şu an harici fare algılanmadı).
    public var combinedSupportedButtons: Set<Int>? {
        lock.lock()
        let mice = detectedMiceStorage
        lock.unlock()
        guard !mice.isEmpty else { return nil }
        var combined = Set<Int>()
        for mouse in mice {
            combined.formUnion(mouse.supportedButtonNumbers)
        }
        return combined
    }

    /// İlk donanım taramasını yapar ve USB / Bluetooth fare bağlantı-kopma + uyku-uyanma bildirimlerini dinlemeye başlar.
    public func startMonitoring() {
        refreshNow()

        lock.lock()
        if notificationPort != nil {
            lock.unlock()
            return
        }
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else {
            lock.unlock()
            return
        }
        IONotificationPortSetDispatchQueue(port, DispatchQueue.main)
        self.notificationPort = port
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        var addIter: io_iterator_t = 0
        let addMatch = IOServiceMatching(kIOHIDDeviceKey)
        if IOServiceAddMatchingNotification(
            port,
            kIOMatchedNotification,
            addMatch,
            Self.ioServiceCallback,
            selfPtr,
            &addIter
        ) == KERN_SUCCESS {
            Self.drainIterator(addIter)
            self.addedIterator = addIter
        }

        var remIter: io_iterator_t = 0
        let remMatch = IOServiceMatching(kIOHIDDeviceKey)
        if IOServiceAddMatchingNotification(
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

        if wakeObserver == nil {
            wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.scheduleDebouncedRefresh()
            }
        }
        lock.unlock()
    }

    public func stopMonitoring() {
        lock.lock()
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        let addIter = addedIterator
        let remIter = removedIterator
        let port = notificationPort
        let wakeObs = wakeObserver
        addedIterator = 0
        removedIterator = 0
        notificationPort = nil
        wakeObserver = nil
        lock.unlock()

        if let wakeObs {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObs)
        }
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

    /// Bağlı harici HID farelerini anında yeniden tarar.
    @discardableResult
    public func refreshNow() -> [DetectedMouseHardware] {
        let scanned = Self.scanConnectedExternalMice()
        var didChange = false
        lock.lock()
        if detectedMiceStorage != scanned {
            detectedMiceStorage = scanned
            didChange = true
        }
        lock.unlock()

        if didChange, let callback = onHardwareChanged {
            let primary = scanned.first
            DispatchQueue.main.async {
                callback(scanned, primary)
            }
        }
        return scanned
    }

    // MARK: - Salt-Okunur IORegistry HID Tarama & Rapor Tanımlayıcı Çözümleyici

    /// TCC / Input Monitoring istemi açmadan doğrudan `IORegistry` üzerinden tüm harici USB / Bluetooth / 2.4 GHz
    /// HID farelerini tarar, `Elements` ve ikili `ReportDescriptor` alanlarından gerçek buton sayısını okur.
    public static func scanConnectedExternalMice() -> [DetectedMouseHardware] {
        guard let matching = IOServiceMatching(kIOHIDDeviceKey) else {
            return []
        }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        struct DeviceKey: Hashable {
            let vendorID: Int
            let productID: Int
            let name: String
            let transport: String
        }
        var mergedByDevice: [DeviceKey: Set<Int>] = [:]

        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }

            var propsRef: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let props = propsRef?.takeRetainedValue() as? [String: Any] else {
                continue
            }

            guard isExternalMouseProperties(props) else {
                continue
            }

            let rawProduct = (
                (props[kIOHIDProductKey as String] as? String)
                    ?? readStringPropertyFromAncestors(service: service, key: kIOHIDProductKey as String)
                    ?? ""
            ).trimmingCharacters(in: .whitespacesAndNewlines)

            let transport = (
                (props[kIOHIDTransportKey as String] as? String)
                    ?? readStringPropertyFromAncestors(service: service, key: kIOHIDTransportKey as String)
                    ?? ""
            ).trimmingCharacters(in: .whitespacesAndNewlines)

            let vendorID = extractInt(props[kIOHIDVendorIDKey as String])
                ?? readIntPropertyFromAncestors(service: service, key: kIOHIDVendorIDKey as String)
                ?? 0
            let productID = extractInt(props[kIOHIDProductIDKey as String])
                ?? readIntPropertyFromAncestors(service: service, key: kIOHIDProductIDKey as String)
                ?? 0

            var hidUsages1Based = extractButtonUsages(from: props)

            // Bazı Bluetooth/DriverKit fareleri Elements veya ReportDescriptor'ı alt/üst düğümde barındırabilir.
            if hidUsages1Based.isEmpty {
                var parent: io_registry_entry_t = 0
                if IORegistryEntryGetParentEntry(service, kIOServicePlane, &parent) == KERN_SUCCESS, parent != 0 {
                    defer { IOObjectRelease(parent) }
                    var parentPropsRef: Unmanaged<CFMutableDictionary>?
                    if IORegistryEntryCreateCFProperties(parent, &parentPropsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                       let parentProps = parentPropsRef?.takeRetainedValue() as? [String: Any] {
                        hidUsages1Based = extractButtonUsages(from: parentProps)
                    }
                }
            }

            // Harici fare olarak kesin eşleşmişse ancak sürücü buton sayısını gizliyorsa en az 3 standart buton (L/R/M3) fallback'i
            if hidUsages1Based.isEmpty {
                if let maxCount = extractInt(props["MaxButtonCount"]) ?? extractInt(props["ButtonCount"]),
                   maxCount >= 2 {
                    hidUsages1Based = Set(1...min(32, maxCount))
                } else {
                    continue
                }
            }

            // 1-tabanlı HID Button Usage (1...32) -> 0-tabanlı CGEvent buttonNumber (0...31)
            let zeroBased = Set(hidUsages1Based.compactMap { usage -> Int? in
                guard usage >= 1 && usage <= 32 else { return nil }
                return usage - 1
            })
            guard zeroBased.count >= 2 else { continue }

            let cleanName = rawProduct.isEmpty ? "External Mouse" : rawProduct
            let key = DeviceKey(vendorID: vendorID, productID: productID, name: cleanName, transport: transport)
            var existing = mergedByDevice[key] ?? []
            existing.formUnion(zeroBased)
            mergedByDevice[key] = existing
        }

        return mergedByDevice.map { key, buttons in
            DetectedMouseHardware(
                productName: key.name,
                transport: key.transport,
                vendorID: key.vendorID,
                productID: key.productID,
                supportedButtonNumbers: buttons
            )
        }
        .sorted { lhs, rhs in
            if lhs.totalButtonCount != rhs.totalButtonCount {
                return lhs.totalButtonCount > rhs.totalButtonCount
            }
            return lhs.productName.localizedCaseInsensitiveCompare(rhs.productName) == .orderedAscending
        }
    }

    /// Bir `IOHIDDevice` özellik sözlüğünün harici fiziksel bir fare / işaretçi aygıtına ait olup olmadığını test edilebilir biçimde doğrular.
    public static func isExternalMouseProperties(_ props: [String: Any]) -> Bool {
        if let builtIn = props[kIOHIDBuiltInKey as String] as? Bool, builtIn {
            return false
        }
        if let virtualDev = props["HIDVirtualDevice"] as? Bool, virtualDev {
            return false
        }

        let transport = (props[kIOHIDTransportKey as String] as? String ?? "").lowercased()
        if transport == "fifo" || transport == "spu" || transport == "audio" || transport == "spi" {
            return false
        }

        let product = (props[kIOHIDProductKey as String] as? String ?? "").lowercased()
        let excludedSubstrings = [
            "apple internal", "trackpad", "virtual", "headset", "karabiner",
            "touch bar", "backlight", "wakehint", "keyboard"
        ]
        if excludedSubstrings.contains(where: { product.contains($0) }) && !product.contains("mouse") {
            return false
        }

        let primaryPage = extractInt(props[kIOHIDPrimaryUsagePageKey as String]) ?? 0
        let primaryUsage = extractInt(props[kIOHIDPrimaryUsageKey as String]) ?? 0
        if primaryPage == Int(kHIDPage_GenericDesktop)
            && (primaryUsage == Int(kHIDUsage_GD_Mouse) || primaryUsage == Int(kHIDUsage_GD_Pointer)) {
            return true
        }

        if let pairs = props[kIOHIDDeviceUsagePairsKey as String] as? [[String: Any]] {
            for pair in pairs {
                let page = extractInt(pair[kIOHIDDeviceUsagePageKey as String]) ?? 0
                let usage = extractInt(pair[kIOHIDDeviceUsageKey as String]) ?? 0
                if page == Int(kHIDPage_GenericDesktop)
                    && (usage == Int(kHIDUsage_GD_Mouse) || usage == Int(kHIDUsage_GD_Pointer)) {
                    return true
                }
            }
        }

        return false
    }

    /// Özellik sözlüğünden 1-tabanlı HID Button Usage (`1...32`) kümesini çıkarır.
    public static func extractButtonUsages(from props: [String: Any]) -> Set<Int> {
        var hidUsages1Based = Set<Int>()
        if let elements = props["Elements"] as? [[String: Any]] {
            collectButtonUsagesFromElements(elements, into: &hidUsages1Based)
        }
        if let descriptor = props["ReportDescriptor"] as? Data {
            let parsed = parseButtonUsagesFromHIDReportDescriptor(descriptor)
            hidUsages1Based.formUnion(parsed)
        }
        return hidUsages1Based
    }

    /// `IORegistry` `"Elements"` sözlük ağacından `UsagePage == kHIDPage_Button (0x09)` olan butonları toplar.
    public static func collectButtonUsagesFromElements(
        _ elements: [[String: Any]],
        into out: inout Set<Int>
    ) {
        for element in elements {
            if let usagePage = extractInt(element["UsagePage"]),
               usagePage == Int(kHIDPage_Button),
               let usage = extractInt(element["Usage"]),
               usage >= 1 && usage <= 32 {
                out.insert(usage)
            }
            if let children = element["Elements"] as? [[String: Any]] {
                collectButtonUsagesFromElements(children, into: &out)
            }
        }
    }

    /// USB / Bluetooth HID 1.11 ikili `ReportDescriptor` verisinden `Button Page (0x09)` girişlerini çözümler.
    /// Birim testlerinde doğrudan ikili HID tanımlayıcılarıyla doğrulanabilir.
    public static func parseButtonUsagesFromHIDReportDescriptor(_ data: Data) -> Set<Int> {
        let bytes = [UInt8](data)
        var idx = 0

        struct GlobalState {
            var usagePage: Int = 0
            var reportCount: Int = 0
        }

        var global = GlobalState()
        var globalStack: [GlobalState] = []

        var localUsages: [Int] = []
        var localUsageMin: Int?
        var localUsageMax: Int?
        var discoveredButtons = Set<Int>()

        func resetLocal() {
            localUsages.removeAll(keepingCapacity: true)
            localUsageMin = nil
            localUsageMax = nil
        }

        while idx < bytes.count {
            let prefix = bytes[idx]
            idx += 1

            // Uzun öğe (Long Item: 0xFE)
            if prefix == 0xFE {
                guard idx + 1 < bytes.count else { break }
                let dataLen = Int(bytes[idx])
                idx += 2 + dataLen
                continue
            }

            let rawSize = Int(prefix & 0x03)
            let dataSize = (rawSize == 3) ? 4 : rawSize
            let itemType = Int((prefix >> 2) & 0x03) // 0=Main, 1=Global, 2=Local
            let itemTag = Int((prefix >> 4) & 0x0F)

            guard idx + dataSize <= bytes.count else { break }
            var unsignedVal = 0
            for b in 0..<dataSize {
                unsignedVal |= Int(bytes[idx + b]) << (8 * b)
            }
            idx += dataSize

            switch itemType {
            case 0: // Main
                if itemTag == 0x08 { // Input
                    let isConstant = (unsignedVal & 0x01) != 0
                    if !isConstant && global.usagePage == Int(kHIDPage_Button) {
                        var addedAny = false
                        if let uMin = localUsageMin, let uMax = localUsageMax, uMax >= uMin {
                            let clampedMin = max(1, uMin)
                            let clampedMax = min(32, uMax)
                            if clampedMax >= clampedMin {
                                for u in clampedMin...clampedMax {
                                    discoveredButtons.insert(u)
                                    addedAny = true
                                }
                            }
                        }
                        for u in localUsages where u >= 1 && u <= 32 {
                            discoveredButtons.insert(u)
                            addedAny = true
                        }
                        if !addedAny && global.reportCount >= 2 && global.reportCount <= 32 {
                            for u in 1...global.reportCount {
                                discoveredButtons.insert(u)
                            }
                        }
                    }
                }
                resetLocal()

            case 1: // Global
                switch itemTag {
                case 0x00: // Usage Page
                    global.usagePage = unsignedVal
                case 0x09: // Report Count
                    global.reportCount = unsignedVal
                case 0x0A: // Push
                    globalStack.append(global)
                case 0x0B: // Pop
                    if let popped = globalStack.popLast() {
                        global = popped
                    }
                default:
                    break
                }

            case 2: // Local
                switch itemTag {
                case 0x00: // Usage
                    localUsages.append(unsignedVal)
                case 0x01: // Usage Minimum
                    localUsageMin = unsignedVal
                case 0x02: // Usage Maximum
                    localUsageMax = unsignedVal
                default:
                    break
                }

            default:
                break
            }
        }

        return discoveredButtons
    }

    // MARK: - IORegistry Yardımcıları

    private static func extractInt(_ value: Any?) -> Int? {
        if let n = value as? Int { return n }
        if let n = value as? NSNumber { return n.intValue }
        return nil
    }

    private static func readStringPropertyFromAncestors(service: io_registry_entry_t, key: String) -> String? {
        guard let cfVal = IORegistryEntrySearchCFProperty(
            service,
            kIOServicePlane,
            key as CFString,
            kCFAllocatorDefault,
            IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
        ) else { return nil }
        return cfVal as? String
    }

    private static func readIntPropertyFromAncestors(service: io_registry_entry_t, key: String) -> Int? {
        guard let cfVal = IORegistryEntrySearchCFProperty(
            service,
            kIOServicePlane,
            key as CFString,
            kCFAllocatorDefault,
            IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
        ) else { return nil }
        return extractInt(cfVal)
    }

    // MARK: - IOKit Hotplug Yardımcıları

    private static let ioServiceCallback: IOServiceMatchingCallback = { refcon, iterator in
        MouseHardwareDetector.drainIterator(iterator)
        guard let refcon else { return }
        let detector = Unmanaged<MouseHardwareDetector>.fromOpaque(refcon).takeUnretainedValue()
        detector.scheduleDebouncedRefresh()
    }

    private static func drainIterator(_ iterator: io_iterator_t) {
        guard iterator != 0 else { return }
        while case let service = IOIteratorNext(iterator), service != 0 {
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
        // Bluetooth HID servislerinin Elements/ReportDescriptor özelliklerini yayınlaması için 350ms bekle.
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(350), execute: work)
    }
}

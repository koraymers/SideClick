import Foundation
import IOKit
import IOKit.hid

/// Bağlı fiziksel harici farenin IOKit HID tanımlayıcısından okunan donanım özeti.
public struct DetectedMouseHardware: Equatable, Sendable {
    public let productName: String
    public let transport: String
    /// Sol (0) ve Sağ (1) tık dahil 0-tabanlı (`CGEvent` `mouseEventButtonNumber` uyumlu) desteklenen tüm tuşlar (`0...31`).
    public let supportedButtonNumbers: Set<Int>

    public init(
        productName: String,
        transport: String,
        supportedButtonNumbers: Set<Int>
    ) {
        self.productName = productName
        self.transport = transport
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

    public func supports(buttonNumber: Int) -> Bool {
        supportedButtonNumbers.contains(buttonNumber)
    }
}

/// İzin istemi (TCC / Input Monitoring popup'ı) tetiklemeden `IOHIDManagerCopyDevices` + `IORegistry`
/// üzerinden bağlı harici fareleri ve fiziksel tuş sayılarını otomatik algılayan,
/// USB / Bluetooth tak-çıkar ve uyku-uyanma olaylarını canlı dinleyen donanım algılayıcısı.
public final class MouseHardwareDetector: @unchecked Sendable {
    private let lock = NSLock()
    private var detectedMiceStorage: [DetectedMouseHardware] = []
    private var notificationPort: IONotificationPortRef?
    private var addedIterator: io_iterator_t = 0
    private var removedIterator: io_iterator_t = 0
    private var debounceWorkItem: DispatchWorkItem?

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

    /// İlk donanım taramasını yapar ve USB / Bluetooth fare bağlantı-kopma bildirimlerini dinlemeye başlar.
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
        lock.unlock()
    }

    public func stopMonitoring() {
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

    // MARK: - IOKit HID Tarama & Rapor Tanımlayıcı Çözümleyici

    public static func scanConnectedExternalMice() -> [DetectedMouseHardware] {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let mouseMatch: [String: Any] = [
            kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
            kIOHIDDeviceUsageKey as String: kHIDUsage_GD_Mouse
        ]
        let pointerMatch: [String: Any] = [
            kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
            kIOHIDDeviceUsageKey as String: kHIDUsage_GD_Pointer
        ]
        IOHIDManagerSetDeviceMatchingMultiple(manager, [mouseMatch, pointerMatch] as CFArray)

        guard let rawDevices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, !rawDevices.isEmpty else {
            return []
        }

        // Aynı fiziksel fare birden fazla HID arayüzü (ör. Mouse + Consumer/Vendor) açabildiği için
        // ürün adı + bağlantı türüne göre buton kümelerini birleştiriyoruz.
        struct DeviceKey: Hashable {
            let name: String
            let transport: String
        }
        var mergedByDevice: [DeviceKey: Set<Int>] = [:]

        for device in rawDevices {
            let builtIn = (IOHIDDeviceGetProperty(device, kIOHIDBuiltInKey as CFString) as? Bool) ?? false
            // MacBook dahili Trackpad'ini atla; yalnızca harici USB / Bluetooth / 2.4GHz fareleri algıla.
            if builtIn {
                continue
            }

            let rawProduct = (IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let transport = (IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            // Sanal/yardımcı sürücüleri filtrele
            let lowerProd = rawProduct.lowercased()
            if lowerProd.contains("trackpad") || lowerProd.contains("virtual") || lowerProd == "headset" {
                continue
            }

            let service = IOHIDDeviceGetService(device)
            var hidUsages1Based = Set<Int>()

            if service != 0 {
                var propsRef: Unmanaged<CFMutableDictionary>?
                if IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                   let props = propsRef?.takeRetainedValue() as? [String: Any] {
                    if let elements = props["Elements"] as? [[String: Any]] {
                        collectButtonUsagesFromElements(elements, into: &hidUsages1Based)
                    }
                    if hidUsages1Based.isEmpty, let descriptor = props["ReportDescriptor"] as? Data {
                        hidUsages1Based = parseButtonUsagesFromHIDReportDescriptor(descriptor)
                    }
                }
            }

            // Eğer fare olarak eşleştiyse fakat sürücü hiçbir buton raporlamadıysa (ör. özel BLE profili)
            // en az Sol (1) ve Sağ (2) tık mevcuttur; boş olmayan bir arayüz varsa birleştir.
            guard !hidUsages1Based.isEmpty else {
                continue
            }

            // 1-tabanlı HID Button Usage (1...32) -> 0-tabanlı CGEvent buttonNumber (0...31)
            let zeroBased = Set(hidUsages1Based.compactMap { usage -> Int? in
                guard usage >= 1 && usage <= 32 else { return nil }
                return usage - 1
            })
            guard zeroBased.count >= 2 else { continue }

            let cleanName = rawProduct.isEmpty ? "External Mouse" : rawProduct
            let key = DeviceKey(name: cleanName, transport: transport)
            var existing = mergedByDevice[key] ?? []
            existing.formUnion(zeroBased)
            mergedByDevice[key] = existing
        }

        return mergedByDevice.map { key, buttons in
            DetectedMouseHardware(
                productName: key.name,
                transport: key.transport,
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

    /// `IORegistry` `"Elements"` sözlük ağacından `UsagePage == kHIDPage_Button (0x09)` olan butonları toplar.
    public static func collectButtonUsagesFromElements(
        _ elements: [[String: Any]],
        into out: inout Set<Int>
    ) {
        for element in elements {
            if let usagePage = element["UsagePage"] as? Int,
               usagePage == Int(kHIDPage_Button),
               let usage = element["Usage"] as? Int,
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
                        if let uMin = localUsageMin, let uMax = localUsageMax, uMax >= uMin {
                            let clampedMin = max(1, uMin)
                            let clampedMax = min(32, uMax)
                            if clampedMax >= clampedMin {
                                for u in clampedMin...clampedMax {
                                    discoveredButtons.insert(u)
                                }
                            }
                        }
                        for u in localUsages where u >= 1 && u <= 32 {
                            discoveredButtons.insert(u)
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

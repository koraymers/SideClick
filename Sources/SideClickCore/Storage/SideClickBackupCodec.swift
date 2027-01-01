import Foundation

/// Scope of a `.sideclick.json` backup export or selective import (`US-12.1`).
public enum BackupExportScope: String, CaseIterable, Codable, Identifiable, Equatable, Sendable {
    case fullBackup
    case appProfilesOnly
    case gesturesOnly
    case macrosOnly

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .fullBackup:
            return BackupStrings.text(.scopeFullSettingsBackup, language: language)
        case .appProfilesOnly:
            return BackupStrings.text(.scopeAppProfilesOnly, language: language)
        case .gesturesOnly:
            return BackupStrings.text(.scopeGesturesOnly, language: language)
        case .macrosOnly:
            return BackupStrings.text(.scopeMacrosOnly, language: language)
        }
    }
}

/// High-impact action categories highlighted before importing a backup (`US-12.1`).
public enum DangerousActionKind: String, CaseIterable, Codable, Equatable, Hashable, Sendable {
    case forceQuit
    case lockScreen
    case typeText
    case customTextBarAction

    public var title: String {
        localizedTitle(language: AppLanguage.current)
    }

    public func localizedTitle(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .forceQuit:
            return BackupStrings.text(.dangerousActionForceQuit, language: language)
        case .lockScreen:
            return BackupStrings.text(.dangerousActionLockScreen, language: language)
        case .typeText:
            return BackupStrings.text(.dangerousActionTypeText, language: language)
        case .customTextBarAction:
            return BackupStrings.text(.dangerousActionCustomTextBar, language: language)
        }
    }
}

/// A single sensitive action discovered while inspecting a backup prior to import (`US-12.1`).
public struct DangerousImportFinding: Equatable, Identifiable, Sendable {
    public let id: String
    public let kind: DangerousActionKind
    public let sourceLabel: String

    public init(id: String, kind: DangerousActionKind, sourceLabel: String) {
        self.id = id
        self.kind = kind
        self.sourceLabel = sourceLabel
    }
}

/// Versioned `.sideclick.json` backup container supporting full and selective export/import (`US-12.1`).
///
/// Privacy guarantee: Clipboard history entries and Recent Downloads entries are RAM-only and are
/// NEVER included in `SideClickBackupEnvelope`.
public struct SideClickBackupEnvelope: Codable, Equatable, Sendable {
    public static let currentFormatVersion: Int = 1
    public static let fileExtension: String = "sideclick.json"
    public static let maxBackupBytes: Int = 2 * 1024 * 1024

    public var formatVersion: Int
    public var exportedAt: Date
    public var appVersion: String
    public var scope: BackupExportScope
    public var config: AppConfig?
    public var appProfiles: [AppButtonProfile]?
    public var gestures: GestureConfig?
    public var macros: MacroConfig?

    public init(
        formatVersion: Int = SideClickBackupEnvelope.currentFormatVersion,
        exportedAt: Date = Date(),
        appVersion: String = "1.2.0",
        scope: BackupExportScope,
        config: AppConfig? = nil,
        appProfiles: [AppButtonProfile]? = nil,
        gestures: GestureConfig? = nil,
        macros: MacroConfig? = nil
    ) {
        self.formatVersion = formatVersion
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.scope = scope
        self.config = config
        self.appProfiles = appProfiles
        self.gestures = gestures
        self.macros = macros
    }
}

/// Pure, side-effect-free inspection result returned before applying an imported backup (`US-12.1`).
public struct BackupImportInspection: Equatable, Sendable {
    public let envelope: SideClickBackupEnvelope
    public let dangerousFindings: [DangerousImportFinding]

    public var requiresExplicitConfirmation: Bool {
        !dangerousFindings.isEmpty
    }

    public init(
        envelope: SideClickBackupEnvelope,
        dangerousFindings: [DangerousImportFinding]
    ) {
        self.envelope = envelope
        self.dangerousFindings = dangerousFindings
    }
}

/// Validation, compatibility, and safety errors raised while exporting or importing backups (`US-12.1`).
public enum SideClickBackupError: Error, Equatable, Sendable, LocalizedError {
    case fileTooLarge
    case unsupportedFormatVersion(Int)
    case invalidData
    case missingPayloadForScope
    case dangerousActionsConfirmationRequired

    public var errorDescription: String? {
        localizedDescription(language: AppLanguage.current)
    }

    public func localizedDescription(language: AppLanguage = AppLanguage.current) -> String {
        switch self {
        case .fileTooLarge:
            return BackupStrings.text(.errorFileTooLarge, language: language)
        case .unsupportedFormatVersion:
            return BackupStrings.text(.errorUnsupportedVersion, language: language)
        case .invalidData:
            return BackupStrings.text(.invalidBackupFile, language: language)
        case .missingPayloadForScope:
            return BackupStrings.text(.errorMissingPayload, language: language)
        case .dangerousActionsConfirmationRequired:
            return BackupStrings.text(.errorConfirmationRequired, language: language)
        }
    }
}

/// Pure, side-effect-free encoder, inspector, and merger for `.sideclick.json` backups (`US-12.1`).
///
/// Security & Privacy invariants:
/// - Never executes any action, shortcut, or macro during inspection or import.
/// - Enforces a strict 2 MB size cap and rejects unsupported future format versions.
/// - Detects every `.forceQuit`, `.lockScreen`, and `.typeText` action and requires explicit
///   user confirmation before applying them.
/// - Never exports clipboard history or downloads history, and resets clipboard/downloads
///   opt-in flags on full config import so local privacy consent is never bypassed.
public enum SideClickBackupCodec: Sendable {
    private struct EnvelopeVersionHeader: Decodable {
        let formatVersion: Int
    }

    /// Exports either a full sanitized `AppConfig` backup or a selective subset for `scope`.
    public static func exportBackup(
        from config: AppConfig,
        scope: BackupExportScope,
        appVersion: String = "1.2.0",
        exportedAt: Date = Date()
    ) throws -> Data {
        let cleanAppVersion = sanitizeAppVersion(appVersion)
        let envelope: SideClickBackupEnvelope

        switch scope {
        case .fullBackup:
            let sanitized = sanitizeFullConfig(config)
            envelope = SideClickBackupEnvelope(
                formatVersion: SideClickBackupEnvelope.currentFormatVersion,
                exportedAt: exportedAt,
                appVersion: cleanAppVersion,
                scope: .fullBackup,
                config: sanitized,
                appProfiles: nil,
                gestures: nil,
                macros: nil
            )

        case .appProfilesOnly:
            let sanitizedProfiles = sanitizeAppProfiles(config.appButtonProfiles)
            envelope = SideClickBackupEnvelope(
                formatVersion: SideClickBackupEnvelope.currentFormatVersion,
                exportedAt: exportedAt,
                appVersion: cleanAppVersion,
                scope: .appProfilesOnly,
                config: nil,
                appProfiles: sanitizedProfiles,
                gestures: nil,
                macros: nil
            )

        case .gesturesOnly:
            let sanitizedGestures = sanitizeGestures(config.gestures)
            envelope = SideClickBackupEnvelope(
                formatVersion: SideClickBackupEnvelope.currentFormatVersion,
                exportedAt: exportedAt,
                appVersion: cleanAppVersion,
                scope: .gesturesOnly,
                config: nil,
                appProfiles: nil,
                gestures: sanitizedGestures,
                macros: nil
            )

        case .macrosOnly:
            let sanitizedMacros = config.macros.sanitized()
            envelope = SideClickBackupEnvelope(
                formatVersion: SideClickBackupEnvelope.currentFormatVersion,
                exportedAt: exportedAt,
                appVersion: cleanAppVersion,
                scope: .macrosOnly,
                config: nil,
                appProfiles: nil,
                gestures: nil,
                macros: sanitizedMacros
            )
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        let data: Data
        do {
            data = try encoder.encode(envelope)
        } catch {
            throw SideClickBackupError.invalidData
        }

        guard data.count <= SideClickBackupEnvelope.maxBackupBytes else {
            throw SideClickBackupError.fileTooLarge
        }
        return data
    }

    /// Validates, decodes, and scans a backup file without executing any action or mutating state.
    public static func inspectImport(from data: Data) throws -> BackupImportInspection {
        guard data.count <= SideClickBackupEnvelope.maxBackupBytes else {
            throw SideClickBackupError.fileTooLarge
        }
        guard !data.isEmpty else {
            throw SideClickBackupError.invalidData
        }

        let headerDecoder = JSONDecoder()
        let header: EnvelopeVersionHeader
        do {
            header = try headerDecoder.decode(EnvelopeVersionHeader.self, from: data)
        } catch {
            throw SideClickBackupError.invalidData
        }

        guard header.formatVersion >= 1,
              header.formatVersion <= SideClickBackupEnvelope.currentFormatVersion else {
            throw SideClickBackupError.unsupportedFormatVersion(header.formatVersion)
        }

        let decoder = makeBackupDecoder()
        let envelope: SideClickBackupEnvelope
        do {
            envelope = try decoder.decode(SideClickBackupEnvelope.self, from: data)
        } catch {
            throw SideClickBackupError.invalidData
        }

        try validatePayloadPresence(for: envelope)
        let findings = scanDangerousFindings(in: envelope)

        return BackupImportInspection(
            envelope: envelope,
            dangerousFindings: findings
        )
    }

    /// Applies an inspected backup onto `current`, enforcing explicit confirmation for sensitive actions,
    /// full sanitization, and local privacy opt-in safety for Clipboard and Downloads rings.
    /// Throws `fileTooLarge` when the merged settings could not be loaded again after being saved.
    public static func applyImport(
        _ inspection: BackupImportInspection,
        onto current: AppConfig,
        userConfirmedDangerousActions: Bool
    ) throws -> AppConfig {
        let envelope = inspection.envelope

        guard envelope.formatVersion >= 1,
              envelope.formatVersion <= SideClickBackupEnvelope.currentFormatVersion else {
            throw SideClickBackupError.unsupportedFormatVersion(envelope.formatVersion)
        }

        try validatePayloadPresence(for: envelope)

        // Defense-in-depth: re-verify findings from the envelope itself so confirmation cannot be bypassed.
        let verifiedFindings = scanDangerousFindings(in: envelope)
        let requiresConfirmation = inspection.requiresExplicitConfirmation || !verifiedFindings.isEmpty
        if requiresConfirmation && !userConfirmedDangerousActions {
            throw SideClickBackupError.dangerousActionsConfirmationRequired
        }

        let merged: AppConfig
        switch envelope.scope {
        case .fullBackup:
            guard var imported = envelope.config else {
                throw SideClickBackupError.missingPayloadForScope
            }
            imported.schemaVersion = AppConfig.currentSchemaVersion
            // Privacy consent is local-only: imported backups may never silently opt into
            // Clipboard history monitoring, Clipboard auto-paste, or Downloads folder access.
            imported.appWheelDynamicModes.clipboardRingEnabled = false
            imported.appWheelDynamicModes.clipboardAutoPaste = false
            imported.appWheelDynamicModes.downloadsRingEnabled = false
            imported.menuBarShowItemsOnHover = false
            imported.textBar.isEnabled = false
            imported.textBar.allowOnlineActions = false
            imported.cmdTab.isEnabled = false
            imported.cmdTab.nativeMode = .off
            imported.cmdTab.screenRecordingSkipped = false
            imported.protectionIndicator.isEnabled = false
            imported.cmdTab.appearance.searchBrowserTabs = false
            DockPreviewConfigSanitizer.resetUntrustedConsentFlags(&imported.dockPreview)
            WindowManagerConfigSanitizer.resetUntrustedConsentFlags(&imported.windowManager)
            merged = sanitizeFullConfig(imported)

        case .appProfilesOnly:
            guard let profiles = envelope.appProfiles else {
                throw SideClickBackupError.missingPayloadForScope
            }
            var updated = current
            updated.appButtonProfiles = sanitizeAppProfiles(profiles)
            merged = ConfigStore.sanitize(updated)

        case .gesturesOnly:
            guard let gestures = envelope.gestures else {
                throw SideClickBackupError.missingPayloadForScope
            }
            var updated = current
            updated.gestures = sanitizeGestures(gestures)
            merged = ConfigStore.sanitize(updated)

        case .macrosOnly:
            guard let macros = envelope.macros else {
                throw SideClickBackupError.missingPayloadForScope
            }
            var updated = current
            updated.macros = macros.sanitized()
            merged = ConfigStore.sanitize(updated)
        }

        // Backups may be larger than the settings file limit. Settings above that limit would be treated as
        // corrupt and reset on the next launch, so reject them here while the current settings are untouched.
        guard try ConfigStore.encodedForStorage(merged).count <= ConfigStore.maxConfigFileBytes else {
            throw SideClickBackupError.fileTooLarge
        }
        return merged
    }

    // MARK: - Validation & Decoding Helpers

    private static func makeBackupDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            if let isoString = try? container.decode(String.self) {
                let fractional = ISO8601DateFormatter()
                fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                if let date = fractional.date(from: isoString) {
                    return date
                }
                let standard = ISO8601DateFormatter()
                standard.formatOptions = [.withInternetDateTime]
                if let date = standard.date(from: isoString) {
                    return date
                }
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Unsupported date format in backup envelope."
                )
            }
            if let timestamp = try? container.decode(Double.self) {
                return Date(timeIntervalSinceReferenceDate: timestamp)
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Missing or invalid date value in backup envelope."
            )
        }
        return decoder
    }

    private static func validatePayloadPresence(for envelope: SideClickBackupEnvelope) throws {
        switch envelope.scope {
        case .fullBackup:
            guard envelope.config != nil else {
                throw SideClickBackupError.missingPayloadForScope
            }
        case .appProfilesOnly:
            guard envelope.appProfiles != nil else {
                throw SideClickBackupError.missingPayloadForScope
            }
        case .gesturesOnly:
            guard envelope.gestures != nil else {
                throw SideClickBackupError.missingPayloadForScope
            }
        case .macrosOnly:
            guard envelope.macros != nil else {
                throw SideClickBackupError.missingPayloadForScope
            }
        }
    }

    // MARK: - Dangerous Action Scanning (Pure, Zero Execution)

    private static func scanDangerousFindings(in envelope: SideClickBackupEnvelope) -> [DangerousImportFinding] {
        var findings: [DangerousImportFinding] = []

        switch envelope.scope {
        case .fullBackup:
            if let config = envelope.config {
                scanFullConfig(config, into: &findings)
            }
        case .appProfilesOnly:
            if let profiles = envelope.appProfiles {
                scanAppProfiles(profiles, into: &findings)
            }
        case .gesturesOnly:
            if let gestures = envelope.gestures {
                scanGestures(gestures, into: &findings)
            }
        case .macrosOnly:
            if let macros = envelope.macros {
                scanMacros(macros, into: &findings)
            }
        }

        return findings
    }

    private static func scanFullConfig(_ config: AppConfig, into findings: inout [DangerousImportFinding]) {
        // 1. Global button mappings
        for (index, mapping) in config.mappings.enumerated() {
            if let kind = dangerousKind(for: mapping.action) {
                let triggerLabel = mapping.trigger.localizedTitle(language: .english)
                findings.append(
                    DangerousImportFinding(
                        id: "mapping:\(index):\(mapping.id.uuidString):\(kind.rawValue)",
                        kind: kind,
                        sourceLabel: "Button Mapping — \(triggerLabel)"
                    )
                )
            }
        }

        // 2. Per-button multi-click slots (Single Click, Double Click, Hold)
        for buttonNumber in config.buttonClickSlots.keys.sorted() {
            guard let slots = config.buttonClickSlots[buttonNumber] else { continue }
            let buttonTitle = MouseButtonLabel.title(for: buttonNumber, language: .english)
            let slotEntries: [(String, String, ShortcutAction?)] = [
                ("singleClick", "Single Click", slots.singleClick),
                ("doubleClick", "Double Click", slots.doubleClick),
                ("hold", "Hold", slots.hold)
            ]
            for (slotKey, slotLabel, action) in slotEntries {
                if let action, let kind = dangerousKind(for: action) {
                    findings.append(
                        DangerousImportFinding(
                            id: "clickSlot:\(buttonNumber):\(slotKey):\(kind.rawValue)",
                            kind: kind,
                            sourceLabel: "\(buttonTitle) (\(slotLabel))"
                        )
                    )
                }
            }
        }

        // 3. Per-app button profiles
        scanAppProfiles(config.appButtonProfiles, into: &findings)

        // 4. Gestures & hold+wheel bindings
        scanGestures(config.gestures, into: &findings)

        // 5. Macros (Type Text, Lock Screen, Force Quit)
        scanMacros(config.macros, into: &findings)

        // 6. App Wheel 2.0 slices (global & per-app, including nested groups)
        scanWheel2Slices(
            config.appWheel2.globalSlices,
            idPrefix: "wheel2:global",
            scopeLabel: "App Wheel",
            into: &findings
        )
        for (paletteIndex, palette) in config.appWheel2.perAppPalettes.enumerated() {
            let paletteName = palette.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = paletteName.isEmpty ? "App Wheel" : "App Wheel (\(paletteName))"
            scanWheel2Slices(
                palette.slices,
                idPrefix: "wheel2:app:\(paletteIndex):\(palette.id.uuidString)",
                scopeLabel: label,
                into: &findings
            )
        }

        // 7. Device-specific button overrides
        for (deviceIndex, profile) in config.deviceProfiles.profiles.enumerated() {
            let deviceName = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            let label = deviceName.isEmpty ? "Device Profile" : deviceName
            for buttonNumber in profile.buttonOverrides.keys.sorted() {
                if case .custom(let action) = profile.buttonOverrides[buttonNumber],
                   let kind = dangerousKind(for: action) {
                    let buttonTitle = MouseButtonLabel.title(for: buttonNumber, language: .english)
                    findings.append(
                        DangerousImportFinding(
                            id: "deviceProfile:\(deviceIndex):\(profile.id.uuidString):button:\(buttonNumber):\(kind.rawValue)",
                            kind: kind,
                            sourceLabel: "\(label) — \(buttonTitle)"
                        )
                    )
                }
            }
        }

        // 8. Text Bar custom actions (scripts, shortcuts, external URLs, AI prompts)
        for (tbIdx, action) in config.textBar.customActions.enumerated() {
            switch action.kind {
            case .javaScript, .appleShortcut, .pressShortcut, .openURL:
                findings.append(
                    DangerousImportFinding(
                        id: "textBar:\(tbIdx):\(action.id):\(action.kind.rawValue)",
                        kind: .customTextBarAction,
                        sourceLabel: "Text Bar — \(action.name) (\(action.kind.rawValue))"
                    )
                )
            case .aiPrompt:
                break
            }
        }

        for (pIdx, provider) in config.textBar.aiProviders.enumerated() where provider.kind == .customOpenAI {
            findings.append(
                DangerousImportFinding(
                    id: "textBar:aiProvider:\(pIdx):\(provider.id)",
                    kind: .customTextBarAction,
                    sourceLabel: "Text Bar AI Provider — \(provider.model) (customOpenAI)"
                )
            )
        }

        // 8. Horizontal tilt-wheel actions
        if let leftAction = config.horizontalTilt.tiltLeftAction,
           let kind = dangerousKind(for: leftAction) {
            findings.append(
                DangerousImportFinding(
                    id: "horizontalTilt:left:\(kind.rawValue)",
                    kind: kind,
                    sourceLabel: "Tilt Wheel Left"
                )
            )
        }
        if let rightAction = config.horizontalTilt.tiltRightAction,
           let kind = dangerousKind(for: rightAction) {
            findings.append(
                DangerousImportFinding(
                    id: "horizontalTilt:right:\(kind.rawValue)",
                    kind: kind,
                    sourceLabel: "Tilt Wheel Right"
                )
            )
        }
    }

    private static func scanAppProfiles(
        _ profiles: [AppButtonProfile],
        into findings: inout [DangerousImportFinding]
    ) {
        for (profileIndex, profile) in profiles.enumerated() {
            let cleanName = profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            let profileLabel = cleanName.isEmpty ? "App Profile" : cleanName
            for buttonNumber in profile.buttonOverrides.keys.sorted() {
                if case .custom(let action) = profile.buttonOverrides[buttonNumber],
                   let kind = dangerousKind(for: action) {
                    let buttonTitle = MouseButtonLabel.title(for: buttonNumber, language: .english)
                    findings.append(
                        DangerousImportFinding(
                            id: "appProfile:\(profileIndex):\(profile.id.uuidString):button:\(buttonNumber):\(kind.rawValue)",
                            kind: kind,
                            sourceLabel: "\(profileLabel) — \(buttonTitle)"
                        )
                    )
                }
            }
        }
    }

    private static func scanGestures(
        _ gestures: GestureConfig,
        into findings: inout [DangerousImportFinding]
    ) {
        for (bindingIndex, binding) in gestures.bindings.enumerated() {
            let buttonTitle = MouseButtonLabel.title(for: binding.buttonNumber, language: .english)
            for direction in GestureDirection.allCases {
                if let action = binding.directions[direction],
                   let kind = dangerousKind(for: action) {
                    let dirTitle = direction.localizedTitle(language: .english)
                    findings.append(
                        DangerousImportFinding(
                            id: "gesture:\(bindingIndex):\(binding.id.uuidString):dir:\(direction.rawValue):\(kind.rawValue)",
                            kind: kind,
                            sourceLabel: "Gesture — \(buttonTitle) (\(dirTitle))"
                        )
                    )
                }
            }
            if let wheelUp = binding.wheelUpAction,
               let kind = dangerousKind(for: wheelUp) {
                findings.append(
                    DangerousImportFinding(
                        id: "gesture:\(bindingIndex):\(binding.id.uuidString):wheelUp:\(kind.rawValue)",
                        kind: kind,
                        sourceLabel: "Gesture — \(buttonTitle) (Wheel Up)"
                    )
                )
            }
            if let wheelDown = binding.wheelDownAction,
               let kind = dangerousKind(for: wheelDown) {
                findings.append(
                    DangerousImportFinding(
                        id: "gesture:\(bindingIndex):\(binding.id.uuidString):wheelDown:\(kind.rawValue)",
                        kind: kind,
                        sourceLabel: "Gesture — \(buttonTitle) (Wheel Down)"
                    )
                )
            }
        }
    }

    private static func scanMacros(
        _ macroConfig: MacroConfig,
        into findings: inout [DangerousImportFinding]
    ) {
        for (macroIndex, macro) in macroConfig.macros.enumerated() {
            let cleanName = macro.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let macroLabel = cleanName.isEmpty ? "Untitled Macro" : cleanName
            for (stepIndex, step) in macro.steps.enumerated() {
                if let kind = dangerousKind(for: step.kind) {
                    findings.append(
                        DangerousImportFinding(
                            id: "macro:\(macroIndex):\(macro.id.uuidString):step:\(stepIndex):\(kind.rawValue)",
                            kind: kind,
                            sourceLabel: "Macro: \(macroLabel) (Step \(stepIndex + 1))"
                        )
                    )
                }
            }
        }
    }

    private static func scanWheel2Slices(
        _ slices: [Wheel2Slice],
        idPrefix: String,
        scopeLabel: String,
        into findings: inout [DangerousImportFinding]
    ) {
        for (index, slice) in slices.enumerated() {
            let cleanTitle = slice.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let sliceLabel = cleanTitle.isEmpty ? scopeLabel : "\(scopeLabel) — \(cleanTitle)"
            switch slice.action {
            case .builtInAction(let systemAction):
                if let kind = dangerousKind(for: systemAction) {
                    findings.append(
                        DangerousImportFinding(
                            id: "\(idPrefix):slice:\(index):\(slice.id.uuidString):\(kind.rawValue)",
                            kind: kind,
                            sourceLabel: sliceLabel
                        )
                    )
                }
            case .nestedGroup(let children):
                scanWheel2Slices(
                    children,
                    idPrefix: "\(idPrefix):group:\(index):\(slice.id.uuidString)",
                    scopeLabel: sliceLabel,
                    into: &findings
                )
            case .macOSShortcut:
                findings.append(
                    DangerousImportFinding(
                        id: "\(idPrefix):slice:\(index):\(slice.id.uuidString):macOSShortcut",
                        kind: .customTextBarAction,
                        sourceLabel: sliceLabel
                    )
                )
            case .webURL:
                findings.append(
                    DangerousImportFinding(
                        id: "\(idPrefix):slice:\(index):\(slice.id.uuidString):webURL",
                        kind: .customTextBarAction,
                        sourceLabel: sliceLabel
                    )
                )
            case .macro, .launchItem:
                break
            }
        }
    }

    private static func dangerousKind(for action: ShortcutAction) -> DangerousActionKind? {
        switch action {
        case .systemAction(let systemAction):
            return dangerousKind(for: systemAction)
        case .keyCombo, .disabled:
            return nil
        }
    }

    private static func dangerousKind(for systemAction: SystemAction) -> DangerousActionKind? {
        switch systemAction {
        case .forceQuit:
            return .forceQuit
        case .lockScreen:
            return .lockScreen
        default:
            return nil
        }
    }

    private static func dangerousKind(for stepKind: MacroStepKind) -> DangerousActionKind? {
        switch stepKind {
        case .typeText:
            return .typeText
        case .builtInAction(let systemAction):
            return dangerousKind(for: systemAction)
        case .sendShortcut, .wait, .openOrFocusApp, .macOSShortcut:
            return nil
        }
    }

    // MARK: - Sanitization Helpers

    private static func sanitizeFullConfig(_ config: AppConfig) -> AppConfig {
        var copy = ConfigStore.sanitize(config)
        copy.appButtonProfiles = sanitizeAppProfiles(copy.appButtonProfiles)
        copy.gestures = sanitizeGestures(copy.gestures)
        copy.macros = copy.macros.sanitized()
        copy.pointer = copy.pointer.sanitized()
        copy.appWheel2 = copy.appWheel2.sanitized()
        copy.advancedScroll = copy.advancedScroll.sanitized()
        copy.horizontalTilt = copy.horizontalTilt.sanitized()
        copy.screenEdgeScroll = copy.screenEdgeScroll.sanitized()
        copy.deviceProfiles = DeviceProfilesConfig(
            isEnabled: copy.deviceProfiles.isEnabled,
            profiles: copy.deviceProfiles.profiles.map { $0.sanitized() }
        )
        copy.buttonClickSlots = Dictionary(
            uniqueKeysWithValues: copy.buttonClickSlots
                .filter { MouseButtonLabel.isRemappable($0.key) }
                .map { ($0.key, $0.value.sanitized()) }
        )
        return copy
    }

    private static func sanitizeAppProfiles(_ profiles: [AppButtonProfile]) -> [AppButtonProfile] {
        var result: [AppButtonProfile] = []
        result.reserveCapacity(min(profiles.count, ConfigStore.maxExceptionsCount))
        var seenBundleIDs = Set<String>()

        for profile in profiles {
            let cleanBundleID = truncate(
                profile.bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines),
                maxLength: ConfigStore.maxStringLength
            )
            guard !cleanBundleID.isEmpty,
                  seenBundleIDs.insert(cleanBundleID.lowercased()).inserted else {
                continue
            }

            let rawDisplay = truncate(
                profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                maxLength: ConfigStore.maxStringLength
            )
            let cleanDisplay = rawDisplay.isEmpty ? cleanBundleID : rawDisplay
            let cleanTemplate = profile.templateId.flatMap { raw -> String? in
                let trimmed = truncate(raw.trimmingCharacters(in: .whitespacesAndNewlines), maxLength: ConfigStore.maxStringLength)
                return trimmed.isEmpty ? nil : trimmed
            }
            let cleanOverrides = profile.buttonOverrides.filter { MouseButtonLabel.isRemappable($0.key) }

            result.append(
                AppButtonProfile(
                    id: profile.id,
                    bundleIdentifier: cleanBundleID,
                    displayName: cleanDisplay,
                    buttonOverrides: cleanOverrides,
                    templateId: cleanTemplate
                )
            )

            if result.count >= ConfigStore.maxExceptionsCount {
                break
            }
        }

        return result
    }

    private static func sanitizeGestures(_ gestures: GestureConfig) -> GestureConfig {
        let cleanBindings: [GestureBinding] = gestures.bindings
            .filter { MouseButtonLabel.isRemappable($0.buttonNumber) }
            .prefix(ConfigStore.maxMappingsCount)
            .map { binding in
                GestureBinding(
                    id: binding.id,
                    buttonNumber: binding.buttonNumber,
                    sectorMode: binding.sectorMode,
                    deadzonePt: GestureBinding.clampDeadzone(binding.deadzonePt),
                    directions: binding.directions,
                    wheelUpAction: binding.wheelUpAction,
                    wheelDownAction: binding.wheelDownAction,
                    isEnabled: binding.isEnabled
                )
            }

        let safeAutoScrollButton = MouseButtonLabel.isRemappable(gestures.autoScrollButtonNumber)
            ? gestures.autoScrollButtonNumber
            : 2
        let safeDragScrollButton = MouseButtonLabel.isRemappable(gestures.dragScrollButtonNumber)
            ? gestures.dragScrollButtonNumber
            : 3

        return GestureConfig(
            isEnabled: gestures.isEnabled,
            showCompassHUD: gestures.showCompassHUD,
            showMotionTrail: gestures.showMotionTrail,
            bindings: cleanBindings,
            autoScrollEnabled: gestures.autoScrollEnabled,
            autoScrollButtonNumber: safeAutoScrollButton,
            autoScrollSensitivity: GestureConfig.clampSensitivity(gestures.autoScrollSensitivity),
            dragScrollEnabled: gestures.dragScrollEnabled,
            dragScrollButtonNumber: safeDragScrollButton,
            smoothSpacesTransitionEnabled: gestures.smoothSpacesTransitionEnabled
        )
    }

    private static func sanitizeAppVersion(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "1.2.0" }
        return truncate(trimmed, maxLength: 64)
    }

    private static func truncate(_ value: String, maxLength: Int) -> String {
        guard value.count > maxLength else { return value }
        return String(value.prefix(maxLength))
    }
}

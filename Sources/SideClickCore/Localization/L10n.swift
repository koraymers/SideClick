import Foundation

/// SideClick'in desteklediği 8 arayüz dili (macOS sistem diline göre otomatik seçilir).
public enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case turkish = "tr"
    case english = "en"
    case spanish = "es"
    case simplifiedChinese = "zh-Hans"
    case german = "de"
    case french = "fr"
    case italian = "it"
    case russian = "ru"

    public var id: String { rawValue }

    /// Dilin kendi native adı (dil seçici menüsü için).
    public var nativeName: String {
        switch self {
        case .turkish: return "Türkçe"
        case .english: return "English"
        case .spanish: return "Español"
        case .simplifiedChinese: return "简体中文"
        case .german: return "Deutsch"
        case .french: return "Français"
        case .italian: return "Italiano"
        case .russian: return "Русский"
        }
    }

    /// macOS tercih edilen dil listesine göre en uygun dili belirler.
    public static func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for lang in preferredLanguages {
            let normalized = lang.lowercased()
            if normalized == "tr" || normalized.hasPrefix("tr-") || normalized.hasPrefix("tr_") {
                return .turkish
            }
            if normalized == "es" || normalized.hasPrefix("es-") || normalized.hasPrefix("es_") {
                return .spanish
            }
            if normalized == "de" || normalized.hasPrefix("de-") || normalized.hasPrefix("de_") {
                return .german
            }
            if normalized == "fr" || normalized.hasPrefix("fr-") || normalized.hasPrefix("fr_") {
                return .french
            }
            if normalized == "it" || normalized.hasPrefix("it-") || normalized.hasPrefix("it_") {
                return .italian
            }
            if normalized == "ru" || normalized.hasPrefix("ru-") || normalized.hasPrefix("ru_") {
                return .russian
            }
            if normalized == "zh" || normalized.hasPrefix("zh-hans") || normalized.hasPrefix("zh-cn")
                || normalized.hasPrefix("zh-sg") || normalized.hasPrefix("zh_") || normalized.hasPrefix("zh-") {
                return .simplifiedChinese
            }
            if normalized == "en" || normalized.hasPrefix("en-") || normalized.hasPrefix("en_") {
                return .english
            }
        }
        return .english
    }

    private static let overrideStorage = LanguageOverrideBox()

    public static func setOverride(_ language: AppLanguage?) {
        overrideStorage.set(language)
    }

    public static var override: AppLanguage? {
        overrideStorage.get()
    }

    public static var current: AppLanguage {
        overrideStorage.get() ?? resolve(preferredLanguages: Locale.preferredLanguages)
    }
}

private final class LanguageOverrideBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value: AppLanguage?

    func get() -> AppLanguage? {
        lock.lock()
        let current = value
        lock.unlock()
        return current
    }

    func set(_ newValue: AppLanguage?) {
        lock.lock()
        value = newValue
        lock.unlock()
    }
}

/// Tüm kullanıcı arayüzü ve model metinlerinin derleme-zamanı güvenli lokalizasyon anahtarları.
public enum L10nKey: String, CaseIterable, Sendable {
    // Genel & Uygulama
    case appName
    case quitApp
    case cancel
    case save
    case add
    case edit
    case delete
    case back
    case next
    case close
    case reset
    case refreshStatus
    case active
    case paused
    case stopped
    case permissionRequired
    case failedToStartCheckPermissions

    // Sekmeler
    case tabMappings
    case tabScroll
    case tabExceptions
    case tabMonitor
    case tabPermissions
    case tabGeneral
    case tabContact

    // Menü Çubuğu
    case menuSmoothScroll
    case menuReverseScroll
    case menuResume
    case menuPause
    case menuOpenPreferences
    case menuConfigurePermissions
    case menuLastTriggered
    case menuActiveShortcutsHeader

    // İletişim & Geri Bildirim
    case contactHeaderSubtitle
    case contactDeveloperLabel
    case contactEmailMeButton
    case contactCopyEmailButton
    case contactEmailCopied
    case contactFormSectionTitle
    case contactCategoryLabel
    case contactCategoryFeedback
    case contactCategoryBug
    case contactCategoryFeature
    case contactSubjectPlaceholder
    case contactMessagePlaceholder
    case contactIncludeSystemInfo
    case contactSendViaMailButton
    case contactDefaultBodyHint
    case contactMailOpenedNotice
    case buyMeACoffeeTooltip

    // Tema & Renkler
    case themeSectionTitle
    case themeSurfaceStyleLabel
    case themeAccentColorLabel
    case themeGlassIntensityLabel
    case themeLanguageAuto
    case themeStyleFrostedAuto
    case themeStyleFrostedDark
    case themeStyleFrostedLight
    case themeStyleClassic
    case colorAmber
    case colorBlue
    case colorGreen
    case colorCyan
    case colorPurple
    case colorPink
    case colorOrange
    case colorRed

    // Onboarding
    case onboardingStepAccessibility
    case onboardingStepInputMonitoring
    case onboardingStepReady
    case onboardingWelcomeTitle
    case onboardingWelcomeSubtitle
    case onboardingHeroKeywordLocal
    case onboardingHeroKeywordNoCloud
    case onboardingHeroKeywordNoDataAccess
    case onboardingStartSetup
    case onboardingPermissionPopupTitle
    case onboardingWhyWeNeedThis
    case onboardingStepByStepTitle
    case onboardingAccessibilityTitle
    case onboardingAccessibilityWhyHighlight
    case onboardingAccessibilityMinOptionTitle
    case onboardingAccessibilityMinStep1
    case onboardingAccessibilityMinStep2
    case onboardingAccessibilityMinStep3
    case onboardingAccessibilityGlobalNote
    case onboardingOpenAccessibilitySettings
    case onboardingInputMonitoringTitle
    case onboardingInputMonitoringWhyHighlight
    case onboardingInputMonitoringStep1
    case onboardingInputMonitoringStep2
    case onboardingInputMonitoringStep3
    case onboardingOpenInputMonitoringSettings
    case onboardingRevealAppInFinder
    case onboardingStatusGranted
    case onboardingStatusWaiting
    case onboardingStatusAlreadyWorking
    case onboardingReadyToProceed
    case onboardingOptionalInputNote
    case onboardingSkipOptionalInput
    case onboardingCelebrationTitle
    case onboardingCelebrationSubtitle
    case onboardingStartUsingCTA
    case onboardingPillLocal
    case onboardingPillAccessibility
    case onboardingPillReady
    case onboardingReopenButton

    // Kısayollar Ekranı
    case mappingsPermissionBanner
    case mappingsOpenPermissions
    case mappingsEmptyTitle
    case mappingsEmptySubtitle
    case mappingsAddFirst
    case mappingsAddNew
    case mappingsPresets
    case mappingsSafetyFooter
    case mappingsLastTriggeredPrefix
    case presetConfirmTitle
    case presetConfirmReplace
    case presetConfirmKeepExisting

    // Kısayol Düzenleyici
    case editorTitleNew
    case editorTitleEdit
    case editorSectionTrigger
    case editorMouseButton
    case editorDetectButton
    case editorListeningPressButton
    case editorDetectHint
    case editorConflictWarning
    case editorReplaceConflictingShortcut
    case overrideActionMenuTitle
    case openLoginItemsButton
    case editorSectionAction
    case editorActionKind
    case editorKindKeyCombo
    case editorKindPredefined
    case editorKindDisable
    case editorKeyboardShortcut
    case editorMediaKeyHint
    case editorPredefinedFunction
    case editorDisableDescription
    case editorSectionDetails
    case editorNotePlaceholder
    case editorMappingEnabled
    case recorderClickToRecord
    case recorderPressKeyHint
    case recorderClearTooltip
    case recorderQuickKeysMenu
    case recorderQuickFunctionKeys
    case recorderQuickSpecialKeys

    // Kaydırma Ayarları (Mos + Hazır Kaydırma Profilleri)
    case scrollPresetsSectionTitle
    case scrollPresetDefaultTitle
    case scrollPresetDefaultDesc
    case scrollPresetIPhoneTitle
    case scrollPresetIPhoneDesc
    case scrollPresetTrackpadTitle
    case scrollPresetTrackpadDesc
    case scrollPresetFastTitle
    case scrollPresetFastDesc
    case scrollPresetClassicTitle
    case scrollPresetClassicDesc
    case scrollPresetCustomTitle
    case scrollPresetCustomDesc
    case scrollSectionBasic
    case scrollSectionBasicFooter
    case scrollSmoothToggle
    case scrollReverseToggle
    case scrollReverseHorizontalToggle
    case scrollBlockHorizontalToggle
    case scrollSectionPhysics
    case scrollStep
    case scrollSpeed
    case scrollDuration
    case scrollSectionHotkeys
    case scrollSectionHotkeysFooter
    case scrollToggleHorizontalKey
    case scrollDashKey
    case scrollDashMultiplier
    case scrollBlockSmoothKey
    case scrollTestInMonitor
    case scrollResetDefaults

    // İstisnalar
    case exceptionsModeLabel
    case exceptionsBlacklistTitle
    case exceptionsBlacklistDesc
    case exceptionsWhitelistTitle
    case exceptionsWhitelistDesc
    case exceptionsEmptyTitle
    case exceptionsEmptySubtitle
    case exceptionsPickApp
    case exceptionsAddFromRunning
    case exceptionsNoRunningApps
    case exceptionsCustomSpeedBadge
    case exceptionsMiniSmooth
    case exceptionsMiniReverse
    case exceptionsMiniButtons
    case exceptionsDetailTooltip
    case exceptionsEnabledFeatures
    case exceptionsCustomPhysicsSection
    case exceptionsUseCustomPhysics

    // Canlı Monitör
    case monitorWindowTitle
    case monitorDetachedButton
    case monitorDetachedHelp
    case monitorActiveApp
    case monitorExceptionPrefix
    case monitorAddException
    case monitorPause
    case monitorResume
    case monitorClear
    case monitorWaveformTitle
    case monitorLegendRaw
    case monitorLegendSmooth
    case monitorEventsTitle
    case monitorEmptyPrompt
    case monitorEmptySubprompt
    case monitorKindShortcut
    case monitorKindButton
    case monitorKindScrollRaw
    case monitorKindScrollSmooth
    case monitorKindInternal

    // İzinler Ekranı
    case permissionsHeaderTitle
    case permissionsHeaderSubtitle
    case permissionsAccessibilityCardTitle
    case permissionsAccessibilityCardDesc
    case permissionsInputCardTitle
    case permissionsInputCardDesc
    case permissionsMinimumWorkingBanner
    case permissionsWaitingAutoRefresh
    case permissionsRequestButton
    case permissionsOpenSettingsButton
    case permissionsRebuildTipTitle
    case permissionsRebuildTipBody
    case permissionsNotInApplicationsTip

    // Genel Ayarlar
    case generalSectionStartup
    case generalLaunchAtLogin
    case generalSectionBackup
    case generalExportJSON
    case generalImportJSON
    case generalResetAll
    case generalConfigFilePath
    case generalSectionAbout
    case generalAppLabel
    case generalVersionLabel
    case generalArchLabel
    case generalDistLabel
    case generalLanguageLabel
    case generalResetConfirmTitle

    // Fare Buton Etiketleri
    case mouseButtonLeftProtected
    case mouseButtonRightProtected
    case mouseButtonMiddle
    case mouseButtonSide1
    case mouseButtonSide2
    case actionDisableClick

    // Kaydırma Modifier Seçenekleri
    case scrollModNone
    case scrollModShift
    case scrollModOption
    case scrollModControl
    case scrollModCommand

    // Ön Tanımlı Kategoriler
    case catNavigation
    case catEditing
    case catDesktopWindows
    case catZoom
    case catMediaAudioBrightness
    case catSystemTools
    case catMouseMacros
    case catSideClickControl

    // Hazır Şablonlar
    case presetStandardTitle
    case presetStandardSubtitle
    case presetProductivityTitle
    case presetProductivitySubtitle
    case presetMediaTitle
    case presetMediaSubtitle

    // Durum Mesajları
    case statusDefaultsRestored
    case statusScrollDefaultsRestored
    case statusAppBundleError
    case statusExportTitle
    case statusImportTitle
    case statusPickAppTitle
    case statusUnknownApp

    // İnteraktif Fare Şeması (Visual Mouse Map)
    case mouseMapTitle
    case mouseMapSubtitle
    case mouseMapPressToTestHint
    case mouseMapUnassigned
    case mouseMapClickToBind
    case mouseMapExtraButtonsTitle
    case mouseMapLivePressedBadge
    case mouseMapProtectedHint

    // Buzlu Cam Mini OSD HUD
    case hudSectionTitle
    case hudEnabledToggle
    case hudEnabledDesc
    case hudTestButton
    case hudSmoothScrollOn
    case hudSmoothScrollOff
    case hudReverseScrollOn
    case hudReverseScrollOff
    case hudPresetChanged
    case hudPausedTitle
    case hudPausedSubtitle
    case hudResumedTitle
    case hudResumedSubtitle

    // Global Klavye Kısayolu ile Duraklatma
    case pauseHotkeyLabel
    case pauseHotkeyDesc
    case pauseHotkeyNotSet
    case pauseHotkeyRequiresModifier
    case pauseHotkeyResetDefault

    // Radyal Uygulama Tekerleği (App Wheel)
    case tabAppWheel
    case wheelHeaderTitle
    case wheelHeaderSubtitle
    case wheelEnableToggle
    case wheelTestButton
    case wheelTriggerSectionTitle
    case wheelTriggerKeyLabel
    case wheelTriggerFnOption
    case wheelTriggerCustomOption
    case wheelTriggerDisabledOption
    case wheelActivationModeLabel
    case wheelModeHoldAndRelease
    case wheelModeTapToToggle
    case wheelSourceCustom
    case wheelSourceRunning
    case wheelPositionModeLabel
    case wheelPositionCursor
    case wheelPositionCenter
    case wheelFnGlobeTip
    case wheelAddAppButton
    case wheelAddFileOrFolderButton
    case wheelAddRunningMenu
    case wheelResetDefaultApps
    case wheelDropZoneHint
    case wheelHideOthersOption
    case wheelToggleHideOption
    case wheelActivateAllWindowsOption
    case wheelAppearanceSectionTitle
    case wheelDiameterLabel
    case wheelThicknessLabel
    case wheelIconSizeLabel
    case wheelShowCenterLabelToggle
    case wheelShowRunningDotsToggle
    case wheelCenterCancelHint
    case wheelCenterRunningBadge
    case wheelCenterHiddenBadge
    case wheelKeyboardLegend
    case wheelEmptyRunningApps
    case wheelStatusInstalledMissing

    // Genel Ayarlar & Gelişmiş App Wheel Tercihleri
    case generalHideMenuBarIconDesc
    case generalMenuBarHiddenHint
    case generalShowPreferencesOnLaunch
    case generalShowPreferencesOnLaunchDesc
    case wheelHideOtherAppsGlobal
    case wheelHideOtherAppsGlobalDesc
    case wheelDoublePressToggle
    case wheelDoublePressDesc
    case wheelResetTriggerButton
    case wheelSizeTiny
    case wheelSizeSmall
    case wheelSizeMedium
    case wheelSizeLarge
    case wheelSizeXLarge
    case wheelDisplayModeLabel
    case wheelAddNewItemButton
    case wheelShowAppNamesToggle
    case wheelOtherPreferencesTitle
    case wheelShowWithAnimationToggle
    case wheelAnimateSelectionToggle
    case wheelKeepVisibleAfterSwitchToggle
    case wheelAllowKeyboardSelectionToggle
    case wheelAllowKeyboardSelectionDesc
    case wheelEnableHapticToggle
    case wheelSelectionToleranceToggle
    case wheelSelectionDistanceLabel
    case wheelExcludeFromRunningOption
    case wheelImportPaletteTooltip
    case wheelExportPaletteTooltip
    case wheelResetAllButton
    case wheelResetAllConfirmTitle
    case wheelHapticIntensityLabel
    case wheelHapticLight
    case wheelHapticMedium
    case wheelHapticStrong
    case wheelHapticTestButton
    case wheelMiddleClickToggle
    case wheelMiddleClickDesc
    case wheelAnimationSpeedLabel
    case wheelAnimSpeedFast
    case wheelAnimSpeedMedium
    case wheelAnimSpeedSlow
    case generalMenuBarIconLabel
    case generalMenuBarIconShow
    case generalMenuBarIconHide

    // Canlı Günlük & Hata Mesajları (8 Dil)
    case monitorSourceMouse
    case monitorSourceTrackpad
    case monitorDetailSmoothed
    case monitorDetailTransformed
    case monitorDetailPassedThrough
    case monitorDetailNoMatchingRule
    case monitorDetailExcludedOrPaused
    case errorConfigNotRegularFile
    case errorConfigFileTooLarge
    case errorPaletteTooLarge
    case errorPaletteInvalidFormat
    case errorPaletteNoValidItems

    // Güncelleme Kontrolü (GitHub Releases)
    case updateSectionTitle
    case updateCheckButton
    case updateChecking
    case updateCheckOnLaunchToggle
    case updateCheckOnLaunchDesc
    case updateAvailableTitle
    case updateButtonUpdate
    case updateButtonLater
    case updateUpToDateTitle
    case updateUpToDateMessage
    case updateErrorTitle
    case updateErrorNetwork

    // Hover-to-Focus (Auto-Raise) & Dinamik App Wheel Halkaları (Pano & İndirilenler)
    case tabHoverToFocus
    case hoverFocusHeaderTitle
    case hoverFocusHeaderSubtitle
    case hoverFocusEnableToggle
    case hoverFocusModeSectionTitle
    case hoverFocusModeOnScroll
    case hoverFocusModeOnScrollDesc
    case hoverFocusModeOnHover
    case hoverFocusModeOnHoverDesc
    case hoverFocusDelayLabel
    case hoverFocusRaiseWindowToggle
    case hoverFocusRaiseWindowDesc
    case hoverFocusSafetySectionTitle
    case hoverFocusSafetyNote
    case hoverFocusExcludedEmpty
    case exceptionsMiniAutoFocus
    case exceptionsDisableAutoFocusToggle

    case wheelSourceClipboard
    case wheelSourceDownloads
    case wheelDynamicSectionTitle
    case wheelClipboardRingToggle
    case wheelClipboardRingDesc
    case wheelClipboardAutoPasteToggle
    case wheelClipboardClearButton
    case wheelClipboardClearedNotice
    case wheelEmptyClipboard
    case wheelDownloadsRingToggle
    case wheelDownloadsRingDesc
    case wheelDownloadsPermissionDenied
    case wheelEmptyDownloads
    case wheelDownloadsDragHint
    case wheelClipboardCenterBadge
    case wheelClipboardCopyOnlyBadge

    case hudWheelModeChanged
    case hudClipboardPasted
    case hudClipboardCopied
    case monitorKindAutoRaise
    case monitorDetailAutoRaiseTriggered

    // Otomatik Fare Donanımı & Tuş Sayısı Algılama
    case mouseMapNoExternalMouse
    case editorDetectedButtonsSection
    case editorOtherButtonsSection
}

/// 8 dilli (TR / EN / ES / zh-Hans / DE / FR / IT / RU) tip-güvenli yerelleştirme motoru.
public enum L10n {
    public static func text(_ key: L10nKey, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish:
            return turkishText(key)
        case .english:
            return englishText(key)
        case .spanish:
            return spanishText(key)
        case .simplifiedChinese:
            return simplifiedChineseText(key)
        case .german:
            return germanText(key)
        case .french:
            return frenchText(key)
        case .italian:
            return italianText(key)
        case .russian:
            return russianText(key)
        }
    }

    public static func extraMouseButton(_ number: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "Ekstra Tuş #\(number)"
        case .english: return "Extra Button #\(number)"
        case .spanish: return "Botón extra #\(number)"
        case .simplifiedChinese: return "扩展按键 #\(number)"
        case .german: return "Zusatztaste #\(number)"
        case .french: return "Bouton supplémentaire #\(number)"
        case .italian: return "Pulsante extra #\(number)"
        case .russian: return "Доп. кнопка #\(number)"
        }
    }

    public static func activeShortcutsStatus(_ count: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "Aktif (\(count) kısayol)"
        case .english: return "Active (\(count) shortcuts)"
        case .spanish: return "Activo (\(count) atajos)"
        case .simplifiedChinese: return "已启用（\(count) 个快捷键）"
        case .german: return "Aktiv (\(count) Kurzbefehle)"
        case .french: return "Actif (\(count) raccourcis)"
        case .italian: return "Attivo (\(count) scorciatoie)"
        case .russian: return "Активно (\(count) сочетаний)"
        }
    }

    public static func appsCount(_ count: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "\(count) uygulama"
        case .english: return count == 1 ? "1 app" : "\(count) apps"
        case .spanish: return count == 1 ? "1 app" : "\(count) apps"
        case .simplifiedChinese: return "\(count) 个应用"
        case .german: return count == 1 ? "1 App" : "\(count) Apps"
        case .french: return count == 1 ? "1 app" : "\(count) apps"
        case .italian: return count == 1 ? "1 app" : "\(count) app"
        case .russian: return "\(count) прил."
        }
    }

    public static func recordsCount(_ count: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "\(count) kayıt"
        case .english: return count == 1 ? "1 event" : "\(count) events"
        case .spanish: return count == 1 ? "1 evento" : "\(count) eventos"
        case .simplifiedChinese: return "\(count) 条记录"
        case .german: return count == 1 ? "1 Ereignis" : "\(count) Ereignisse"
        case .french: return count == 1 ? "1 événement" : "\(count) événements"
        case .italian: return count == 1 ? "1 evento" : "\(count) eventi"
        case .russian: return "\(count) событий"
        }
    }

    public static func mediaKeyCaptured(_ actionTitle: String, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "Medya/ses tuşu algılandı ve seçildi: \(actionTitle)"
        case .english: return "Media/volume key detected and selected: \(actionTitle)"
        case .spanish: return "Tecla multimedia/volumen detectada y seleccionada: \(actionTitle)"
        case .simplifiedChinese: return "已识别并选择媒体/音量键：\(actionTitle)"
        case .german: return "Medien-/Lautstärketaste erkannt und ausgewählt: \(actionTitle)"
        case .french: return "Touche multimédia/volume détectée et sélectionnée : \(actionTitle)"
        case .italian: return "Tasto media/volume rilevato e selezionato: \(actionTitle)"
        case .russian: return "Клавиша мультимедиа/громкости обнаружена и выбрана: \(actionTitle)"
        }
    }

    public static func presetApplied(_ presetTitle: String, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "\"\(presetTitle)\" şablonu uygulandı."
        case .english: return "Applied \"\(presetTitle)\" preset."
        case .spanish: return "Se aplicó la plantilla \"\(presetTitle)\"."
        case .simplifiedChinese: return "已应用「\(presetTitle)」预设方案。"
        case .german: return "Vorlage „\(presetTitle)“ angewendet."
        case .french: return "Modèle « \(presetTitle) » appliqué."
        case .italian: return "Preset \"\(presetTitle)\" applicato."
        case .russian: return "Применён пресет «\(presetTitle)»."
        }
    }

    public static func presetConfirmMessage(presetTitle: String, existingCount: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish:
            return "Mevcut \(existingCount) kısayolunuz silinecek ve yerine \"\(presetTitle)\" şablonu eklenecektir. Devam etmek istiyor musunuz?"
        case .english:
            return "Your \(existingCount) existing shortcuts will be cleared and replaced with the \"\(presetTitle)\" preset. Do you want to continue?"
        case .spanish:
            return "Se eliminarán tus \(existingCount) atajos actuales y se reemplazarán por la plantilla \"\(presetTitle)\". ¿Deseas continuar?"
        case .simplifiedChinese:
            return "您现有的 \(existingCount) 个快捷键将被清除，并替换为「\(presetTitle)」预设方案。是否继续？"
        case .german:
            return "Deine \(existingCount) vorhandenen Kurzbefehle werden gelöscht und durch die Vorlage „\(presetTitle)“ ersetzt. Möchtest du fortfahren?"
        case .french:
            return "Vos \(existingCount) raccourcis actuels seront effacés et remplacés par le modèle « \(presetTitle) ». Voulez-vous continuer ?"
        case .italian:
            return "Le tue \(existingCount) scorciatoie esistenti verranno eliminate e sostituite con il preset \"\(presetTitle)\". Vuoi continuare?"
        case .russian:
            return "Ваши существующие сочетания (\(existingCount)) будут удалены и заменены на пресет «\(presetTitle)». Продолжить?"
        }
    }

    public static func exceptionAdded(_ appName: String, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "\(appName) istisna listesine eklendi."
        case .english: return "Added \(appName) to exceptions."
        case .spanish: return "\(appName) añadido a excepciones."
        case .simplifiedChinese: return "已将 \(appName) 添加到例外列表。"
        case .german: return "\(appName) zu Ausnahmen hinzugefügt."
        case .french: return "\(appName) ajouté aux exceptions."
        case .italian: return "\(appName) aggiunto alle eccezioni."
        case .russian: return "\(appName) добавлено в исключения."
        }
    }

    public static func exportedFile(_ fileName: String, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "Ayarlar dışa aktarıldı: \(fileName)"
        case .english: return "Exported settings to \(fileName)"
        case .spanish: return "Ajustes exportados a \(fileName)"
        case .simplifiedChinese: return "设置已导出至 \(fileName)"
        case .german: return "Einstellungen exportiert nach \(fileName)"
        case .french: return "Réglages exportés vers \(fileName)"
        case .italian: return "Impostazioni esportate in \(fileName)"
        case .russian: return "Настройки экспортированы в \(fileName)"
        }
    }

    public static func importedSummary(mappings: Int, exceptions: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "\(mappings) kısayol ve \(exceptions) istisna içe aktarıldı."
        case .english: return "Imported \(mappings) shortcuts and \(exceptions) exceptions."
        case .spanish: return "Se importaron \(mappings) atajos y \(exceptions) excepciones."
        case .simplifiedChinese: return "已导入 \(mappings) 个快捷键和 \(exceptions) 条应用例外。"
        case .german: return "\(mappings) Kurzbefehle und \(exceptions) Ausnahmen importiert."
        case .french: return "\(mappings) raccourcis et \(exceptions) exceptions importés."
        case .italian: return "Importate \(mappings) scorciatoie e \(exceptions) eccezioni."
        case .russian: return "Импортировано сочетаний: \(mappings), исключений: \(exceptions)."
        }
    }

    public static func wheelItemKind(_ kind: RadialWheelItemKind, language: AppLanguage = AppLanguage.current) -> String {
        switch (kind, language) {
        case (.application, .turkish): return "Uygulama"
        case (.application, .english): return "App"
        case (.application, .spanish): return "App"
        case (.application, .simplifiedChinese): return "应用"
        case (.application, .german): return "App"
        case (.application, .french): return "App"
        case (.application, .italian): return "App"
        case (.application, .russian): return "Приложение"

        case (.folder, .turkish): return "Klasör"
        case (.folder, .english): return "Folder"
        case (.folder, .spanish): return "Carpeta"
        case (.folder, .simplifiedChinese): return "文件夹"
        case (.folder, .german): return "Ordner"
        case (.folder, .french): return "Dossier"
        case (.folder, .italian): return "Cartella"
        case (.folder, .russian): return "Папка"

        case (.file, .turkish): return "Dosya"
        case (.file, .english): return "File"
        case (.file, .spanish): return "Archivo"
        case (.file, .simplifiedChinese): return "文件"
        case (.file, .german): return "Datei"
        case (.file, .french): return "Fichier"
        case (.file, .italian): return "File"
        case (.file, .russian): return "Файл"
        }
    }

    public static func importedPaletteSummary(count: Int, fileName: String, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "\(count) öğe içe aktarıldı: \(fileName)"
        case .english: return "Imported \(count) wheel items from \(fileName)"
        case .spanish: return "Se importaron \(count) elementos desde \(fileName)"
        case .simplifiedChinese: return "已从 \(fileName) 导入 \(count) 个圆盘项目"
        case .german: return "\(count) Rad-Einträge importiert aus \(fileName)"
        case .french: return "\(count) éléments importés depuis \(fileName)"
        case .italian: return "Importati \(count) elementi da \(fileName)"
        case .russian: return "Импортировано элементов колеса (\(count)) из \(fileName)"
        }
    }

    public static func updateAvailableMessage(latestVersion: String, currentVersion: String, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish:
            return "SideClick'in yeni sürümü (v\(latestVersion)) yayınlandı. Şu an v\(currentVersion) kullanıyorsunuz. Şimdi güncellemek ister misiniz?"
        case .english:
            return "A new version of SideClick (v\(latestVersion)) is available. You are currently using v\(currentVersion). Would you like to update now?"
        case .spanish:
            return "Hay una nueva versión de SideClick (v\(latestVersion)) disponible. Actualmente usas v\(currentVersion). ¿Deseas actualizar ahora?"
        case .simplifiedChinese:
            return "SideClick 有新版本 (v\(latestVersion)) 可用。您当前使用的是 v\(currentVersion)。是否立即更新？"
        case .german:
            return "Eine neue Version von SideClick (v\(latestVersion)) ist verfügbar. Du verwendest derzeit v\(currentVersion). Möchtest du jetzt aktualisieren?"
        case .french:
            return "Une nouvelle version de SideClick (v\(latestVersion)) est disponible. Vous utilisez actuellement v\(currentVersion). Voulez-vous mettre à jour maintenant ?"
        case .italian:
            return "È disponibile una nuova versione di SideClick (v\(latestVersion)). Stai usando v\(currentVersion). Vuoi aggiornare ora?"
        case .russian:
            return "Доступна новая версия SideClick (v\(latestVersion)). Сейчас у вас установлена v\(currentVersion). Хотите обновить сейчас?"
        }
    }

    public static func detectedMouseHardwareBadge(name: String, buttonCount: Int, language: AppLanguage = AppLanguage.current) -> String {
        switch language {
        case .turkish: return "\(name) • \(buttonCount) tuş algılandı"
        case .english: return "\(name) • \(buttonCount) buttons detected"
        case .spanish: return "\(name) • \(buttonCount) botones detectados"
        case .simplifiedChinese: return "\(name) • 已识别 \(buttonCount) 个按键"
        case .german: return "\(name) • \(buttonCount) Tasten erkannt"
        case .french: return "\(name) • \(buttonCount) boutons détectés"
        case .italian: return "\(name) • \(buttonCount) pulsanti rilevati"
        case .russian: return "\(name) • обнаружено кнопок: \(buttonCount)"
        }
    }
}

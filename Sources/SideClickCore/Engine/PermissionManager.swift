import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import SystemSettingsKit

/// Erişilebilirlik, Post-Event, Giriş İzleme ve canlı CGEventTap oluşturabilme durumlarını tutar.
public struct PermissionStatus: Equatable, Sendable {
    public let accessibilityGranted: Bool
    public let postEventGranted: Bool
    public let inputMonitoringGranted: Bool
    public let canCreateEventTap: Bool

    /// Minimum çalışma koşulu: macOS 27'de 'Uygulama Seç' ile sınırlı izin verilmiş olsa dahi
    /// event tap başarıyla kurulabiliyorsa veya PostEvent/Accessibility açıksa SideClick çalışabilir.
    public var minimumGranted: Bool {
        accessibilityGranted || postEventGranted || canCreateEventTap
    }

    /// Hem minimum denetim izni hem de giriş izleme (veya canlı tap) etkinse tam hazır.
    public var allGranted: Bool {
        minimumGranted && (inputMonitoringGranted || canCreateEventTap)
    }

    /// Erişilebilirlik/PostEvent zaten çalışıyorsa Giriş İzleme isteğe bağlı doğrulama adımıdır.
    public var needsInputMonitoring: Bool {
        !inputMonitoringGranted && !canCreateEventTap
    }

    /// Açılışta onboarding sihirbazının gösterilip gösterilmeyeceğine karar verir:
    /// İzinler zaten verilmişse veya kullanıcı kurulumu daha önce tamamladıysa onboarding tekrar açılmaz.
    public func shouldPresentOnboarding(hasCompletedOnboarding: Bool) -> Bool {
        if minimumGranted {
            return false
        }
        return !hasCompletedOnboarding
    }

    public init(
        accessibilityGranted: Bool,
        postEventGranted: Bool = false,
        inputMonitoringGranted: Bool,
        canCreateEventTap: Bool = false
    ) {
        self.accessibilityGranted = accessibilityGranted
        self.postEventGranted = postEventGranted
        self.inputMonitoringGranted = inputMonitoringGranted
        self.canCreateEventTap = canCreateEventTap
    }
}

/// macOS güvenlik izinlerini minimum izin ilkesiyle kontrol eder ve kullanıcıyı ilgili Sistem Ayarları ekranına yönlendirir.
public enum PermissionManager {
    /// Gerçek zamanlı izin kontrolü: TCC bayrakları + canlı CGEventTap oluşturma testi.
    public static func currentStatus() -> PermissionStatus {
        let accessibility = AXIsProcessTrusted()
        let postEvent = CGPreflightPostEventAccess()
        let inputMonitoring = CGPreflightListenEventAccess()
        let tapWorks = probeEventTapCreation()

        return PermissionStatus(
            accessibilityGranted: accessibility || postEvent || tapWorks,
            postEventGranted: postEvent,
            inputMonitoringGranted: inputMonitoring,
            canCreateEventTap: tapWorks
        )
    }

    /// Minimum çalışma için gerekli olan Post-Event / Erişilebilirlik iznini ister.
    @discardableResult
    public static func promptForMinimumAccessibility() -> Bool {
        let postRequested = CGRequestPostEventAccess()
        if postRequested {
            return true
        }
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// macOS'un Giriş İzleme izin istemini tetikler ve uygulamayı TCC listesine kaydeder.
    @discardableResult
    public static func promptForInputMonitoring() -> Bool {
        CGRequestListenEventAccess()
    }

    /// Typed `SystemSettingsKit` destinations for SideClick's required and Just-in-Time privacy panes.
    public static let accessibilityDestination = SystemSettingsDestination.privacy(anchor: .privacyAccessibility)
    public static let inputMonitoringDestination = SystemSettingsDestination.privacy(anchor: .privacyListenEvent)
    public static let filesAndFoldersDestination = SystemSettingsDestination.privacy(anchor: .privacyFilesAndFolders)
    public static let automationDestination = SystemSettingsDestination.privacy(anchor: .privacyAutomation)

    public static func openAccessibilitySettings() {
        openDestination(accessibilityDestination)
    }

    public static func openInputMonitoringSettings() {
        openDestination(inputMonitoringDestination)
    }

    public static func openFilesAndFoldersSettings() {
        openDestination(filesAndFoldersDestination)
    }

    public static func openAutomationSettings() {
        openDestination(automationDestination)
    }

    /// Kullanıcı Giriş İzleme listesinde SideClick'i göremezse .app paketini Finder'da vurgular.
    public static func revealAppInFinder() {
        let appURL = Bundle.main.bundleURL
        NSWorkspace.shared.activateFileViewerSelecting([appURL])
    }

    /// Uygulamanın /Applications klasöründen çalışıp çalışmadığını bildirir.
    public static var isRunningFromApplications: Bool {
        Bundle.main.bundleURL.path.hasPrefix("/Applications/")
    }

    /// Gerçekten CGEventTap açılabiliyor mu diye anlık hafif bir yoklama yapar ve hemen kapatır.
    private static func probeEventTapCreation() -> Bool {
        let mask: CGEventMask = (1 << CGEventType.otherMouseDown.rawValue)
        let callback: CGEventTapCallBack = { _, _, event, _ in
            Unmanaged.passUnretained(event)
        }
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: nil
        ) else {
            return false
        }
        CFMachPortInvalidate(tap)
        return true
    }

    private static func openDestination(_ destination: SystemSettingsDestination) {
        NSWorkspace.shared.open(destination.url)
    }
}

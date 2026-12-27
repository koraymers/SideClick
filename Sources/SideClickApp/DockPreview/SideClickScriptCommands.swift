import AppKit
import Foundation
import SideClickCore

/// Central main-actor bridge invoked by AppleScript (`Resources/SideClick.sdef`) commands.
/// Strictly gated on `dockPreview.automationEnabled == true`.
@MainActor
public final class SideClickScriptBridge {
    public static let shared = SideClickScriptBridge()

    private var isAutomationAllowed: () -> Bool = { false }
    private var showPreviewsHandler: ((String?) -> Void)?
    private var hidePreviewsHandler: (() -> Void)?
    private var openSwitcherHandler: (() -> Void)?
    private var focusWindowHandler: ((String) -> Bool)?
    private var minimizeWindowHandler: ((String) -> Bool)?
    private var closeWindowHandler: ((String) -> Bool)?

    private init() {}

    public func configure(
        isAutomationAllowed: @escaping () -> Bool,
        showPreviews: @escaping (String?) -> Void,
        hidePreviews: @escaping () -> Void,
        openSwitcher: @escaping () -> Void,
        focusWindow: @escaping (String) -> Bool,
        minimizeWindow: @escaping (String) -> Bool,
        closeWindow: @escaping (String) -> Bool
    ) {
        self.isAutomationAllowed = isAutomationAllowed
        self.showPreviewsHandler = showPreviews
        self.hidePreviewsHandler = hidePreviews
        self.openSwitcherHandler = openSwitcher
        self.focusWindowHandler = focusWindow
        self.minimizeWindowHandler = minimizeWindow
        self.closeWindowHandler = closeWindow
    }

    func executeShowPreviews(appName: String?) -> Bool {
        guard isAutomationAllowed() else { return false }
        showPreviewsHandler?(appName)
        return true
    }

    func executeHidePreviews() -> Bool {
        guard isAutomationAllowed() else { return false }
        hidePreviewsHandler?()
        return true
    }

    func executeOpenSwitcher() -> Bool {
        guard isAutomationAllowed() else { return false }
        openSwitcherHandler?()
        return true
    }

    func executeFocusWindow(query: String) -> Bool {
        guard isAutomationAllowed() else { return false }
        return focusWindowHandler?(query) ?? false
    }

    func executeMinimizeWindow(query: String) -> Bool {
        guard isAutomationAllowed() else { return false }
        return minimizeWindowHandler?(query) ?? false
    }

    func executeCloseWindow(query: String) -> Bool {
        guard isAutomationAllowed() else { return false }
        return closeWindowHandler?(query) ?? false
    }
}

// MARK: - Unmangled Objective-C NSScriptCommand Subclasses (match Resources/SideClick.sdef)

@objc(SideClickShowPreviewsCommand)
final class SideClickShowPreviewsCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        let appName = directParameter as? String
        return MainActor.assumeIsolated {
            SideClickScriptBridge.shared.executeShowPreviews(appName: appName)
        }
    }
}

@objc(SideClickHidePreviewsCommand)
final class SideClickHidePreviewsCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        MainActor.assumeIsolated {
            SideClickScriptBridge.shared.executeHidePreviews()
        }
    }
}

@objc(SideClickOpenSwitcherCommand)
final class SideClickOpenSwitcherCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        MainActor.assumeIsolated {
            SideClickScriptBridge.shared.executeOpenSwitcher()
        }
    }
}

@objc(SideClickFocusWindowCommand)
final class SideClickFocusWindowCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        let query = (directParameter as? String) ?? ""
        return MainActor.assumeIsolated {
            SideClickScriptBridge.shared.executeFocusWindow(query: query)
        }
    }
}

@objc(SideClickMinimizeWindowCommand)
final class SideClickMinimizeWindowCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        let query = (directParameter as? String) ?? ""
        return MainActor.assumeIsolated {
            SideClickScriptBridge.shared.executeMinimizeWindow(query: query)
        }
    }
}

@objc(SideClickCloseWindowCommand)
final class SideClickCloseWindowCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        let query = (directParameter as? String) ?? ""
        return MainActor.assumeIsolated {
            SideClickScriptBridge.shared.executeCloseWindow(query: query)
        }
    }
}

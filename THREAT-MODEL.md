# Threat model: SideClick
<!-- threat-model-format: 1 -->

## System
SideClick is a local-only, native macOS 13+ (Apple Silicon `arm64`) desktop utility written in Swift 6 and SwiftUI. It intercepts external mouse buttons and scroll-wheel events via macOS `CGEventTap` (Accessibility / Post-Event / Input Monitoring permissions) to remap mouse buttons to keyboard shortcuts or predefined macOS actions and apply smooth scrolling. It runs with the logged-in user's macOS session privileges, makes only the network requests listed in G1, and is distributed as a DMG installer via GitHub Releases and a Homebrew Cask (`koraymers/homebrew-tap`). `Tests/**` does not ship in the `.app` bundle.

## Principals
- P1 Untrusted external contributor / PR author: can open pull requests, issues, or supply PR branch/commit metadata to GitHub Actions CI. Controls: PR source diff, branch names, commit messages. Trusted for: nothing.
- P2 Untrusted configuration file author: a third party who shares a `config.json` file that the user imports via SideClick's Import Settings flow. Controls: arbitrary JSON payload passed to `ConfigStore.importConfig(from:)`. Trusted for: nothing.
- P3 Local lower-trust app or sandboxed process on the same macOS host: another local application or webpage open in a browser while SideClick runs with Accessibility/Input Monitoring TCC grants. Controls: frontmost application bundle identifier/window focus, synthetic/user input timing, local clipboard/mailto handling. Trusted for: nothing beyond its own macOS sandbox/process boundary.
- P4 Repository maintainer / release operator: triggers `workflow_dispatch` release builds, signs/packages `.app`/`.dmg`, updates Homebrew Cask SHA-256. Controls: `inputs.version` in release workflow, build scripts, signing identity. Trusted for: repository writes and release publication (assumed).
- P5 Local macOS user: operates SideClick UI, grants macOS TCC permissions, configures mappings and exceptions. Controls: UI interactions, config files in `~/Library/Application Support/SideClick/config.json`. Trusted for: own desktop session actions.

## Assets
- A1 User keystrokes and desktop session confidentiality: SideClick holds Accessibility / Input Monitoring (`CGEventTap`) grants; unintended keystroke interception (especially during Secure Event Input / password entry) or unintended event logging exposes sensitive user input.
- A2 Desktop input integrity and lock-out resistance: SideClick can swallow mouse/keyboard events and inject synthetic HID events (`CGEvent.post`); an attacker-controlled config or infinite event loop can hijack clicks/keys or lock out primary mouse buttons (`0`/`1`).
- A3 Local user privacy (local-only guarantee): SideClick promises zero telemetry, zero cloud sync, and strictly local operation; unexpected network egress or data exfiltration breaks user trust.
- A4 Release artifact & Homebrew Cask integrity: Users install `SideClick-<version>.dmg` with ad-hoc signing (`--no-quarantine` caveat); compromised CI workflows, floating third-party actions, or unvalidated build/release inputs would ship tampered binaries with Accessibility permissions.

## Wanted
- W1 Unintended interception or leakage of user keystrokes (including during macOS Secure Event Input / password fields) or lingering keyboard event taps after shortcut capture ends. Where: S1. Why: SideClick holds global input tap privileges (assumed).
- W2 Injection, command/script execution, or supply-chain tampering in CI workflows, DMG/app packaging scripts, or Homebrew Cask generation. Where: S4. Why: Users grant Accessibility permissions to the distributed DMG (assumed).
- W3 Unsafe deserialization, missing validation, denial-of-service, or protection bypass when importing an untrusted `config.json` or persisting configuration files. Where: S2. Why: Users may import shared configuration files from third parties (assumed).
- W4 Synthetic event infinite loops, unintended button lock-out, or confused-deputy execution via `NSWorkspace.open` / `mailto:` / system utility launch paths. Where: S1, S3. Why: SideClick injects HID events and opens system URLs/apps (assumed).

## Not wanted
- N1 Self-impact by P5 manually editing their own `~/Library/Application Support/SideClick/config.json` to bind a disruptive shortcut that only affects their own unlocked macOS session, unless it bypasses protected primary-click (`0`/`1`) safeguards or causes code execution.
  Reason: trusted principal within own OS session (assumed). Source: SideClick local-utility design.
- N2 Defects confined solely to test targets (`Tests/**`) that are not compiled into the shipped `SideClick.app` binary.
  Reason: does not ship. Source: `Package.swift` and `Scripts/build_app.sh`.

## Validation
- V1 Every finding must name the attacker principal (P1–P4), controllable input or entry channel, violated invariant or missing control with file path and line numbers, and concrete security outcome against A1–A4.
- V2 Local verification of core logic and regressions uses `swift run --disable-sandbox --package-path /Users/koray/.gemini/antigravity/scratch/SideClick SideClickVerify` (CommandLineTools compatible) and `swift test` in CI (`macos-15`).

## Surfaces

### S1 Global Event Tap, Shortcut Capture & Action Dispatch
- paths: `Sources/SideClickCore/Engine/**`, `Sources/SideClickCore/Models/**`
- reached by: P3, P5
- input: macOS HID mouse button/scroll events, `NX_SYSDEFINED` hardware media events, keyboard events during shortcut capture, frontmost app `bundleIdentifier` from `NSWorkspace`.
- invariants:
  - I1 Synthetic events emitted by SideClick are tagged with `SideClickConstants.syntheticEventTag` and ignored on re-entry to prevent infinite loops. Enforced: `Sources/SideClickCore/Engine/ActionDispatcher.swift` `SideClickConstants.syntheticEventTag`, `Sources/SideClickCore/Engine/EventTapManager.swift` `handleEvent(type:event:)`, `Sources/SideClickCore/Engine/ShortcutCaptureSession.swift` `handleEvent(type:event:)`.
  - I2 Primary left (`0`) and right (`1`) mouse buttons are never intercepted or remapped. Enforced: `Sources/SideClickCore/Engine/EventTapManager.swift` `handleEvent(type:event:)` via `MouseButtonLabel.isRemappable(_:)`.
  - I3 Permanent `EventTapManager` subscribes only to `otherMouseDown`, `otherMouseUp`, `scrollWheel`, and `flagsChanged` (modifier flags only for the Fn App Wheel trigger — never `keyDown`). Enforced: `Sources/SideClickCore/Engine/EventTapManager.swift` `start()`.
  - I4 Temporary keyboard capture (`ShortcutCaptureSession`) tears down its `CGEventTap` on capture, Escape cancel, app/window focus loss, capture timeout, Secure Event Input, or `deinit`, and refuses to capture while SideClick is inactive or `IsSecureEventInputEnabled()` is true. Enforced: `Sources/SideClickCore/Engine/ShortcutCaptureSession.swift` `start()`, `stop()`, `handleEvent(type:event:)`, `shouldAcceptCapture(isAppActive:isSecureInputEnabled:)`, `Sources/SideClickApp/Views/ShortcutRecorderView.swift` `installFocusObservers()`.
  - I11 Scroll physics and direct-line delta conversions clamp finite inputs and bound emitted `Int32` values so crafted configs cannot trap or trigger runaway scroll storms. Enforced: `Sources/SideClickCore/Engine/ScrollEngine.swift` `clampFinite(_:to:default:)`, `safeInt32(_:limit:)`, `transformTick(_:scrollConfig:policy:)`, `handleScrollEvent(_:modifiers:scrollConfig:policy:)`.
- sinks: `CGEvent.tapCreate`, `CGEvent.post(tap: .cghidEventTap)`, `NSWorkspace.shared.openApplication`, `NSWorkspace.shared.open`.

### S2 Configuration Persistence & Untrusted Import/Export
- paths: `Sources/SideClickCore/Storage/**`, `Sources/SideClickApp/AppState.swift`
- reached by: P2, P5
- input: JSON bytes loaded from `~/Library/Application Support/SideClick/config.json` or imported from a user-selected file via `NSOpenPanel`.
- invariants:
  - I5 Imported and loaded configurations strip any mapping targeting protected primary mouse buttons (`0`/`1`), clamp all numeric fields (`glassIntensity`, `step`, `speed`, `duration`, `dashMultiplier`, custom exception physics, and `radialLauncher` geometry/tolerance) to safe finite ranges, validate global hotkey combos, deduplicate/cap collections (`256` entries; `16` radial wheel items), and truncate strings (`512` chars). Enforced: `Sources/SideClickCore/Storage/ConfigStore.swift` `sanitize(_:)`, `importConfig(from:)`, `load()`.
  - I6 Configuration writes use atomic file replacement and reads require regular files within a 1 MiB byte limit. Enforced: `Sources/SideClickCore/Storage/ConfigStore.swift` `readBoundedData(from:)`, `save(_:)`, `Sources/SideClickApp/AppState.swift` `importConfigWithPanel()`.
- sinks: `JSONDecoder.decode`, `Data.write(to:options:)`, `FileManager.createDirectory`, `AppConfig` runtime state consumed by `EventTapManager` and `ScrollEngine`.

### S3 SwiftUI App UI, External URLs & Login Item Integration
- paths: `Sources/SideClickApp/**`, `Sources/SideClickCore/Localization/**`, `Resources/Info.plist`
- reached by: P3, P5
- input: User UI actions, feedback form fields (`subject`, `message`), macOS locale preferences, `SMAppService` status.
- invariants:
  - I7 Developer contact emails are constructed via `URLComponents` with fixed `mailto` scheme and hardcoded recipient (`koray.mers@outlook.com`). Enforced: `Sources/SideClickCore/Models/DeveloperContact.swift` `directEmailURL(subject:)` and `feedbackEmailURL(...)`.
  - I8 System Settings deep-links use hardcoded `x-apple.systempreferences:` anchors. Enforced: `Sources/SideClickCore/Engine/PermissionManager.swift` `openSystemSettings(anchor:)`.
- sinks: `NSWorkspace.shared.open(_:)`, `SMAppService.mainApp.register()`, `NSApplication.terminate(_:)`.

### S4 Build, Packaging, DMG Installer, Homebrew Cask & GitHub Actions CI/CD
- paths: `.github/workflows/**`, `Scripts/**`, `Casks/**`, `Resources/generate_*.swift`, `Package.swift`
- reached by: P1, P4
- input: PR code and git refs in `ci.yml`; `workflow_dispatch` `inputs.version` and `inputs.publish`, `Resources/BUILD_NUMBER`, the `SPARKLE_PUBLIC_ED_KEY` variable and the `SPARKLE_ED25519_PRIVATE_KEY` environment secret in `release.yml`; Sparkle source fetched from GitHub; CLI arguments (`VERSION`, `SHA256`, `GITHUB_OWNER`, `GITHUB_REPO`, `SIGN_IDENTITY`) in packaging scripts.
- invariants:
  - I9 Release workflow is triggered only manually via `workflow_dispatch`, isolates read-only build from `contents: write` release publishing, pins all GitHub Actions to 40-char commit SHAs with `persist-credentials: false`, and validates `inputs.version` and the DMG and zip SHA-256 before publishing, refuses a version whose tag already exists, refuses a build number that is not higher than the latest published one, and creates the release as a draft; CI workflow explicitly sets `permissions: contents: read`. Enforced: `.github/workflows/release.yml`, `.github/workflows/ci.yml`.
  - I10 Built `.app` bundles are signed with Hardened Runtime (`--options runtime`, including ad-hoc builds to strip `DYLD_INSERT_LIBRARIES`) and verified with `codesign --verify --deep --strict` before packaging. This covers every executable in the bundle, and none carries entitlements. Enforced: `Scripts/sign_app_bundle.sh`, `Scripts/build_app.sh`, `Scripts/verify_sparkle_bundle.sh`.
  - I43 **Pinned, statically linked updater:** Sparkle is built from a fixed commit whose source hash is checked before and after the build. It is linked statically, so library validation stays on. Bundles with dynamic libraries, unexpected executables or wrong signing identifiers are rejected. Enforced: `Scripts/prepare_sparkle.sh`, `Dependencies/Sparkle/sparkle.lock`, `Scripts/verify_sparkle_bundle.sh`.
  - I44 **Production builds fail closed:** a publishing build stops without Sparkle, a valid public key, the approved feed or a stable (not ad-hoc) signing identity. Staging may omit only the public key, and such a build cannot offer in-app updates. Enforced: `Scripts/build_app.sh`, `Scripts/check_update_config.py`.
  - I45 **Released update matches the shipped key:** the zip and the appcast must both verify with the public key embedded in the app inside that zip, and the appcast must describe exactly that app, build, version, size and URL. An appcast that fails is deleted. The private key is available only to the signing job and is never passed as an argument. Enforced: `Scripts/verify_release_update.sh`, `Scripts/verify_update_signatures.swift`, `Scripts/generate_signed_appcast.sh`.
- accepted risks:
  - Whoever holds the private update key and can publish a release can ship code to every opted-in user. Without a Developer ID, Sparkle documents no way to replace a lost key.
  - Ad-hoc signatures identify no publisher and change with each build, so macOS is expected to drop Accessibility and Input Monitoring grants after an update. Publishing therefore requires a stable identity.
  - `create-dmg` is installed by Homebrew without a pinned version.
- sinks: GitHub Actions `run:` shells, `PlistBuddy`, `osascript` (AppleScript), `hdiutil`, `create-dmg`, `codesign`, `cat > Casks/sideclick.rb`, `softprops/action-gh-release`.

## Global invariants
- G1 Minimal, transparent network activity (zero telemetry/payload): `SideClickCore` and `SideClickApp` transmit **no** clipboard data, mouse/keyboard events, or usage telemetry. By default the only update request is `UpdateChecker.checkLatestRelease` (`GET https://api.github.com/repos/koraymers/SideClick/releases/latest` with `User-Agent: SideClick/<version>`), which runs on launch when `checkForUpdatesOnLaunch` is enabled (opt-out in **Settings → Updates**) or on explicit click of **Check for Updates**. Returned release URLs are strictly restricted to `https://github.com/koraymers/SideClick/`. If the user turns on in-app updates, that check is replaced by Sparkle requesting the signed feed `https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml`, and it downloads the update archive after the user accepts; no system profile is sent. Separately opted-in features make only the requests described in I26 (AI providers) and I35 (lyrics). External links open only on explicit user click via `NSWorkspace.shared.open`. Enforced: `Sources/SideClickCore/Services/UpdateChecker.swift`, `Sources/SideClickCore/Services/UpdateCoordinator.swift`, `Sources/SideClickApp/Updates/SparkleUpdateBackend.swift`, `Sources/SideClickApp/AppState.swift`.
- G2 Local-only input & opt-in clipboard/downloads processing: captured mouse/scroll events, monitor buffers, and opt-in clipboard history remain in-memory only and are never written to disk or transmitted externally. Clipboard history, auto-paste, and Recent Downloads default to **off** on fresh install, upgrade, and config import (consent stays local). Clipboard monitoring runs only while opted-in, unpaused, post-onboarding, and App Wheel is enabled; enabling baselines `changeCount` without reading prior clipboard contents, sensitive password-manager types (`TransientType`, `ConcealedType`, `AutoGeneratedType`) are dropped, and auto-paste verifies the destination PID, topmost window ID, and `!IsSecureEventInputEnabled()` before sending `⌘V`. Enforced: `Sources/SideClickCore/Engine/EventTapManager.swift`, `Sources/SideClickCore/Services/ClipboardHistoryManager.swift`, `Sources/SideClickCore/Engine/WindowFocusManager.swift`, `Sources/SideClickCore/Storage/ConfigStore.swift`, `Sources/SideClickApp/AppState.swift`.

### S5 Macros, `.sideclick.json` Backups, Gestures, Pointer & Optional Hardware (`v1.2.0`)
- paths: `Sources/SideClickCore/Macros/**`, `Sources/SideClickCore/Gestures/**`, `Sources/SideClickCore/Pointer/**`, `Sources/SideClickCore/Devices/**`, `Sources/SideClickCore/Storage/SideClickBackupCodec.swift`, `Sources/SideClickCore/Models/AppWheel2Models.swift`
- reached by: P2, P3, P5
- invariants:
  - I12 **Macro Safety:** `MacroExecutionEngine` enforces a hard cap of `50` steps, rejects recursive macro execution, supports `<= 50 ms` abort via temporary `Esc` listener or Global Pause (never adding `keyDown` to the continuous `CGEventTap`), skips `.typeText` and `.sendShortcut` whenever `IsSecureEventInputEnabled()` is active, and runs Apple Shortcuts exclusively via percent-encoded `shortcuts://run-shortcut?name=...` URLs (zero shell / `Process` invocation).
  - I13 **Backup Import Inspection & Privacy:** `SideClickBackupCodec` bounds backup files at `2 MiB`, validates `formatVersion`, performs zero auto-execution on import, strips clipboard and downloads history completely from exports, and detects high-impact actions (*Force Quit*, *Lock Screen*, *Type Text*) requiring explicit user confirmation before applying.
  - I14 **Web URL & Sub-Wheel Validation:** `Wheel2URLValidator` allows strictly `https://` and `http://` URLs with valid hosts (blocking `javascript:`, `file:`, `data:`, `applescript:`), and `Wheel2Slice` strictly caps nested sub-wheels at `2` levels.
  - I15 **Pointer & Optional Hardware Isolation:** `PointerControlManager` targets external mice only and restores macOS baseline pointer settings on quit, Global Pause, or disable. `LogitechOptionalController` defaults OFF and performs zero HID traffic while disabled; all new features across Epics E0–E12 default OFF.
  - I16 **Update Channel & Sleep Hygiene:** `UpdateChecker.evaluateCheckPolicy` makes zero network requests when automatic checks are disabled or when Homebrew Cask management is detected. `ClipboardHistoryManager` clears RAM history on `NSWorkspace.screensDidSleepNotification`, `com.apple.screenIsLocked`, and app quit.
  - I46 **In-App Installation Consent:** in-app updates are off by default, stored only on the device and never imported from a config. Homebrew installs never create an updater. Sparkle starts only in a build whose feed, key and flags pass the strict check, rejects unsigned or altered feeds and archives before extraction, and installs only after the user accepts. Enforced: `Sources/SideClickCore/Services/UpdateCoordinator.swift`, `UpdateChecker.supportsInAppUpdates(info:)`, `Sources/SideClickApp/Updates/SparkleUpdateBackend.swift`, `Resources/Info.plist`.

### S6 Indicator Shield — Disbar Integration (`v1.2.0`, Build 20)
- paths: `Sources/SideClickCore/ProtectionIndicator/**`, `Sources/SideClickApp/Views/FocusAndShieldWorkspaceView.swift`
- reached by: P5 (local macOS user, strictly opt-in)
- invariants:
  - I17 **Zero Side Effects When Disabled:** `ProtectionIndicatorConfig.isEnabled` defaults to `false` on fresh installs and upgrades. While disabled or paused, SideClick spawns zero `/usr/bin/log` or `/usr/bin/defaults` subprocesses, registers zero `notify` listeners, and makes zero writes to `com.apple.universalaccess` or `group.com.apple.controlcenter`.
  - I18 **Scoped Per-File Access & Safe Restore:** `ProtectionFileAccess` uses `NSOpenPanel` with `OnlyTargetPanelDelegate` to restrict selection strictly to the two target preference locations (no Full Disk Access required), stores security-scoped bookmarks under `SideClick.Disbar.bookmark.*`, and backs up original values under `SideClick.Disbar.*` so **Restore macOS Defaults** restores prior system state cleanly.
  - I19 **Hardcoded Subprocess Arguments (No Shell):** `/usr/bin/log stream` and `/usr/bin/defaults` use fixed executable paths and hardcoded/validated argument arrays with zero shell interpolation.

### S7 System Tools / Mac Console Utilities (MIT-derived from VisualSystem/Console)
- paths: `Sources/SideClickCore/MacConsole/**`, `Sources/SideClickApp/MacConsole/**`, `Sources/SideClickApp/Views/MacConsoleWorkspaceView.swift`, `Sources/SideClickApp/Views/MenuBarConsolePopoverView.swift`
- reached by: P5 (local macOS user, strictly opt-in)
- invariants:
  - I20 **Zero Idle Polling & Clean Teardown:** Live CPU/Memory telemetry and storage scans run ONLY while `MacConsoleRuntime.observerCount > 0` (workspace or Menu Bar popover open). `IOPMAssertion`, `AVCaptureSession`, `FlashlightOverlayController` monitors, and timers are torn down cleanly on dismiss and app quit.
  - I21 **Local-Only Opt-In Camera Preview (Mirror):** `NSCameraUsageDescription` is used solely for `MirrorCameraController`, which requests camera access Just-in-Time when the user clicks Mirror, configures video preview only (no audio, no recording, no upload), and stops immediately on close, popover dismissal, or quit.
  - I22 **Symlink-Safe, Home-Confined Cache Cleanup:** `MacConsoleStorageService.clearBucket` re-verifies every path with `isPlainDirectory(_:inside:)` (rejecting paths outside `home` and any symlink along the path), skips files modified within the last 10 minutes, skips running apps/Xcode, removes atomically via `.itemReplacementDirectory`, and never deletes without an explicit user click.
  - I23 **No Shell Execution:** Desktop/widget toggles call `/usr/bin/defaults` and `/usr/bin/killall` directly with fixed executable paths, static argument arrays, bounded output reading, and a 5-second timeout.

### S8 Text Bar (`feat/text-bar` — Local-First + Opt-In BYOK AI)
- paths: `Sources/SideClickCore/Models/Config+TextBar.swift`, `Sources/SideClickCore/Models/TextBarActionModels.swift`, `Sources/SideClickCore/Engine/TextBar*.swift`, `Sources/SideClickCore/Engine/TextSelectionMonitor.swift`, `Sources/SideClickCore/Engine/TextSuggestionEngine.swift`, `Sources/SideClickCore/Services/TextTransformService.swift`, `Sources/SideClickCore/Services/VisionOCRService.swift`, `Sources/SideClickCore/Services/AIProviderService.swift`, `Sources/SideClickApp/TextBar/**`, `Sources/SideClickApp/Views/TextBar*.swift`
- reached by: P2 (imported config/backup), P3 (other local apps), P5 (local macOS user)
- invariants:
  - I24 **Zero Keystroke Monitoring & Opt-In Default:** `TextBarConfig.isEnabled` and `allowOnlineActions` default to `false` on fresh install, upgrade, `ConfigStore.importConfig(from:)`, and `SideClickBackupCodec` full backup import. `TextSelectionMonitor` subscribes exclusively to passive mouse events (never `keyDown`/`keyUp`), honors `IsSecureEventInputEnabled()`, and skips `kAXSecureTextFieldSubrole` elements.
  - I25 **Zero Shell / AppleScript Custom Actions:** Option-1 safe custom actions are restricted strictly to `aiPrompt`, `openURL` (`https://`/`http://` validated), `javaScript` (sandboxed `JavaScriptCore` `JSContext` with zero filesystem, network, or Obj-C bridge), `pressShortcut`, and `appleShortcut` (`shortcuts://`). Zero `/bin/sh` or `/bin/bash` invocations exist anywhere in Text Bar.
  - I26 **Keychain-Only AI Credentials & Zero Silent Cloud Fallback:** Cloud BYOK API keys are stored strictly in macOS Keychain (`TextBarKeychainStore`, `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`), never in `config.json` or `.sideclick.json` exports. Local providers (`ollamaLocal` restricted to `127.0.0.1`/`localhost`, `appleIntelligence`) NEVER silently fall back to cloud endpoints. Cloud providers require `allowOnlineActions == true` and HTTPS endpoints.
  - I27 **Ephemeral Vision OCR Capture:** `VisionOCRService` captures an interactive screen region via `/usr/sbin/screencapture -i -x` into a unique temp file deleted immediately via `defer` after local Vision text recognition (zero Screen Recording plist key, zero disk retention).
  - I28 **Bounded & Deduplicated Sanitization:** `TextBarSanitizer.sanitize(_:)` enforces finite offset clamps (`-200...200`), `widgetLength` (`3...15`), `glassTransparencyLevel` (`0...3`), single-group action ownership, safe URL templates, capped collections, and Carbon hotkey validity.

### S9 Cmd+Tab Window Switcher (`feat/cmd-tab-window-switcher`, `v2.2.0`)
- paths: `Sources/SideClickCore/Models/CmdTabConfig.swift`, `Sources/SideClickCore/Engine/CmdTabEngine.swift`, `Sources/SideClickCore/Services/CmdTabSkyLightBridge.swift`, `Sources/SideClickCore/Services/CmdTabScreenRecordingPermission.swift`, `Sources/SideClickCore/Services/CmdTabWindowCatalogService.swift`, `Sources/SideClickApp/CmdTab/**`, `Sources/SideClickApp/Views/CmdTabWorkspaceView.swift`
- reached by: P2 (imported config/backup), P3 (other local apps), P5 (local macOS user)
- input: Global Carbon hotkey slots (`GlobalHotkeyManager`), opt-in 3-/4-finger trackpad gestures (`CmdTabTrackpadGestureMonitor`), `AXProcessSwitcherList` notifications (`DockAXObserverService`), `CGWindowListCopyWindowInfo` / `AXUIElement` window attributes, `ScreenCaptureKit` / SkyLight thumbnails.
- invariants:
  - I29 **Opt-In Default & Consent Reset:** `CmdTabConfig.isEnabled`, `nativeMode` (`Off` | `Enhance` | `Replace`), and `screenRecordingSkipped` default OFF / `false` on fresh install, upgrade, `ConfigStore.importConfig(from:)`, and `SideClickBackupCodec` full backup import.
  - I30 **Native `⌘Tab` Fail-Safe Restore:** Symbolic hotkey override (`CGSSetSymbolicHotKeyEnabled`) is enabled only when `nativeMode == .replace` and `isEnabled && !isPaused`, rolls back partial failures immediately, and is unconditionally restored on pause, disable, quit, and `applicationWillTerminate`.
  - I31 **Just-in-Time Screen Recording & RAM-Only Cache:** `CmdTabThumbnailCaptureService` captures thumbnails only when live Screen Recording permission is granted, bounds its in-memory LRU cache (`48` entries), and wipes all cached images on `NSWorkspace.screensDidSleepNotification`, `com.apple.screenIsLocked`, and disable.
  - I32 **Own-PID & Exact-Target Window Action Safety:** `CmdTabWindowActionExecutor` guards `ownerPID != ownPID` on all window/app actions (`close`, `toggleMinimize`, `toggleFullscreen`, `toggleHideApp`, `quitApp`, `forceQuitApp`, `cycleWindows`) and refuses arbitrary `windows.first` fallback when a specific `windowID` or `title` is requested.
- sinks: `CGSSetSymbolicHotKeyEnabled`, `AXUIElementPerformAction`, `NSRunningApplication.terminate()` / `forceTerminate()`, `SCScreenshotManager.captureImage`.

### S10 Dock Preview Suite (`Preview` / `Önizleme`, `v2.2.0`)
- paths: `Sources/SideClickCore/Models/DockPreviewConfig.swift`, `Sources/SideClickCore/Engine/DockPreviewGeometryEngine.swift`, `Sources/SideClickCore/Services/DockAXObserverService.swift`, `Sources/SideClickCore/Services/DockSpecialWidgetsService.swift`, `Sources/SideClickApp/DockPreview/**`, `Sources/SideClickApp/Views/DockPreviewWorkspaceView.swift`, `Resources/SideClick.sdef`, `Resources/Info.plist`
- reached by: P2 (imported config/backup), P3 (local apps / calendar events / Dock folders), P5 (local macOS user)
- input: `com.apple.dock` `AXList` hover events, mouse/scroll-only Dock gesture tap (`.scrollWheel`, `.rightMouseDown` — zero `.keyDown`/`.keyUp`), Dock folder directory entries, Apple Music / Spotify `DistributedNotificationCenter` metadata, EventKit calendar events, AppleScript commands (`SideClick.sdef`), opt-in `lrclib.net` HTTPS lyrics responses.
- invariants:
  - I33 **Opt-In Default & Full Import Reset:** `DockPreviewConfig.isEnabled`, `mediaWidget.allowOnlineLyrics`, `calendarWidget.isEnabled`, `dockGestures.quickQuitEnabled`, `windowSnap.isEnabled`, and `automationEnabled` default to `false` (and `dockGestures.scrollAction == .disabled`); `DockPreviewConfigSanitizer.resetUntrustedConsentFlags` clears all of them plus `screenRecordingSkipped` on untrusted import.
  - I34 **Symlink-Bounded Folder Pop & iCloud Protection:** `DockFolderScanner` canonicalizes root and entry paths with `resolvingSymlinksInPath().standardizedFileURL`, rejects symlink escapes outside `rootPrefix`, caps directory inspection (`2000` entries / `<= 64` items), and disables iCloud dataless file materialization via `setiopolicy_np` (restored in `defer`).
  - I35 **Opt-In HTTPS Lyrics & Redirect/Size Guards:** `DockMediaService` executes zero network requests unless `allowOnlineLyrics == true`, enforces `https://lrclib.net` (port `443` only, no userinfo) on both request and `LrcLibRedirectGuard` redirects, streams with a `256 KiB` cap, re-verifies `allowOnlineLyrics` after `await`, and wipes lyrics/track RAM state on disable, `screensDidSleepNotification`, and `com.apple.screenIsLocked`.
  - I36 **Lazy EventKit & HTTPS Meeting URL Allowlist:** `DockCalendarService` instantiates `EKEventStore` lazily only when opted in, clears cached events on disable/sleep/lock, and `DockPreviewGeometryEngine.isAllowedMeetingURL` accepts strictly `https://` URLs on allowlisted video-call domains with no userinfo and default/443 port.
  - I37 **AppleScript & AX Snap Safety:** `SideClickScriptCommands` (`Resources/SideClick.sdef`) reject execution unless `dockPreview.automationEnabled && !config.isPaused`; `DockWindowSnapExecutor` excludes `ownPID`, sets `AXUIElementSetMessagingTimeout(0.20)`, and restores `AXEnhancedUserInterface` via `defer`.
- sinks: `NSWorkspace.shared.open(_:)`, `NSAppleScript` (static `"Music"`/`"Spotify"` literals with `if running then`), `URLSession` (`https://lrclib.net/api/get`), `EKEventStore`, `AXUIElementSetAttributeValue`, `NSScriptCommand`.

### S11 Window Manager (`feat/window-manager`, `v2.3.0`)
- paths: `Sources/SideClickCore/WindowManager/**`, `Sources/SideClickCore/Localization/Strings+WindowManager.swift`, `Sources/SideClickApp/WindowManager/**`, `Sources/SideClickApp/Views/WindowManagerWorkspaceView.swift`
- reached by: P2 (imported config), P3 (other local apps), P5 (local macOS user)
- input: Global Carbon hotkeys (`GlobalHotkeyManager`), passive global mouse drag/click monitors (zero `.keyDown`/`.keyUp`), Accessibility window queries/mutations (`AXUIElement`), optional pre-authorized thumbnails (`CmdTabThumbnailCaptureService`).
- invariants:
  - I38 **Opt-In Default & Empty Shortcuts:** `WindowManagerConfig.isEnabled` defaults to `false` and `shortcuts` defaults to empty (`[:]`). While disabled or paused, zero Carbon hotkeys, zero drag/titlebar monitors, zero dwell timers, and zero floating panels run.
  - I39 **Untrusted Import Consent Reset & Bounds:** `WindowManagerConfigSanitizer.sanitize(_:)` clamps numeric ranges (`gapSizePx`, split ratios, Todo width, Stage reserve, step sizes, grid dimensions), caps collections (`256`), validates Carbon hotkey combos, and `resetUntrustedConsentFlags` clears `isEnabled`, `todoModeEnabled`, `layoutHelperEnabled`, `stackBadgeEnabled`, `doubleClickTitleBar`, and `greenButtonMaximizes` on import.
  - I40 **Zero Continuous Keyboard Tap:** All global shortcuts use Carbon `RegisterEventHotKey` via `GlobalHotkeyManager` — zero `.keyDown`/`.keyUp`/`NX_KEYDOWN` added to `EventTapManager.swift`. `LayoutHelperController` uses a local Escape monitor only while its floating chooser panel is open.
  - I41 **No Forced Screen Recording & Sleep/Lock Teardown:** `LayoutHelperController` works purely with Accessibility (app icons + window titles) and reads live thumbnails only if Screen Recording is already granted. All overlays (`FootprintPreviewController`, `LayoutHelperController`, `StackBadgeController`) dismiss on `screensDidSleepNotification` and `com.apple.screenIsLocked`.
  - I42 **Own-PID Safety & Drag Coordination:** `WindowAXBridge` excludes SideClick's own PID from window queries/batch tiling, restores `AXEnhancedUserInterface` via `defer`, and `DragSnapMonitor` yields whenever `DockPreviewRuntime.isWindowSnapDragActive` is true.
- sinks: `AXUIElementSetAttributeValue`, `RegisterEventHotKey`, `NSEvent.addGlobalMonitorForEvents` (mouse-only), `CGWarpMouseCursorPosition` (opt-in cursor follow across displays).

# SideClick Architecture Baseline

> Authoritative architecture reference for **SideClick** (macOS 13+, Apple Silicon, Swift 6 / SwiftPM).
> Baseline version: `v1.1.3` (`schemaVersion = 6`, commit `ca6f06f`).

---

## 1. Package & Target Topology

SideClick is built as a single Swift Package (`Package.swift`, `swift-tools-version: 6.0`, platform `.macOS(.v13)`, default localization `"tr"`):

| Target | Path | Kind | Responsibility |
|---|---|---|---|
| `SideClickCore` | `Sources/SideClickCore/` | Library | Pure core models, `EventTapManager`, `ScrollEngine`, `RuleMatcher`, `ActionDispatcher`, `WindowFocusManager`, `FnTriggerStateMachine`, `GlobalHotkeyManager`, `ActiveAppObserver`, `AppLauncherService`, `PermissionManager`, `MouseHardwareDetector`, `ClipboardHistoryManager`, `DownloadsWatcher`, `ConfigStore`, `LaunchyWheelCodec`, `UpdateChecker`, and 8-language `L10n` tables (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`). |
| `SideClickApp` | `Sources/SideClickApp/` | Executable (`SideClick`) | `@MainActor` `AppState`, SwiftUI Settings/Monitor/Onboarding windows, `MenuBarStatusItemController`, `RadialLauncherPanelController` (`NSPanel` overlay), `OSDHudController`, `LaunchAtLoginManager`, dynamic Dock visibility (`.regular` when windows visible, `.accessory` when closed). |
| `SideClickVerify` | `Tests/SideClickVerify/` | Executable | Zero-XCTest standalone deterministic verification harness (`swift run --disable-sandbox SideClickVerify`) covering 12 test suites. |
| `SideClickCoreTests` | `Tests/SideClickCoreTests/` | Test Target | Swift Testing (`@Test`) unit suite covering `SideClickCore`. |

### 1.1 Optional Sparkle Dependency (In-App Updates)

Sparkle 2.11.2 is built from pinned, unmodified source and linked **statically** into `SideClickApp` only when `SIDECLICK_SPARKLE=1`. Without it, a fresh checkout builds and tests with no Sparkle code. `SideClickCore` never depends on Sparkle.

- **Hardened Runtime everywhere**: the app, `Contents/MacOS/Autoupdate` and `Contents/MacOS/Updater.app` are all hardened and carry no entitlements. Sparkle is never loaded as a dynamic framework.
- **Fail closed**: an enabled build stops if Sparkle is not prepared, and `Scripts/verify_sparkle_bundle.sh` rejects an incomplete bundle.
- **Same settings check twice**: `UpdateChecker.supportsInAppUpdates` (app, at run time) and `Scripts/check_update_config.py` (packaging) enforce the same feed address, key format and boolean flags. `UpdateConfigurationParityTests` runs both on the same cases.
- **One coordinator**: `UpdateCoordinator` (`SideClickCore`, `@MainActor`) lives as long as the app and runs at most one check at a time. It picks one `UpdateBackend` from its mode:

  | Mode | When | Behavior |
  |---|---|---|
  | `homebrew` | Installed with Homebrew | No backend, no network. Shows the Homebrew instructions. |
  | `notifyOnly` | Default | `GitHubUpdateBackend` reports a new release and links to it. |
  | `inApp` | Configured Sparkle build **and** user consent | `SparkleUpdateBackend` checks, and installs after the user confirms. |

- **Consent**: stored per device in `UserDefaults` (`SideClick.inAppUpdatesEnabled`, default off), never in `AppConfig`, exports or imports. There is no config schema change.
- **Launch checks only**: `checkForUpdatesOnLaunch` controls the check after launch. Sparkle's own timer, automatic downloads and system profiling stay off.
- **One quit path**: menu quit, system quit and Sparkle's relaunch all end in `applicationWillTerminate`, which saves pending settings and stops the runtimes. Open sheets are closed first because AppKit does not quit while one is attached.
- **Two release kinds**: a DMG release has no Sparkle code and needs no certificate; a Sparkle release is chosen explicitly and fails if its signing setup is incomplete. DMG releases carry the last signed feed along so that installed copies can still check for updates ([`docs/RELEASE.md`](docs/RELEASE.md)).
- **Contracts**: import, packaging, integrity, licensing and upgrades are defined in [`docs/SPARKLE_DEPENDENCY.md`](docs/SPARKLE_DEPENDENCY.md).

---

## 2. Core Event Pipeline

SideClick runs a **single** continuous session-level `CGEventTap` owned by `EventTapManager` (`Sources/SideClickCore/Engine/EventTapManager.swift`). It never creates a second continuous event tap and **never** includes `keyDown` or `keyUp` in the tap mask.

```text
macOS WindowServer / HID Session
   │
   ▼  CGEventTap (.cgSessionEventTap, .headInsertEventTap, .defaultTap)
   │  Mask: otherMouseDown | otherMouseUp | scrollWheel | flagsChanged
   │
   ├── tapDisabledByTimeout / tapDisabledByUserInput ──▶ CGEvent.tapEnable(tap, true) + passThrough
   ├── eventSourceUserData == 0x53494445434C4943 ("SIDECLIC") ──▶ passThrough (loop guard)
   │
   ├── [0] flagsChanged (Fn / Globe key only)
   │        └── FnTriggerStateMachine.handleFlagsChanged(...)
   │               └── DispatchQueue.main.async ──▶ AppState.handleFnTriggerAction
   │                      ──▶ RadialLauncherPanelController (open / toggle / commit / cancel)
   │        (always returns passThrough)
   │
   ├── [Policy] EffectiveAppPolicy.resolve(bundleIdentifier: frontmostApp, config:)
   │            (reads cached ActiveAppObserver.frontmostApp under NSLock; zero Workspace IPC)
   │
   ├── [A] scrollWheel
   │        ├── (momentumPhase == 0 && non-zero delta)
   │        │      └── WindowFocusManager.handleScrollEvent(at:config:) [async on main]
   │        └── ScrollEngine.handleScrollEvent(event, modifiers, scrollConfig, policy)
   │               ├── Trackpad / Magic Mouse (isContinuous || scrollPhase != 0 || momentumPhase != 0)
   │               │      └── .passThrough (untouched)
   │               ├── .swallowSilently (blocked horizontal only) ──▶ consume (return nil)
   │               ├── .emitDirectLine ──▶ CGEvent(scrollWheelEvent2, .line, tag: SIDECLIC).post(.cghidEventTap)
   │               └── .enqueueSmooth  ──▶ accumulate pendingDeltaY/X + rapidScrollStreak
   │                                       └── 120 Hz DispatchSourceTimer (8333 µs, leeway 500 µs,
   │                                           com.sideclick.scrollengine, .userInteractive)
   │                                           └── exponential decay step ──▶ CGEvent(.pixel, tag: SIDECLIC).post(.cghidEventTap)
   │
   └── [B] otherMouseDown / otherMouseUp (buttonNumber 2...31 only; Left=0 & Right=1 never remapped)
            ├── Live Visual Mouse Map activity callback (async on main)
            ├── Capture mode (isCapturingButton == true) ──▶ consume + onButtonCaptured(trigger)
            ├── otherMouseUp ──▶ if wheelHoldMouseButton matched: .commitAndCloseWheel;
            │                    consume iff matching otherMouseDown was consumed
            └── otherMouseDown:
                 ├── 3a. Middle-click App Wheel switch (btn==2, no modifiers, middleClickOpensWheel)
                 │        ──▶ consume + open/toggle App Wheel
                 └── 3b. RuleMatcher.match(buttonNumber, modifiers, config)
                          ├── hold-mode openAppWheel ──▶ consume + track wheelHoldMouseButton + openWheel
                          └── DispatchQueue.global(qos: .userInteractive).async
                                 └── ActionDispatcher.dispatch(action)
                                        ├── .keyCombo        ──▶ CGEvent keyDown + keyUp (.cghidEventTap, tag: SIDECLIC)
                                        ├── .systemAction    ──▶ keyboard / media NX_KEYTYPE / double-click / middle-click /
                                        │                        NSWorkspace system utility, or internal callback on main
                                        └── .disabled        ──▶ no-op (original mouse click already consumed)
```

### Key Pipeline Properties

- **Synthetic Event Loop Guard (`SideClickConstants.syntheticEventTag`)**: Every `CGEvent` synthesized by `ScrollEngine`, `ActionDispatcher`, or `AppLauncherService` sets `.eventSourceUserData = 0x5349_4445_434C_4943` (`"SIDECLIC"`). `EventTapManager.handleEvent` immediately passes through any event carrying this tag before lock acquisition or rule matching.
- **Scroll Engine (120 Hz Physics)**:
  - Pure decision core: `ScrollEngine.transformTick(_:scrollConfig:policy:)` separates Trackpad/Magic Mouse continuous/momentum events (always `.passThrough`), applies `horizontalToggleKey` (default `Shift`), vertical/horizontal reversal, horizontal blocking, `dashKey` multiplier (default `Option`, `3.0x`), and `blockSmoothKey` (default `Control`).
  - Smooth accumulation uses rapid-scroll streak scaling (`elapsed < 0.14s` accelerates up to `policy.speed`, `elapsed > 0.25s` resets streak to `1.0`), immediate inertia reset on direction reversal, and clamping of `pendingDeltaY/X` to `-50_000...50_000`.
  - The 120 Hz strict `DispatchSourceTimer` runs on serial queue `com.sideclick.scrollengine` (`.userInteractive`), computing exponential decay via `ScrollEngine.computeSmoothingStep(remaining:duration:)` (`smoothingFactor = clamp(0.24 / duration, 0.04...0.38)`, cutoff `< 0.35`, snap-to-zero `< 1.0`) and auto-cancels the timer when both axes reach zero so idle CPU overhead is zero.
- **Sleep/Wake Resilience**: `EventTapManager` observes `NSWorkspace.didWakeNotification`, stops any in-flight `ScrollEngine` timer, and re-enables the `CFMachPort` tap (`CGEvent.tapEnable(tap:enable:true)`).

---

## 3. Unified `AppConfig` Schema, Migrations & Sanitization

### 3.1 Storage Location & I/O Guardrails

- **Path**: `~/Library/Application Support/SideClick/config.json` (managed by `ConfigStore` in `Sources/SideClickCore/Storage/ConfigStore.swift`).
- **Atomic writes**: Encoded with `[.prettyPrinted, .sortedKeys]` and written via `Data.write(to:options:[.atomic])`.
- **Bounded reads**: `ConfigStore.readBoundedData(from:)` enforces regular-file verification (`URLResourceValues.isRegularFile == true`, rejecting FIFOs/directories/special files) and a strict **1 MiB** cap (`maxConfigFileBytes = 1_048_576`) both via file metadata and bounded `FileHandle.read(upToCount: maxConfigFileBytes + 1)`.
- **Runtime save debouncing**: Slider/continuous UI edits (`updateRadialLauncher(debounceSave: true)`, `updateHoverToFocus(debounceSave: true)`) update runtime engines immediately (`syncRuntimeOnly()`) and coalesce disk writes on a 250 ms timer (`scheduleDebouncedSave()`). Discrete edits persist immediately (`persistAndSync()`). `shutdownAndQuit()` flushes any pending debounced save before termination.

### 3.2 `AppConfig` Root Schema (`schemaVersion = 6`)

Defined in `Sources/SideClickCore/Models/ButtonMapping.swift`:

| Field | Type | Default | Added In |
|---|---|---|---|
| `schemaVersion` | `Int` | `6` (`currentSchemaVersion`) | v1–v3 |
| `isPaused` | `Bool` | `false` | v3 |
| `mappings` | `[ButtonMapping]` | 3 defaults (M4 Back, M5 Forward, `⌘`+M3 Mission Control) | v3 |
| `scroll` | `ScrollConfig` | Smooth ON (`iphoneWeighted`: step `26`, speed `2.2`, duration `3.4`), Reverse OFF, `Shift` horizontal toggle, `Option` dash (`3.0x`), `Control` block smooth | v3 |
| `exceptions` | `ExceptionConfig` | `.blacklist`, `apps: []` | v3 |
| `theme` | `ThemeConfig` | `.frostedGlass`, `.amber`, `glassIntensity: 0.65`, `languageOverride: nil` | v3 |
| `osdHudEnabled` | `Bool` | `true` | v4 |
| `pauseHotkey` | `KeyCombo?` | `⌃⌥⌘P` (`defaultPauseHotkey`); encoded explicitly as JSON `null` when user clears it | v4 |
| `hideMenuBarIcon` | `Bool` | `false` | v5 |
| `showPreferencesOnLaunch` | `Bool` | `true` | v5 |
| `radialLauncher` | `RadialLauncherConfig` | Enabled, trigger `.fnKey`, `.holdAndRelease`, `.customItems`, `.atCursor`, 5 default PoC apps, light haptics (`0.25`) | v5 |
| `checkForUpdatesOnLaunch` | `Bool` | `true` | v6 |
| `hoverToFocus` | `HoverToFocusConfig` | `enabled: false`, `mode: .onScroll`, `delayMs: 300`, `raiseWindow: true`, `excludedBundleIds: []` | v6 |
| `appWheelDynamicModes` | `AppWheelDynamicModesConfig` | `clipboardRingEnabled: false`, `clipboardAutoPaste: false`, `clipboardMaxItems: 8`, `downloadsRingEnabled: false`, `downloadsMaxItems: 8` | v6 |

### 3.3 `schemaVersion` History & Upgrade Strategy

| Schema Version | Release / Commit | Fields Introduced |
|---|---|---|
| `v1–v3` | `v1.0.0` (`d3ef985`) | Initial unified config: `isPaused`, `mappings`, `scroll`, `exceptions`, `theme`. Missing `schemaVersion` decodes as `1`. |
| `v4` | `v1.0.2` (`aa2a692`) | `osdHudEnabled`, `pauseHotkey` (distinguishes absent key → default `⌃⌥⌘P` vs explicit `null` → disabled). |
| `v5` | `v1.0.3` (`381e073`) | `hideMenuBarIcon`, `showPreferencesOnLaunch`, `radialLauncher` (App Wheel). |
| `v6` | `v1.1.1` (`89d7a29`) | `checkForUpdatesOnLaunch`, `hoverToFocus`, `appWheelDynamicModes` (Clipboard & Downloads rings, all OFF by default). |

Backward compatibility is implemented via `decodeIfPresent` fallbacks in `AppConfig`, `AppException`, `RadialLauncherConfig`, `RadialWheelItem`, `HoverToFocusConfig`, and `AppWheelDynamicModesConfig`. On `ConfigStore.load()`, if `config.schemaVersion < AppConfig.currentSchemaVersion`, `schemaVersion` is bumped to `6`, `ConfigStore.sanitize(_:)` is applied, and the upgraded config is re-saved atomically.

> **Known Baseline Gap (tracked for Phase 1 / Config Migration):** Currently `ConfigStore.load()` catches decode errors and returns `AppConfig()` without backing up unreadable JSON to `config.corrupt.<timestamp>.json`. Future schema bumps (`v7+`) must preserve unreadable user files via timestamped backup per `AGENTS.md` Rule 8.

### 3.4 Sanitization & Import Security Invariants (`ConfigStore.sanitize` & `importConfig`)

Every loaded, saved, exported, and imported `AppConfig` passes through `ConfigStore.sanitize(_:)`:

1. **Finite Clamping (NaN/Infinity safe)**:
   - `theme.glassIntensity`: `0.2...1.0` (default `0.65`)
   - `scroll.step`: `10.0...100.0`; `scroll.speed`: `1.0...10.0`; `scroll.duration`: `0.5...5.0`; `scroll.dashMultiplier`: `1.5...8.0`
   - `AppException` custom physics: same finite bounds (`10...100`, `1...10`, `0.5...5.0`)
   - `radialLauncher`: `diameter` (`220...420`), `ringThickness` (`56...120`), `iconSize` (`32...64`), `selectionTolerance` (`0...360`), `hapticIntensity` (`0...1`)
   - `hoverToFocus.delayMs`: `150...1000`
   - `appWheelDynamicModes`: `clipboardMaxItems` & `downloadsMaxItems` clamped to `1...16`
2. **Collection & String Bounds**:
   - `mappings` capped at `256`, `exceptions.apps` capped at `256`, `hoverToFocus.excludedBundleIds` capped at `256` (case-insensitively deduplicated), `radialLauncher.items` capped at `16`, strings truncated to `512` characters.
3. **Button & Rule Safety**:
   - Left (`0`) and right (`1`) mouse buttons and out-of-range buttons (`> 31`) are stripped via `MouseButtonLabel.isRemappable(_:)` (`2...31`).
   - Duplicate active `MouseTrigger` entries are resolved deterministically: only the first enabled rule remains enabled; subsequent duplicates are set to `isEnabled = false`.
4. **Global Hotkey Safety**:
   - Both `pauseHotkey` and `radialLauncher.trigger(.keyCombo)` are validated by `GlobalHotkeyManager.isValidGlobalHotkey(_:)`, requiring at least one supported modifier (`⌘/⌥/⌃/⇧`) and forbidding modifier-only key codes. Invalid `pauseHotkey` becomes `nil`; invalid `radialLauncher.trigger` resets to `.fnKey`.
5. **Privacy Opt-In Enforcement on Import**:
   - `ConfigStore.importConfig(from:)` forcibly sets `clipboardRingEnabled = false`, `clipboardAutoPaste = false`, and `downloadsRingEnabled = false` so imported JSON files can never silently enable clipboard monitoring, auto-paste, or `~/Downloads` access without explicit local consent.
   - If `radialLauncher.sourceMode` points to a disabled dynamic ring (`.clipboard` or `.downloads`), `sanitize(_:)` resets it to `.customItems`.

---

## 4. Feature Data Flows

### 4.1 Button-Action Flow

1. `EventTapManager` receives `.otherMouseDown` / `.otherMouseUp` for `buttonNumber ∈ 2...31`.
2. `ActiveAppObserver.frontmostApp` supplies the cached frontmost bundle ID (kept current via `NSWorkspace.didActivateApplicationNotification`).
3. `EffectiveAppPolicy.resolve(bundleIdentifier:config:)` applies global pause and `ExceptionListMode` (`.blacklist` or `.whitelist`) to determine `buttonRemappingEnabled`.
4. If enabled, `EventTapManager` checks the dedicated middle-click App Wheel override (`buttonNumber == 2`, no modifiers, `middleClickOpensWheel`), then calls `RuleMatcher.match(buttonNumber:modifiers:in:)`.
   - `RuleMatcher` filters for `isEnabled == true`, exact `buttonNumber`, and exact supported modifier intersection, selecting the highest modifier specificity count.
5. Matched `.otherMouseDown` is recorded in `consumedButtons` so its paired `.otherMouseUp` is also consumed (preventing stray clicks reaching the target app).
6. Non-wheel actions dispatch asynchronously onto `DispatchQueue.global(qos: .userInteractive)` via `ActionDispatcher.dispatch(_:onInternalAction:)`, posting tagged `CGEvent`s to `.cghidEventTap` (or invoking internal actions `.toggleSmoothScroll`, `.toggleReverseScroll`, `.openMonitor`, `.openAppWheel` back on `DispatchQueue.main`).

### 4.2 App Wheel (Radial Launcher) & Dynamic Rings Flow

App Wheel supports three trigger paths, all funneling onto `@MainActor` `AppState` → `RadialLauncherPanelController`:

1. **Fn (Globe) Key**: `EventTapManager` intercepts `.flagsChanged`, evaluates `FnTriggerStateMachine` (single press or 380 ms double-press window, chord cancellation if `⌘/⌥/⌃/⇧` is pressed concurrently), and dispatches `FnTriggerAction` (`.openWheel`, `.commitAndCloseWheel`, `.cancelWheel`, `.toggleWheel`) to `DispatchQueue.main`.
2. **Custom Global Keyboard Shortcut**: `GlobalHotkeyManager` registers a Carbon `RegisterEventHotKey` (`kEventHotKeyPressed` + `kEventHotKeyReleased`, signature `"SCHK"`, ID `2`) — avoiding any continuous keyboard `CGEventTap` — and notifies `AppState.onAppWheelPressed` / `onAppWheelReleased`.
3. **Mouse Trigger**: Either `radialLauncher.middleClickOpensWheel` or a `ButtonMapping` with `.systemAction(.openAppWheel)` (supporting `.holdAndRelease` via `wheelHoldMouseButton` tracking or `.tapToToggle`).

Overlay & Dynamic Data Lifecycle:
- `RadialLauncherPanelController` opens a borderless `NSPanel` (`canBecomeKey = true`, `canBecomeMain = false`), anchored at cursor or screen center (`RadialWheelMath.clampedPanelOrigin`), honoring `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion`, and notifies `WindowFocusManager.setWheelOverlayOpen(true)` so Hover-to-Focus pauses while the wheel is visible.
- `AppLauncherService.resolveEntries(...)` resolves one of four source modes (cycled via `Tab`):
  - `.customItems` (apps, folders, files; JSON import/export via `LaunchyWheelCodec`),
  - `.runningApps` (`NSWorkspace.shared.runningApplications`),
  - `.clipboard` (`ClipboardHistoryManager`: RAM-only FIFO, 0.5 s `changeCount` poll, baseline skip on enable, filters password-manager transient/concealed pasteboard types, caps at 16 items / 64 KiB stored / 500-char preview; optional auto-paste waits 65 ms and verifies frontmost PID, top normal window ID, and `!IsSecureEventInputEnabled()` via `WindowFocusManager.isAutoPasteTargetVerified(...)` before posting `⌘V`),
  - `.downloads` (`DownloadsWatcher`: opt-in `DispatchSourceFileSystemObject` on `~/Downloads` via utility queue `com.sideclick.downloads-watcher`, ignores `.crdownload`/`.download`/`.part`/`.tmp` and hidden files, pins wheel open for `NSDraggingSession` drag-and-drop, and auto-disables if macOS denies directory permission).

### 4.3 Hover-to-Focus (Auto-Raise) Flow

Owned by `WindowFocusManager` (`Sources/SideClickCore/Engine/WindowFocusManager.swift`), OFF by default (`hoverToFocus.enabled == false`):

- **`.onScroll` mode** (zero mouse-move overhead): `EventTapManager` invokes `windowFocusManager.handleScrollEvent(at: event.location, config:)` on non-momentum, non-zero scroll events, which hops to `DispatchQueue.main` to evaluate focus.
- **`.onHover` mode**: `syncHoverMonitor(config:isEngineRunning:)` installs `NSEvent` global + local `.mouseMoved` monitors **only** when the engine is running, unpaused, enabled, and in `.onHover` mode (removed immediately otherwise). Cursor moves convert AppKit → CoreGraphics Y-axis coordinates, ignore `<= 2 pt` jitter, and debounce via a `DispatchSourceTimer` (`150...1000 ms`, default `300 ms`).
- **Live Evaluation & Safety Guards (`@MainActor evaluateAndFocusLive`)**:
  1. Aborts if any mouse button is currently pressed (`NSEvent.pressedMouseButtons != 0`, protecting drag-and-drop and text selection) or if the App Wheel overlay is open.
  2. Checks Accessibility (`AXUIElement`) on the frontmost PID for an open menu bar / context menu (`kAXMenuRole`, `kAXMenuItemRole`, `kAXMenuBarItemRole`, or selected menu bar children).
  3. Snapshots on-screen windows via `CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements])` and runs the pure decision engine `WindowFocusManager.selectTargetWindow(...)`:
     - Suppresses if any visible popup menu window (`layer >= 100`) exists,
     - Suppresses if the frontmost window is fullscreen on the cursor's display,
     - Ignores non-normal layers (`layer != 0`) and excluded system bundle IDs / owner names (Dock, Control Center, Notification Center, Spotlight, WindowServer, etc.),
     - Honors `hoverToFocus.excludedBundleIds` and `EffectiveAppPolicy.hoverToFocusEnabled`,
     - Throttles repeated focus requests to the same `windowID` within 120 ms.
  4. Performs optional `kAXRaiseAction` + `kAXMainAttribute` via `AXUIElement`, activates `NSRunningApplication`, and emits an `AutoRaiseEvent` to the live monitor log.

### 4.4 Hardware HID Detection Flow

Owned by `MouseHardwareDetector` (`Sources/SideClickCore/Services/MouseHardwareDetector.swift`):

1. `AppState.init` calls `mouseHardwareDetector.startMonitoring()`, which runs an initial `refreshNow()` and registers `IONotificationPort` (`kIOFirstMatchNotification` & `kIOTerminatedNotification` for `kIOHIDDeviceKey`) dispatched on `DispatchQueue.main`.
2. Hotplug notifications are debounced by **350 ms** so Bluetooth HID services finish publishing `Elements` / `ReportDescriptor` properties.
3. `scanConnectedExternalMice()` queries `IOHIDManagerCopyDevices` matching Generic Desktop `Mouse` and `Pointer` usage pages **without** calling `IOHIDManagerOpen` (preventing unwanted Input Monitoring TCC prompts):
   - Excludes built-in Apple trackpads (`kIOHIDBuiltInKey == true`) and virtual/trackpad/headset entries.
   - Reads `IORegistryEntryCreateCFProperties` for each device service: extracts 1-based `kHIDPage_Button (0x09)` usages from `"Elements"`, falling back to the built-in HID 1.11 binary `ReportDescriptor` parser (`parseButtonUsagesFromHIDReportDescriptor(_:)`) when `"Elements"` is empty.
   - Converts 1-based HID usages (`1...32`) to 0-based `CGEvent` button numbers (`0...31`), merges multi-interface devices by `(productName, transport)`, and sorts by highest button count first.
4. Changes publish to `@MainActor` `AppState.detectedMice` / `detectedPrimaryMouse`, adapting the Buttons hero canvas (`MappingsListView` / `StudioMouseHeroCanvas`) dynamically and combining with `sessionDiscoveredButtons` observed live on the tap.

---

## 5. Threading & Real-Time Safety Invariants

| Execution Context | Owner / Queue | State Protection | Strict Rules |
|---|---|---|---|
| **Event Tap Callback** | `CFRunLoopGetMain()` source attached to `CGEventTap` (`EventTapManager.tapCallback`) | Short critical sections via `NSLock` (`EventTapManager.lock`, `ActiveAppObserver.lock`, `ScrollEngine.lock`) | **ZERO** disk I/O, network calls, AppKit/SwiftUI mutations, `NSWorkspace` queries, or blocking IPC inside the callback. Read snapshots under lock, unlock immediately, and dispatch UI/monitor/action work asynchronously. |
| **120 Hz Smooth Scroll Timer** | `com.sideclick.scrollengine` (serial `DispatchQueue`, `.userInteractive`) | `ScrollEngine.lock` (`NSLock`) | Lock held only while reading/updating `pendingDeltaY/X` and computing the decay step; `CGEvent.post` and monitor sample dispatch execute strictly outside the lock. |
| **Action Dispatch** | `DispatchQueue.global(qos: .userInteractive)` | Stateless `ActionDispatcher` | Runs off the event tap callback so synthetic `CGEvent` posting or `NSWorkspace.openApplication` never delays tap return or risks `tapDisabledByTimeout`. |
| **UI & App Lifecycle** | `@MainActor` (`AppState`, SwiftUI views, `RadialLauncherPanelController`, `OSDHudController`, `MenuBarStatusItemController`) | Swift 6 `@MainActor` isolation | All `@Published` mutations, `NSWindow`/`NSPanel` operations, `AXUIElement` focus checks (`evaluateAndFocusLive`), `NSOpenPanel`/`NSSavePanel`, and `GlobalHotkeyManager` registration execute on the main actor. |
| **Downloads Watcher** | `com.sideclick.downloads-watcher` (serial `DispatchQueue`, `.utility`) | `DownloadsWatcher.lock` (`NSLock`) | Filesystem scans and `DispatchSourceFileSystemObject` debouncing run off the main thread; snapshots hop to `DispatchQueue.main`. |
| **Clipboard Polling** | `ClipboardHistoryManager` (`DispatchSourceTimer`, 0.5 s) | `ClipboardHistoryManager.lock` (`NSLock`) | Polls lightweight `NSPasteboard.general.changeCount` only when opt-in clipboard ring is enabled; never writes clipboard contents to disk. |
| **Global Hotkeys & HID Hotplug** | Carbon `GetApplicationEventTarget()` (`GlobalHotkeyManager`) & `IONotificationPort` on `DispatchQueue.main` (`MouseHardwareDetector`) | `MouseHardwareDetector.lock` | No continuous keyboard `CGEventTap`; Carbon hotkeys handle only explicit modifier+key combos (`pauseHotkey` and optional App Wheel shortcut). |

### Critical Invariants Preserved Across All Phases

1. **Single Input Layer**: Exactly one continuous `CGEventTap` (`otherMouseDown | otherMouseUp | scrollWheel | flagsChanged`). Never add `keyDown` or `keyUp` to the continuous mask.
2. **No I/O in Tap Callback**: Never read/write files, `UserDefaults`, or `NSWorkspace` inside `EventTapManager.handleEvent`.
3. **Protected Primary Buttons**: Buttons `0` (Left) and `1` (Right) are unconditionally excluded from remapping and sanitization.
4. **Secure Input & Privacy**: `ShortcutCaptureSession` and clipboard auto-paste explicitly check `IsSecureEventInputEnabled()`; password-manager transient/concealed pasteboard types are discarded in RAM.
5. **Opt-In by Default**: Every new capability defaults to OFF behind a setting and preserves existing behavior on upgrade and import.

---

## 6. Baseline Verification Summary

Verified in worktree `/Users/koray/.gemini/antigravity/scratch/sc-f0-qa` (branch `feat/f0-architecture-baseline`, base commit `ca6f06f`):

- **Toolchain**: `Apple Swift version 6.2.3 (swiftlang-6.2.3.3.21 clang-1700.6.3.2)`, target `arm64-apple-macosx28.0`
- **Build Command**: `swift build --disable-sandbox` — **Succeeded** (`SideClickCore`, `SideClickApp` / `SideClick`, `SideClickVerify`)
- **Verification Command**: `swift run --disable-sandbox SideClickVerify` — **161 passed, 0 failed** across 12 test suites:
  1. Localization (8 Languages), Themes & ScrollPresets
  2. Permissions, Modifiers, KeyCodes & Helpers
  3. RuleMatcher & Button Safety
  4. ScrollEngine (Mos Scroll Features)
  5. App Exceptions & EffectiveAppPolicy
  6. Predefined Actions, Presets & Media Key Capture
  7. ConfigStore & JSON Migration
  8. Visual Mouse Map, Mini OSD HUD & Global Pause Hotkey
  9. App Wheel (Radial Launcher)
  10. GitHub Releases Update Checker
  11. Hover-to-Focus (Auto-Raise) & Dynamic App Wheel Rings
  12. Automatic Mouse Hardware Button Detection
- **Swift Testing Target (`Tests/SideClickCoreTests/`)**: **62 `@Test` cases** across 9 test files (`AppExceptionPolicyTests`, `ConfigStoreTests`, `LocalizationTests`, `PermissionsAndCoreHelpersTests`, `PredefinedActionsTests`, `RadialLauncherTests`, `RuleMatcherTests`, `ScrollEngineTests`, `VisualMapHudHotkeyTests`).

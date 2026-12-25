import Foundation
import SideClickCore
import Testing

@Suite("Menu Bar Hover Reveal Tests")
struct MenuBarHoverTests {
    @Test("Exact defaults -g arguments match macOS global domain preference contract")
    func exactArguments() {
        #expect(MenuBarHoverService.enableArguments == [
            "write", "-g", "MenuBarShowMenuItemsOnHover", "-bool", "true"
        ])
        #expect(MenuBarHoverService.disableWriteArguments == [
            "write", "-g", "MenuBarShowMenuItemsOnHover", "-bool", "false"
        ])
        #expect(MenuBarHoverService.restoreDefaultArguments == [
            "delete", "-g", "MenuBarShowMenuItemsOnHover"
        ])
        #expect(MenuBarHoverService.readArguments == [
            "read", "-g", "MenuBarShowMenuItemsOnHover"
        ])
    }

    @Test("restoreDefault writes false, deletes key, and triggers MenuBar reloader")
    func restoreWritesFalseDeletesAndReloads() {
        final class Recorder: @unchecked Sendable {
            private let lock = NSLock()
            var commands: [[String]] = []
            var reloadCount = 0
            func append(_ cmd: [String]) { lock.lock(); commands.append(cmd); lock.unlock() }
            func markReload() { lock.lock(); reloadCount += 1; lock.unlock() }
        }
        let rec = Recorder()
        let service = MenuBarHoverService(
            runner: { args in
                rec.append(args)
                return MenuBarDefaultsOutput(exitCode: 0)
            },
            reloader: { rec.markReload() }
        )
        #expect(service.restoreDefault() == .applied(enabled: false))
        #expect(rec.commands == [
            MenuBarHoverService.disableWriteArguments,
            MenuBarHoverService.restoreDefaultArguments
        ])
        #expect(rec.reloadCount == 1)
    }

    @Test("Enable and restoreDefault handle success, missing key, permission denied, and errors")
    func applyResults() {
        let okService = MenuBarHoverService { _ in MenuBarDefaultsOutput(exitCode: 0) }
        #expect(okService.enable() == .applied(enabled: true))
        #expect(okService.restoreDefault() == .applied(enabled: false))

        let missingKeyService = MenuBarHoverService { _ in
            MenuBarDefaultsOutput(exitCode: 1, stderr: "Domain (kCFPreferencesAnyApplication) not found.")
        }
        #expect(missingKeyService.restoreDefault() == .applied(enabled: false))

        let permService = MenuBarHoverService { _ in
            MenuBarDefaultsOutput(exitCode: 1, stderr: "Could not write domain kCFPreferencesAnyApplication; Operation not permitted")
        }
        if case .permissionRequired = permService.enable() {} else {
            Issue.record("Expected permissionRequired on enable")
        }
        if case .permissionRequired = permService.restoreDefault() {} else {
            Issue.record("Expected permissionRequired on restoreDefault")
        }

        let failService = MenuBarHoverService { _ in
            MenuBarDefaultsOutput(exitCode: 2, stderr: "Unexpected defaults error")
        }
        if case .failed = failService.enable() {} else {
            Issue.record("Expected failed on generic non-zero exit")
        }
    }

    @Test("readState parses boolean values, notSet, and permission errors")
    func readStateParsing() {
        #expect(MenuBarHoverService { _ in MenuBarDefaultsOutput(exitCode: 0, stdout: "1\n") }.readState() == .value(true))
        #expect(MenuBarHoverService { _ in MenuBarDefaultsOutput(exitCode: 0, stdout: "true") }.readState() == .value(true))
        #expect(MenuBarHoverService { _ in MenuBarDefaultsOutput(exitCode: 0, stdout: "0\n") }.readState() == .value(false))
        #expect(MenuBarHoverService { _ in MenuBarDefaultsOutput(exitCode: 0, stdout: "false") }.readState() == .value(false))
        #expect(MenuBarHoverService { _ in
            MenuBarDefaultsOutput(exitCode: 1, stderr: "The domain/default pair of (kCFPreferencesAnyApplication, MenuBarShowMenuItemsOnHover) does not exist")
        }.readState() == .notSet)

        let permRead = MenuBarHoverService { _ in
            MenuBarDefaultsOutput(exitCode: 1, stderr: "Operation not permitted")
        }.readState()
        if case .permissionRequired = permRead {} else {
            Issue.record("Expected permissionRequired on blocked read")
        }

        let failedRead = MenuBarHoverService { _ in
            MenuBarDefaultsOutput(exitCode: -1, stderr: "Timed out running defaults command.")
        }.readState()
        if case .failed = failedRead {} else {
            Issue.record("Expected failed on timed-out/unclassified read")
        }
    }

    @Test("AppConfig schema v13 defaults OFF, decodes v12 JSON, and ConfigStore + backup import reset consent")
    func configMigrationAndImportSafety() throws {
        #expect(AppConfig.currentSchemaVersion >= 13)
        let fresh = AppConfig()
        #expect(fresh.menuBarShowItemsOnHover == false)

        var enabledCfg = AppConfig()
        enabledCfg.menuBarShowItemsOnHover = true
        let encoded = try JSONEncoder().encode(enabledCfg)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: encoded)
        #expect(decoded.menuBarShowItemsOnHover == true)

        // Simulate v12 JSON missing the new key
        var json = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        json.removeValue(forKey: "menuBarShowItemsOnHover")
        json["schemaVersion"] = 12
        let legacyData = try JSONSerialization.data(withJSONObject: json)
        let migrated = try JSONDecoder().decode(AppConfig.self, from: legacyData)
        #expect(migrated.menuBarShowItemsOnHover == false)

        // Untrusted ConfigStore import resets menuBarShowItemsOnHover to false
        let store = ConfigStore(fileURL: FileManager.default.temporaryDirectory.appendingPathComponent("sideclick-mbh-test.json"))
        let imported = try store.importConfig(from: encoded)
        #expect(imported.menuBarShowItemsOnHover == false)

        // Full backup import also resets menuBarShowItemsOnHover to false
        let backupData = try SideClickBackupCodec.exportBackup(from: enabledCfg, scope: .fullBackup, appVersion: "2.0.0")
        let inspected = try SideClickBackupCodec.inspectImport(from: backupData)
        let applied = try SideClickBackupCodec.applyImport(inspected, onto: AppConfig(), userConfirmedDangerousActions: true)
        #expect(applied.menuBarShowItemsOnHover == false)
    }

    @Test("MenuBarHoverStrings covers all 8 languages with zero forbidden jargon")
    func localizationAndJargonGuard() {
        let forbidden = [
            "defaults ", "-g ", "NSGlobalDomain", ".GlobalPreferences",
            "com.apple.MenuBar", "cfprefsd", "CGEvent", "event tap", "bundle ID", "PID"
        ]
        for language in AppLanguage.allCases {
            for key in MenuBarHoverStringKey.allCases {
                let value = MenuBarHoverStrings.text(key, language: language).trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!value.isEmpty, "Empty string for \(key) in \(language)")
                for banned in forbidden {
                    #expect(!value.localizedCaseInsensitiveContains(banned), "Jargon '\(banned)' in \(language).\(key)")
                }
            }
        }
    }
}

import CryptoKit
import Foundation
import Testing

/// Runs the real release scripts against a local stand-in for GitHub. Nothing touches the network.
struct ReleasePipelineTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private struct Result {
        let status: Int32
        let output: String
    }

    private struct Release {
        var tag: String
        var date: String
        var assets: [String] = []
        var draft = false
        var prerelease = false
    }

    /// A temporary folder with a fake `gh` that serves files from `<folder>/<tag>/<asset>`.
    private final class GitHub {
        let folder: URL
        var output: URL { folder.appendingPathComponent("out") }

        init(_ releases: [Release], latest: String = "") throws {
            folder = FileManager.default.temporaryDirectory.appendingPathComponent("sideclick-release-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder.appendingPathComponent("bin"), withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            let list = releases.map { release -> [String: Any] in
                ["tag_name": release.tag, "published_at": release.draft ? NSNull() : release.date, "draft": release.draft,
                 "prerelease": release.prerelease, "assets": release.assets.map { ["name": $0] }]
            }
            try JSONSerialization.data(withJSONObject: list).write(to: folder.appendingPathComponent("releases.json"))
            try JSONSerialization.data(withJSONObject: ["tag_name": latest]).write(to: folder.appendingPathComponent("latest.json"))
            try stub("gh", """
            case "$1 $2" in
                "api --paginate") exec jq -r "$5" "$FAKE/releases.json" ;;
                "api "*) exec jq -r "$4" "$FAKE/latest.json" ;;
                "release download") cp "$FAKE/$3/$7" "$9/" ;;
                *) exit 1 ;;
            esac
            """)
        }

        deinit { try? FileManager.default.removeItem(at: folder) }

        func stub(_ name: String, _ body: String) throws {
            let file = folder.appendingPathComponent("bin/\(name)")
            try "#!/bin/bash\n\(body)\n".write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }

        func write(_ data: Data, _ path: String) throws {
            let file = folder.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: file)
        }

        var keptFeed: Data? { try? Data(contentsOf: output.appendingPathComponent("appcast.xml")) }

        func run(_ script: String, _ arguments: String..., environment: [String: String] = [:]) throws -> Result {
            var values = ProcessInfo.processInfo.environment
            for name in ["SIDECLICK_SPARKLE", "SPARKLE_PUBLIC_ED_KEY", "SIGN_IDENTITY", "REQUIRE_PRODUCTION_CONFIG", "BUILD_NUMBER",
                         "VERSION", "GITHUB_OWNER", "GITHUB_REPO", "GITHUB_ACTIONS"] { values[name] = nil }
            values["PATH"] = folder.appendingPathComponent("bin").path + ":" + (values["PATH"] ?? "/usr/bin:/bin")
            values["FAKE"] = folder.path
            values.merge(environment) { $1 }
            return try ReleasePipelineTests.launch("/bin/bash", [root.appendingPathComponent("Scripts/\(script)").path] + arguments, values)
        }
    }

    private static func launch(_ tool: String, _ arguments: [String], _ environment: [String: String]? = nil) throws -> Result {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        if let environment { process.environment = environment }
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Result(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }

    private static let sparkleAssets = ["SideClick-2.4.0.dmg", "SideClick-2.4.0.zip", "appcast.xml"]
    private static let beforeSparkle = Release(tag: "v2.3.0", date: "2027-01-01T00:00:00Z", assets: ["SideClick-2.3.0.dmg"])
    private static let sparkle = Release(tag: "v2.4.0", date: "2027-02-01T00:00:00Z", assets: sparkleAssets)

    /// Publishes a correctly signed 2.4.0 update with a disposable key and returns its feed.
    private func addSignedUpdate(to gitHub: GitHub) throws -> Data {
        let key = Curve25519.Signing.PrivateKey()
        let info: [String: Any] = [
            "SUPublicEDKey": key.publicKey.rawRepresentation.base64EncodedString(),
            "CFBundleIdentifier": "com.sideclick.app", "CFBundleVersion": "40", "CFBundleShortVersionString": "2.4.0"
        ]
        try gitHub.write(PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0), "SideClick.app/Contents/Info.plist")
        let zip = gitHub.folder.appendingPathComponent("v2.4.0/SideClick-2.4.0.zip")
        try FileManager.default.createDirectory(at: zip.deletingLastPathComponent(), withIntermediateDirectories: true)
        let packed = try Self.launch("/usr/bin/ditto", ["-c", "-k", "--keepParent", gitHub.folder.appendingPathComponent("SideClick.app").path, zip.path])
        try #require(packed.status == 0)
        let archive = try Data(contentsOf: zip)
        let content = Data("""
        <?xml version="1.0"?>
        <rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel><item>
        <sparkle:version>40</sparkle:version><sparkle:shortVersionString>2.4.0</sparkle:shortVersionString>
        <sparkle:bundleIdentifier>com.sideclick.app</sparkle:bundleIdentifier>
        <enclosure url="https://github.com/koraymers/SideClick/releases/download/v2.4.0/SideClick-2.4.0.zip" length="\(archive.count)" \
        sparkle:edSignature="\(try key.signature(for: archive).base64EncodedString())"/>
        </item></channel></rss>

        """.utf8)
        let signature = try key.signature(for: content).base64EncodedString()
        let feed = content + Data("<!-- sparkle-signatures:\nedSignature: \(signature)\nlength: \(content.count)\n-->\n".utf8)
        try gitHub.write(feed, "v2.4.0/appcast.xml")
        return feed
    }

    // MARK: - DMG-only releases and the update feed

    @Test func dmgReleaseNeedsNoFeedBeforeTheFirstSparkleRelease() throws {
        let gitHub = try GitHub([Self.beforeSparkle], latest: "v2.3.0")
        #expect(try gitHub.run("update_feed.sh", "keep", gitHub.output.path).status == 0)
        #expect(gitHub.keptFeed == nil)
        #expect(try gitHub.run("update_feed.sh", "guard", "2.3.1", gitHub.output.path).status == 0)
        #expect(try gitHub.run("update_feed.sh", "check").status == 0)
    }

    @Test func dmgReleaseCarriesTheSignedFeedUnchanged() throws {
        // v2.5.0 is DMG-only and already carries the feed, so the newest feed points to an older release.
        let carried = Release(tag: "v2.5.0", date: "2027-03-01T00:00:00Z", assets: ["SideClick-2.5.0.dmg", "appcast.xml"])
        let gitHub = try GitHub([carried, Self.sparkle, Self.beforeSparkle], latest: "v2.5.0")
        let feed = try addSignedUpdate(to: gitHub)
        try gitHub.write(feed, "v2.5.0/appcast.xml")

        let keep = try gitHub.run("update_feed.sh", "keep", gitHub.output.path)
        #expect(keep.status == 0, "\(keep.output)")
        #expect(gitHub.keptFeed == feed)
        #expect(try gitHub.run("update_feed.sh", "guard", "2.6.0", gitHub.output.path).status == 0)
        // Rebuilding the DMG-only release itself stays possible.
        #expect(try gitHub.run("update_feed.sh", "guard", "2.5.0", gitHub.output.path).status == 0)
        #expect(try gitHub.run("update_feed.sh", "check").status == 0)
    }

    @Test func alteredFeedStopsTheRelease() throws {
        let gitHub = try GitHub([Self.sparkle], latest: "v2.4.0")
        let feed = try addSignedUpdate(to: gitHub)
        let altered = String(decoding: feed, as: UTF8.self).replacingOccurrences(of: ">40<", with: ">41<")
        try gitHub.write(Data(altered.utf8), "v2.4.0/appcast.xml")
        let keep = try gitHub.run("update_feed.sh", "keep", gitHub.output.path)
        #expect(keep.status != 0)
        #expect(keep.output.contains("signature does not match"), "\(keep.output)")
        #expect(gitHub.keptFeed == nil)
    }

    @Test func guardRefusesMissingStaleOrMixedReleases() throws {
        let gitHub = try GitHub([Self.sparkle, Self.beforeSparkle], latest: "v2.4.0")
        try gitHub.write(Data("current".utf8), "v2.4.0/appcast.xml")
        let missing = try gitHub.run("update_feed.sh", "guard", "2.5.0", gitHub.output.path)
        #expect(missing.status != 0 && missing.output.contains("would break in-app updates"))
        try gitHub.write(Data("older".utf8), "out/appcast.xml")
        #expect(try gitHub.run("update_feed.sh", "guard", "2.5.0", gitHub.output.path).status != 0)
        try gitHub.write(Data("current".utf8), "out/appcast.xml")
        #expect(try gitHub.run("update_feed.sh", "guard", "2.5.0", gitHub.output.path).status == 0)
        #expect(try gitHub.run("update_feed.sh", "guard", "2.4.0", gitHub.output.path).status != 0)

        let draft = try GitHub([Release(tag: "v2.4.0", date: "", assets: Self.sparkleAssets, draft: true), Self.beforeSparkle])
        #expect(try draft.run("update_feed.sh", "guard", "2.4.0", draft.output.path).status != 0)
        // A feed that was never published is not one to keep.
        #expect(try draft.run("update_feed.sh", "guard", "2.5.0", draft.output.path).status == 0)
    }

    @Test func checkReportsALatestReleaseWithoutFeed() throws {
        let manual = Release(tag: "v2.5.0", date: "2027-03-01T00:00:00Z", assets: ["SideClick-2.5.0.dmg"])
        let broken = try GitHub([manual, Self.sparkle], latest: "v2.5.0")
        #expect(try broken.run("update_feed.sh", "check").status != 0)
        // A feed on a prerelease never reaches users.
        var beta = Self.sparkle
        beta.prerelease = true
        #expect(try GitHub([manual, beta], latest: "v2.5.0").run("update_feed.sh", "check").status == 0)
    }

    @Test func unreachableGitHubStopsEveryCheck() throws {
        let gitHub = try GitHub([])
        try gitHub.stub("gh", "exit 1")
        #expect(try gitHub.run("update_feed.sh", "keep", gitHub.output.path).status != 0)
        #expect(try gitHub.run("update_feed.sh", "guard", "2.5.0", gitHub.output.path).status != 0)
        #expect(try gitHub.run("update_feed.sh", "check").status != 0)
    }

    // MARK: - Explicit Sparkle choice

    @Test func incompleteSparkleRequestsStopBeforeBuilding() throws {
        let gitHub = try GitHub([])
        // Reaching `swift` would mean that a check let the request through.
        try gitHub.stub("swift", "echo BUILD-STARTED; exit 1")
        let key = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        let refused: [[String: String]] = [
            ["SIDECLICK_SPARKLE": "true"], ["SIDECLICK_SPARKLE": "yes"],
            ["SPARKLE_PUBLIC_ED_KEY": key], ["SIDECLICK_SPARKLE": "0", "SPARKLE_PUBLIC_ED_KEY": key],
            ["REQUIRE_PRODUCTION_CONFIG": "1", "SIDECLICK_SPARKLE": "1", "SIGN_IDENTITY": "Test"],
            ["REQUIRE_PRODUCTION_CONFIG": "1", "SIDECLICK_SPARKLE": "1", "SPARKLE_PUBLIC_ED_KEY": key],
            ["REQUIRE_PRODUCTION_CONFIG": "1", "SIDECLICK_SPARKLE": "1", "SPARKLE_PUBLIC_ED_KEY": key, "SIGN_IDENTITY": "-"],
            ["REQUIRE_PRODUCTION_CONFIG": "1", "SIDECLICK_SPARKLE": "0", "SIGN_IDENTITY": "Test"]
        ]
        for environment in refused {
            let result = try gitHub.run("build_app.sh", environment: environment)
            #expect(result.status != 0 && result.output.contains("HATA") && !result.output.contains("BUILD-STARTED"), "\(environment.keys): \(result.output)")
        }
        // A DMG release needs no key, certificate or other setup.
        #expect(try gitHub.run("build_app.sh").output.contains("BUILD-STARTED"))
    }

    @Test func onlyDmgReleasesRaiseTheBuildNumberThemselves() throws {
        let gitHub = try GitHub([], latest: "v2.3.1")
        let repository = try String(contentsOf: Self.root.appendingPathComponent("Resources/BUILD_NUMBER"), encoding: .utf8)
        let committed = try #require(Int(repository.trimmingCharacters(in: .whitespacesAndNewlines)))
        try gitHub.stub("hdiutil", """
        [ "$1" = attach ] || exit 0
        mkdir -p "${@: -1}/SideClick.app/Contents"
        plutil -create xml1 "${@: -1}/SideClick.app/Contents/Info.plist"
        plutil -insert CFBundleVersion -string "$PUBLISHED" "${@: -1}/SideClick.app/Contents/Info.plist"
        """)
        try gitHub.write(Data(), "v2.3.1/SideClick-2.3.1.dmg")
        func resolve(published: Int, automatic: Bool) throws -> Result {
            try gitHub.run("resolve_build_number.sh", environment: [
                "PUBLISHED": String(published), "REQUIRE_PUBLISHED_CHECK": "1", "AUTO_INCREMENT": automatic ? "1" : "0"
            ])
        }
        #expect(try resolve(published: committed + 5, automatic: true).output.hasSuffix("\n\(committed + 6)\n"))
        #expect(try resolve(published: committed - 1, automatic: true).output.hasSuffix("\n\(committed)\n"))
        #expect(try resolve(published: committed - 1, automatic: false).status == 0)
        #expect(try resolve(published: committed, automatic: false).status != 0)
    }

    @Test func plainDmgNeverUsesFinder() throws {
        let script = try String(contentsOf: Self.root.appendingPathComponent("Scripts/create_dmg.sh"), encoding: .utf8)
        let plain = try #require(script.range(of: "if [[ \"${DMG_LAYOUT}\" == \"plain\" ]]; then"))
        let styled = try #require(script.range(of: "elif command -v create-dmg", range: plain.upperBound..<script.endIndex))
        let finder = try #require(script.range(of: "osascript"))
        #expect(!script[plain.upperBound..<styled.lowerBound].contains("create-dmg "))
        #expect(finder.lowerBound > styled.lowerBound)
    }
}

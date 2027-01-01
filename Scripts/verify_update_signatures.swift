// Checks an update archive and appcast with the PUBLIC key embedded in the app, as an installed copy will.
// Checking with the private key alone cannot notice that the app carries a different public key.
// Usage: swift verify_update_signatures.swift <extracted .app> <archive> <appcast.xml> <expected download URL>
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("FAIL: \(message)\n".utf8))
    exit(1)
}

let arguments = CommandLine.arguments
guard arguments.count == 5 else { fail("expected: app, archive, appcast, download URL") }
let plistURL = URL(fileURLWithPath: arguments[1]).appendingPathComponent("Contents/Info.plist")
guard let plist = try? PropertyListSerialization.propertyList(from: Data(contentsOf: plistURL), format: nil),
      let info = plist as? [String: Any],
      let archive = try? Data(contentsOf: URL(fileURLWithPath: arguments[2])),
      let appcast = try? Data(contentsOf: URL(fileURLWithPath: arguments[3])) else { fail("cannot read the inputs") }

guard let encodedKey = info["SUPublicEDKey"] as? String, let rawKey = Data(base64Encoded: encodedKey),
      let key = try? Curve25519.Signing.PublicKey(rawRepresentation: rawKey) else {
    fail("the app has no usable public key")
}
func isSigned(_ data: Data, _ signature: String?) -> Bool {
    guard let signature, let raw = Data(base64Encoded: signature) else { return false }
    return key.isValidSignature(raw, for: data)
}

// Same layout as Sparkle's SPUExtractAppcastContent: the signature covers everything before the last block.
guard let block = appcast.range(of: Data("<!-- sparkle-signatures:\n".utf8), options: .backwards),
      let end = appcast.range(of: Data("-->".utf8), in: block.upperBound..<appcast.endIndex),
      let fields = String(data: appcast[block.upperBound..<end.lowerBound], encoding: .utf8) else {
    fail("the appcast is not signed")
}
let content = Data(appcast[..<block.lowerBound])
func field(_ name: String) -> String? {
    fields.split(separator: "\n").first { $0.hasPrefix(name) }
        .map { $0.dropFirst(name.count).trimmingCharacters(in: .whitespaces) }
}
guard isSigned(content, field("edSignature:")) else { fail("the appcast signature does not match the app's public key") }
guard field("length:") == String(content.count) else { fail("the signed appcast length is wrong") }

guard let document = try? XMLDocument(data: content, options: [.nodeLoadExternalEntitiesNever]) else {
    fail("the appcast is not valid XML")
}
func nodes(_ name: String) -> [XMLNode] { (try? document.nodes(forXPath: "//*[name()='\(name)']")) ?? [] }
func single(_ name: String) -> XMLNode {
    let found = nodes(name)
    guard found.count == 1 else { fail("expected exactly one <\(name)>, found \(found.count)") }
    return found[0]
}
_ = single("item")
guard let enclosure = single("enclosure") as? XMLElement else { fail("the enclosure is not an element") }
guard isSigned(archive, enclosure.attribute(forName: "sparkle:edSignature")?.stringValue) else {
    fail("the archive signature does not match the app's public key")
}
let expected: [(String, String?, String?)] = [
    ("archive length", enclosure.attribute(forName: "length")?.stringValue, String(archive.count)),
    ("download URL", enclosure.attribute(forName: "url")?.stringValue, arguments[4]),
    ("bundle identifier", single("sparkle:bundleIdentifier").stringValue, info["CFBundleIdentifier"] as? String),
    ("build number", single("sparkle:version").stringValue, info["CFBundleVersion"] as? String),
    ("version", single("sparkle:shortVersionString").stringValue, info["CFBundleShortVersionString"] as? String)
]
for (name, actual, wanted) in expected {
    guard let wanted, actual == wanted else { fail("\(name) is \(actual ?? "missing"), the app expects \(wanted ?? "nothing")") }
}
print("PASS: archive and appcast match the public key, version and identity inside the app")

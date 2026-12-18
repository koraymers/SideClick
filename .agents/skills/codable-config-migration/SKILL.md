---
name: codable-config-migration
description: Unified Codable schema management, schemaVersion migrations, corrupt-file backups, parallel extension files, and safe .sideclick.json import/export.
---

1. Single root `Codable` config model covering Global, App Profiles, Device Profiles, Gestures, Macros, App Wheel, Pointer, and Advanced Scroll.
2. Increment `schemaVersion` on every schema change and write deterministic migrations; decode new fields with `decodeIfPresent` defaulting to existing behavior.
3. Never delete unreadable config files; back them up as `config.corrupt.<timestamp>.json` and notify the user calmly.
4. Parallel lanes write `Sources/SideClickCore/Models/Config+<Feature>.swift` extensions; Root Agent merges into `AppConfig` at the Merge Barrier.
5. Import validates schema, never auto-runs macros/shortcuts, highlights dangerous actions (Force Quit, Lock Screen, Type Text) for explicit user confirmation, and never exports clipboard or downloads history.

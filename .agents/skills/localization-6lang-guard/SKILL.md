---
name: localization-6lang-guard
description: Enforce complete, natural, jargon-free localization across all supported languages (en, tr, es, zh-Hans, de, fr, it, ru) with zero-conflict string extensions.
---

1. Every visible string, alert, HUD label, and VoiceOver description ships in `en`, `tr`, `es`, `zh-Hans`, `de`, `fr` (plus `it` and `ru` already supported by SideClick).
2. Parallel lanes write into `Sources/SideClickCore/Localization/Strings+<Feature>.swift`; Root Agent consolidates at Merge Barriers.
3. Use native macOS Settings terminology per locale (Accessibility -> TR: `Erişilebilirlik`, DE: `Bedienungshilfen`, FR: `Accessibilité`, ES: `Accesibilidad`, ZH: `辅助功能`, IT: `Accessibilità`, RU: `Универсальный доступ`).
4. Add an automated localization completeness & banned-jargon test in `SideClickVerify` that fails if any key is missing, empty, or contains banned technical jargon.

import CoreGraphics
import Foundation
import SideClickCore
import Testing

@Suite("Phase 2 Compass HUD & Overlay (US-4.2) Tests")
struct Phase2CompassHUDTests {
    private static let bannedTechnicalJargon: [String] = [
        "hid++",
        "iohidmanager",
        "cgevent",
        "event tap",
        "eventtap",
        "delta",
        "bundle id",
        "bundleid",
        "pid",
        "tcc",
        "quartz"
    ]

    @Test("CompassHUDState defaults to hidden with motion trail off and empty trail")
    func defaultStateIsOff() {
        let state = CompassHUDState()
        #expect(state.isVisible == false)
        #expect(state.showMotionTrail == false)
        #expect(state.anchorPoint == .zero)
        #expect(state.currentPoint == .zero)
        #expect(state.activeSlotId == nil)
        #expect(state.activeActionTitle == nil)
        #expect(state.slots.isEmpty)
        #expect(state.trailPoints.isEmpty)
        #expect(CompassHUDState.maxTrailPoints == 24)
    }

    @Test("appendedTrail and CompassHUDState cap motion trail at max 24 most-recent points")
    func motionTrailCapsAtMax24Points() {
        var trail: [CGPoint] = []
        for index in 0..<100 {
            trail = appendedTrail(trail, point: CGPoint(x: CGFloat(index), y: CGFloat(index * 2)))
            #expect(trail.count <= 24)
        }

        #expect(trail.count == 24)
        #expect(trail.first == CGPoint(x: 76, y: 152))
        #expect(trail.last == CGPoint(x: 99, y: 198))

        // Even if caller passes a larger maxPoints, hard cap of 24 is enforced.
        let overLimit = appendedTrail(trail, point: CGPoint(x: 100, y: 200), maxPoints: 500)
        #expect(overLimit.count == 24)
        #expect(overLimit.first == CGPoint(x: 77, y: 154))
        #expect(overLimit.last == CGPoint(x: 100, y: 200))

        // Smaller explicit maxPoints is respected.
        let smallLimit = appendedTrail(trail, point: CGPoint(x: 101, y: 202), maxPoints: 5)
        #expect(smallLimit.count == 5)
        #expect(smallLimit.last == CGPoint(x: 101, y: 202))

        // CompassHUDState initializer caps pre-populated trails > 24.
        let fiftyPoints = (0..<50).map { CGPoint(x: CGFloat($0), y: 0) }
        var state = CompassHUDState(showMotionTrail: true, trailPoints: fiftyPoints)
        #expect(state.trailPoints.count == 24)
        #expect(state.trailPoints.first == CGPoint(x: 26, y: 0))
        #expect(state.trailPoints.last == CGPoint(x: 49, y: 0))

        // Direct mutation & helper append also stay capped at 24.
        state.trailPoints.append(CGPoint(x: 50, y: 0))
        #expect(state.trailPoints.count == 24)
        #expect(state.trailPoints.first == CGPoint(x: 27, y: 0))
        #expect(state.trailPoints.last == CGPoint(x: 50, y: 0))

        let updated = state.appendingTrailPoint(CGPoint(x: 51, y: 0))
        #expect(updated.trailPoints.count == 24)
        #expect(updated.trailPoints.last == CGPoint(x: 51, y: 0))

        // Non-finite points are ignored cleanly.
        let withNaN = appendedTrail(
            [CGPoint(x: 1, y: 2)],
            point: CGPoint(x: CGFloat.nan, y: 5)
        )
        #expect(withNaN == [CGPoint(x: 1, y: 2)])
    }

    @Test("clampedOverlayFrame keeps HUD safely inside visible screen bounds on all 4 edges and corners")
    func clampedOverlayFrameRespectsAllFourEdges() {
        let visibleFrame = CGRect(x: 0, y: 40, width: 1440, height: 860)
        let panelSize = CGSize(width: 280, height: 280)
        let margin: CGFloat = 12

        // Centered anchor stays centered on anchor.
        let centerAnchor = CGPoint(x: 720, y: 470)
        let centerFrame = clampedOverlayFrame(
            anchor: centerAnchor,
            panelSize: panelSize,
            visibleFrame: visibleFrame,
            margin: margin
        )
        #expect(centerFrame == CGRect(x: 580, y: 330, width: 280, height: 280))

        // Left edge clamp
        let leftFrame = clampedOverlayFrame(
            anchor: CGPoint(x: 5, y: 470),
            panelSize: panelSize,
            visibleFrame: visibleFrame,
            margin: margin
        )
        #expect(leftFrame.minX == visibleFrame.minX + margin)
        #expect(leftFrame.maxX <= visibleFrame.maxX - margin)
        #expect(leftFrame.size == panelSize)

        // Right edge clamp
        let rightFrame = clampedOverlayFrame(
            anchor: CGPoint(x: 1438, y: 470),
            panelSize: panelSize,
            visibleFrame: visibleFrame,
            margin: margin
        )
        #expect(rightFrame.maxX == visibleFrame.maxX - margin)
        #expect(rightFrame.minX >= visibleFrame.minX + margin)

        // Bottom edge clamp
        let bottomFrame = clampedOverlayFrame(
            anchor: CGPoint(x: 720, y: 42),
            panelSize: panelSize,
            visibleFrame: visibleFrame,
            margin: margin
        )
        #expect(bottomFrame.minY == visibleFrame.minY + margin)
        #expect(bottomFrame.maxY <= visibleFrame.maxY - margin)

        // Top edge clamp
        let topFrame = clampedOverlayFrame(
            anchor: CGPoint(x: 720, y: 899),
            panelSize: panelSize,
            visibleFrame: visibleFrame,
            margin: margin
        )
        #expect(topFrame.maxY == visibleFrame.maxY - margin)
        #expect(topFrame.minY >= visibleFrame.minY + margin)

        // All 4 extreme corners on a secondary monitor with negative/offset origin
        let secondaryScreen = CGRect(x: -1920, y: 100, width: 1920, height: 1080)
        let corners: [CGPoint] = [
            CGPoint(x: -1920, y: 100),
            CGPoint(x: 0, y: 100),
            CGPoint(x: -1920, y: 1180),
            CGPoint(x: 0, y: 1180)
        ]
        for corner in corners {
            let clamped = clampedOverlayFrame(
                anchor: corner,
                panelSize: panelSize,
                visibleFrame: secondaryScreen,
                margin: margin
            )
            #expect(clamped.minX >= secondaryScreen.minX + margin)
            #expect(clamped.maxX <= secondaryScreen.maxX - margin)
            #expect(clamped.minY >= secondaryScreen.minY + margin)
            #expect(clamped.maxY <= secondaryScreen.maxY - margin)
            #expect(clamped.size == panelSize)
        }
    }

    @Test("CompassHUDState resolves active slot and title consistently")
    func activeSlotAndTitleResolution() {
        let up = CompassDirectionSlot(
            id: "up",
            angleDegrees: 0,
            label: "Mission Control",
            symbolName: "rectangle.3.group",
            isActive: false
        )
        let right = CompassDirectionSlot(
            id: "right",
            angleDegrees: 90,
            label: "Next Space",
            symbolName: "arrow.right.square",
            isActive: true
        )

        let byActiveFlag = CompassHUDState(
            isVisible: true,
            slots: [up, right]
        )
        #expect(byActiveFlag.resolvedActiveSlot == right)
        #expect(byActiveFlag.resolvedActiveTitle == "Next Space")

        let byExplicitIdAndTitle = CompassHUDState(
            isVisible: true,
            activeSlotId: "up",
            activeActionTitle: "Show All Windows",
            slots: [up, right]
        )
        #expect(byExplicitIdAndTitle.resolvedActiveSlot == up)
        #expect(byExplicitIdAndTitle.resolvedActiveTitle == "Show All Windows")
    }

    @Test("Every CompassHUDStringKey is complete across all 8 languages and matches required English copy")
    func compassHUDStringsCompleteAcrossAllEightLanguages() {
        #expect(AppLanguage.allCases.count == 8)
        #expect(!CompassHUDStringKey.allCases.isEmpty)

        #expect(CompassHUDStrings.text(.gestureCompass, language: .english) == "Gesture Compass")
        #expect(CompassHUDStrings.text(.releaseToTrigger, language: .english) == "Release to Trigger")
        #expect(CompassHUDStrings.text(.moveFurtherToChoose, language: .english) == "Move further to choose")
        #expect(CompassHUDStrings.text(.motionTrail, language: .english) == "Motion Trail")
        #expect(CompassHUDStrings.text(.previewCompass, language: .english) == "Preview Compass")
        #expect(CompassHUDStrings.text(.compassOverlay, language: .english) == "Compass Overlay")

        for key in CompassHUDStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = CompassHUDStrings.text(key, language: language)
                #expect(
                    !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    "Missing or empty Compass HUD string for '\(key.rawValue)' in '\(language.rawValue)'"
                )
            }
        }
    }

    @Test("All CompassHUDStrings contain zero banned technical jargon across all 8 languages")
    func compassHUDStringsContainZeroTechnicalJargon() {
        for key in CompassHUDStringKey.allCases {
            for language in AppLanguage.allCases {
                let value = CompassHUDStrings.text(key, language: language)
                let lowered = value.lowercased()
                for term in Self.bannedTechnicalJargon {
                    #expect(
                        !lowered.contains(term),
                        "Banned jargon '\(term)' found in '\(key.rawValue)' (\(language.rawValue)): \(value)"
                    )
                }
            }
        }
    }

    @Test("VoiceOver selection formatter produces clear values with and without active selection")
    func voiceOverSelectionFormatter() {
        for language in AppLanguage.allCases {
            let idle = CompassHUDStrings.accessibilitySelectionValue(
                activeActionTitle: nil,
                language: language
            )
            #expect(idle == CompassHUDStrings.text(.moveFurtherToChoose, language: language))

            let active = CompassHUDStrings.accessibilitySelectionValue(
                activeActionTitle: "Mission Control",
                language: language
            )
            #expect(active.contains("Mission Control"))
            #expect(active.contains(CompassHUDStrings.text(.releaseToTrigger, language: language)))
        }
    }
}

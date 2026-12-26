import CoreGraphics
import Foundation

/// History tray hover / hit-test / anchor coverage (split out to keep
/// `SystomTextLogicTests` under SwiftLint `type_body_length` with `--strict`).
enum ClipboardHistoryTrayLogicTests {
    static func runAll() {
        testHistoryTrayHoverTriggerScope()
        testHistoryTrayHitTesting()
        testHistoryTrayAnchorModeAndPersistence()
        testHistoryTrayPreviewSelection()
    }

    static func testHistoryTrayHoverTriggerScope() {
        let size = CGSize(width: 900, height: 600)
        let collapsed = ClipboardHistoryTrayModel.LayoutMetrics(
            containerSize: size,
            isAnchored: false,
            isTrayExpanded: false,
            hasPreview: false
        )

        let midPanel = CGPoint(x: 450, y: 300)
        let nearRightButNotPill = CGPoint(x: size.width - 40, y: 300)
        let pillPoint = CGPoint(x: size.width - 4, y: 300)

        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.region(at: midPanel, metrics: collapsed) == .mainWorkspace,
            "mid-panel maps to main workspace"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.shouldOpenFromHover(of: .mainWorkspace, isAnchored: false),
            "main workspace must not open the tray on hover"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.region(at: nearRightButNotPill, metrics: collapsed) == .mainWorkspace,
            "points left of the pill strip stay main workspace"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.shouldOpenFromHover(
                of: ClipboardHistoryTrayModel.region(at: nearRightButNotPill, metrics: collapsed),
                isAnchored: false
            ),
            "near-right main panel coordinates do not open the tray"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.region(at: pillPoint, metrics: collapsed) == .historyPill,
            "trailing edge strip is the History pill"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.shouldOpenFromHover(of: .historyPill, isAnchored: false),
            "only the History pill opens the tray on hover"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.shouldOpenFromHover(of: .historyPill, isAnchored: true),
            "anchored mode does not use hover-to-open"
        )

        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: true,
                pointerOverPreview: false,
                searchFieldFocused: false,
                isAnchored: false
            ),
            "tray stays open while pointer is over the tray"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: true,
                searchFieldFocused: false,
                isAnchored: false
            ),
            "tray stays open while pointer is over the preview"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: false,
                searchFieldFocused: true,
                isAnchored: false
            ),
            "tray stays open while search field is focused"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: false,
                searchFieldFocused: false,
                isAnchored: false
            ),
            "tray hides after leaving pill/tray/preview without search focus"
        )
    }

    static func testHistoryTrayHitTesting() {
        let size = CGSize(width: 900, height: 600)
        let expanded = ClipboardHistoryTrayModel.LayoutMetrics(
            containerSize: size,
            isAnchored: false,
            isTrayExpanded: true,
            hasPreview: true
        )
        let collapsed = ClipboardHistoryTrayModel.LayoutMetrics(
            containerSize: size,
            isAnchored: false,
            isTrayExpanded: false,
            hasPreview: false
        )

        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.mainWorkspaceAllowsHitTesting(
                isAnchored: false,
                isTrayExpanded: true
            ),
            "overlay tray disables main editor hit-testing so AppKit cannot steal clicks"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.mainWorkspaceAllowsHitTesting(
                isAnchored: false,
                isTrayExpanded: false
            ),
            "collapsed hover mode keeps the main editor interactive"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.mainWorkspaceAllowsHitTesting(
                isAnchored: true,
                isTrayExpanded: true
            ),
            "docked/anchored mode keeps the main editor interactive"
        )

        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.trayControlsAreHitTestable(isTrayVisible: true),
            "visible tray controls are hit-testable"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.trayControlsAreHitTestable(isTrayVisible: false),
            "hidden tray controls are not hit-testable"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.pillAllowsHitTesting(isAnchored: false, isTrayExpanded: false),
            "collapsed hover mode lets the pill receive pointer events"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.pillAllowsHitTesting(isAnchored: false, isTrayExpanded: true),
            "expanded overlay yields the trailing strip to the tray for clicks"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.pillAllowsHitTesting(isAnchored: true, isTrayExpanded: true),
            "anchored mode does not hit-test the hover pill"
        )

        let tray = ClipboardHistoryTrayModel.trayFrame(
            containerWidth: size.width,
            containerHeight: size.height
        )
        let searchFrame = CGRect(x: tray.minX + 12, y: 44, width: tray.width - 24, height: 24)
        let rowFrame = CGRect(x: tray.minX, y: 90, width: tray.width, height: 56)
        let clearFrame = CGRect(x: tray.minX + 10, y: tray.maxY - 40, width: 120, height: 28)
        let frames: [ClipboardHistoryTrayModel.TrayControl: CGRect] = [
            .searchField: searchFrame,
            .historyRow: rowFrame,
            .clearUnpinned: clearFrame
        ]

        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: searchFrame.midX, y: searchFrame.midY),
                metrics: expanded,
                frames: frames
            ) == .searchField,
            "search field receives hits when tray is expanded"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: rowFrame.midX, y: rowFrame.midY),
                metrics: expanded,
                frames: frames
            ) == .historyRow,
            "history rows receive hits when tray is expanded"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: clearFrame.midX, y: clearFrame.midY),
                metrics: expanded,
                frames: frames
            ) == .clearUnpinned,
            "Clear Unpinned receives hits when tray is expanded"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: searchFrame.midX, y: searchFrame.midY),
                metrics: collapsed,
                frames: frames
            ) == nil,
            "search field is not clickable while the overlay tray is hidden"
        )

        let previewPoint = CGPoint(
            x: size.width - ClipboardHistoryTrayModel.trayWidth - 20,
            y: 40
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.region(at: previewPoint, metrics: expanded) == .preview,
            "preview panel region is recognized beside an expanded tray"
        )
    }

    static func testHistoryTrayAnchorModeAndPersistence() {
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.isDockedLayout(isAnchored: true),
            "anchored mode uses docked layout"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.isDockedLayout(isAnchored: false),
            "hover mode is not docked"
        )
        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.showsHoverPill(isAnchored: true),
            "hover pill hides while anchored"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.showsHoverPill(isAnchored: false),
            "hover pill shows in hover mode"
        )

        let width: CGFloat = 1000
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.mainEditorWidth(containerWidth: width, isAnchored: true)
                == width - ClipboardHistoryTrayModel.trayWidth,
            "anchored mode shrinks the main editor so the tray does not overlap toolbar"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.mainEditorWidth(containerWidth: width, isAnchored: false)
                == width,
            "hover mode leaves the main editor full width (tray overlays)"
        )

        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: false,
                searchFieldFocused: false,
                isAnchored: true
            ),
            "anchored tray stays expanded regardless of pointer"
        )

        let suite = "systom.text.tests.historyTray.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            SystomTextLogicTests.expect(false, "UserDefaults suite creates")
            return
        }
        defer { defaults.removePersistentDomain(forName: suite) }

        SystomTextLogicTests.onMainActor {
            let store = SettingsStore(defaults: defaults)
            SystomTextLogicTests.expect(!store.historyTrayAnchored, "history tray defaults to hover mode")
            store.historyTrayAnchored = true
            SystomTextLogicTests.expect(
                defaults.bool(forKey: ClipboardHistoryTrayModel.anchoredDefaultsKey),
                "anchor preference writes UserDefaults"
            )

            let reloaded = SettingsStore(defaults: defaults)
            SystomTextLogicTests.expect(
                reloaded.historyTrayAnchored,
                "anchor preference persists across SettingsStore loads"
            )

            reloaded.historyTrayAnchored = false
            SystomTextLogicTests.expect(
                !defaults.bool(forKey: ClipboardHistoryTrayModel.anchoredDefaultsKey),
                "switching back to hover mode persists"
            )
        }
    }

    static func testHistoryTrayPreviewSelection() {
        let first = UUID()
        let second = UUID()

        SystomTextLogicTests.expect(
            !ClipboardHistoryTrayModel.shouldOpenPreviewOnRowHover(),
            "hovering a history row must not open the preview"
        )

        let opened = ClipboardHistoryTrayModel.previewSelection(
            afterSelecting: first,
            current: nil
        )
        SystomTextLogicTests.expect(opened == first, "clicking a row opens that item’s preview")

        let switched = ClipboardHistoryTrayModel.previewSelection(
            afterSelecting: second,
            current: first
        )
        SystomTextLogicTests.expect(
            switched == second,
            "clicking a different row switches the preview selection"
        )

        let closedBySecondClick = ClipboardHistoryTrayModel.previewSelection(
            afterSelecting: second,
            current: second
        )
        SystomTextLogicTests.expect(
            closedBySecondClick == nil,
            "second-clicking the previewed row closes the preview"
        )

        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.dismissedPreviewSelection() == nil,
            "close / dismiss clears the preview selection"
        )

        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.previewSelection(
                afterTrayExpanded: true,
                current: first
            ) == first,
            "an expanded tray keeps the current preview selection"
        )
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.previewSelection(
                afterTrayExpanded: false,
                current: first
            ) == nil,
            "collapsing the hover tray clears the preview selection"
        )

        let size = CGSize(width: 900, height: 600)
        let expanded = ClipboardHistoryTrayModel.LayoutMetrics(
            containerSize: size,
            isAnchored: false,
            isTrayExpanded: true,
            hasPreview: true
        )
        let previewFrame = ClipboardHistoryTrayModel.previewFrame(
            containerWidth: size.width,
            containerHeight: size.height
        )
        let closeFrame = CGRect(
            x: previewFrame.maxX - 36,
            y: previewFrame.minY + 12,
            width: 24,
            height: 24
        )
        let copyFrame = CGRect(
            x: previewFrame.maxX - 180,
            y: previewFrame.minY + 10,
            width: 130,
            height: 28
        )
        let frames: [ClipboardHistoryTrayModel.TrayControl: CGRect] = [
            .closePreview: closeFrame,
            .copyToClipboard: copyFrame
        ]
        SystomTextLogicTests.expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: closeFrame.midX, y: closeFrame.midY),
                metrics: expanded,
                frames: frames
            ) == .closePreview,
            "preview close button is hit-testable in the preview region"
        )
    }
}

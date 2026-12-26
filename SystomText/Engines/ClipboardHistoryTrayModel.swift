import CoreGraphics
import Foundation

/// Pure layout / hover / hit-test rules for the Clipboard history tray.
/// Kept free of SwiftUI so logic tests can cover Kelly’s hover and clickability bugs.
enum ClipboardHistoryTrayModel {
    static let trayWidth: CGFloat = 280
    static let previewWidth: CGFloat = 360
    /// Compact History pill docked on the trailing edge (not a full-height strip).
    static let pillWidth: CGFloat = 28
    static let pillHeight: CGFloat = 84
    static let hoverExitGrace: TimeInterval = 0.3
    static let previewVerticalInset: CGFloat = 16
    static let previewTrailingGap: CGFloat = 8

    /// UserDefaults key for anchored (docked) vs hover show/hide preference.
    static let anchoredDefaultsKey = "systom.text.historyTrayAnchored"

    enum Region: Equatable {
        case mainWorkspace
        case historyPill
        case historyTray
        case preview
        case outside
    }

    enum TrayControl: Equatable {
        case searchField
        case historyRow
        case clearUnpinned
        case anchorToggle
        case pauseButton
        case copyToClipboard
        case closePreview
    }

    struct LayoutMetrics: Equatable {
        var containerSize: CGSize
        var isAnchored: Bool
        var isTrayExpanded: Bool
        var hasPreview: Bool
    }

    // MARK: - Regions

    /// Map a point in container coordinates (origin top-leading) to a tray region.
    static func region(at point: CGPoint, metrics: LayoutMetrics) -> Region {
        let bounds = CGRect(origin: .zero, size: metrics.containerSize)
        guard bounds.contains(point) else { return .outside }

        let width = metrics.containerSize.width
        let height = metrics.containerSize.height
        let trayVisible = metrics.isAnchored || metrics.isTrayExpanded

        if trayVisible {
            let trayMinX = width - trayWidth
            if point.x >= trayMinX {
                return .historyTray
            }

            if metrics.hasPreview {
                let previewFrame = previewFrame(containerWidth: width, containerHeight: height)
                if previewFrame.contains(point) {
                    return .preview
                }
            }
            return .mainWorkspace
        }

        // Collapsed hover mode: only the compact right-edge pill is special —
        // never a full-height strip or wide invisible tray column.
        if pillFrame(containerWidth: width, containerHeight: height).contains(point) {
            return .historyPill
        }
        return .mainWorkspace
    }

    static func previewFrame(containerWidth: CGFloat, containerHeight: CGFloat) -> CGRect {
        let trayMinX = containerWidth - trayWidth
        return CGRect(
            x: trayMinX - previewTrailingGap - previewWidth,
            y: previewVerticalInset,
            width: previewWidth,
            height: max(0, containerHeight - previewVerticalInset * 2)
        )
    }

    /// Bounded, vertically centered pill frame — the sole collapsed hover hit target.
    static func pillFrame(containerWidth: CGFloat, containerHeight: CGFloat) -> CGRect {
        CGRect(
            x: containerWidth - pillWidth,
            y: max(0, (containerHeight - pillHeight) / 2),
            width: pillWidth,
            height: min(pillHeight, containerHeight)
        )
    }

    static func trayFrame(containerWidth: CGFloat, containerHeight: CGFloat) -> CGRect {
        CGRect(
            x: containerWidth - trayWidth,
            y: 0,
            width: trayWidth,
            height: containerHeight
        )
    }

    // MARK: - Preview selection

    /// Hovering a history row must never open the medium preview panel.
    static func shouldOpenPreviewOnRowHover() -> Bool {
        false
    }

    /// Single-click a history row: open that item’s preview, or close it when the
    /// same already-previewed row is clicked again (second-click dismiss).
    static func previewSelection(afterSelecting clickedID: UUID, current: UUID?) -> UUID? {
        if current == clickedID {
            return nil
        }
        return clickedID
    }

    /// Explicit close / dismiss clears the preview selection.
    static func dismissedPreviewSelection() -> UUID? {
        nil
    }

    /// Collapsing the hover tray clears any open preview.
    static func previewSelection(afterTrayExpanded trayExpanded: Bool, current: UUID?) -> UUID? {
        trayExpanded ? current : nil
    }

    // MARK: - Hover reveal / keep-open

    /// Opening from hover is allowed only when the pointer enters the History pill
    /// (never arbitrary coordinates in the main clipboard panel).
    static func shouldOpenFromHover(of region: Region, isAnchored: Bool) -> Bool {
        guard !isAnchored else { return false }
        return region == .historyPill
    }

    /// Keep the overlay tray expanded while the pointer is over the pill / tray /
    /// preview, while the search field has focus, or while anchored (always visible).
    static func shouldKeepExpanded(
        pointerOverPill: Bool,
        pointerOverTray: Bool,
        pointerOverPreview: Bool,
        searchFieldFocused: Bool,
        isAnchored: Bool
    ) -> Bool {
        if isAnchored { return true }
        return pointerOverPill
            || pointerOverTray
            || pointerOverPreview
            || searchFieldFocused
    }

    // MARK: - Layout / hit-testing policy

    /// Anchored mode docks the tray; hover mode overlays it.
    static func isDockedLayout(isAnchored: Bool) -> Bool {
        isAnchored
    }

    /// Right-edge hover pill is hover-mode only.
    static func showsHoverPill(isAnchored: Bool) -> Bool {
        !isAnchored
    }

    /// Pill accepts pointer events only while collapsed. Once the tray is open, the
    /// tray itself owns the trailing column so rows / buttons remain clickable.
    static func pillAllowsHitTesting(isAnchored: Bool, isTrayExpanded: Bool) -> Bool {
        showsHoverPill(isAnchored: isAnchored) && !isTrayExpanded
    }

    /// When the tray overlays the AppKit `MonospaceEditorView`, the editor must not
    /// receive hits or it steals clicks from the SwiftUI tray (search / rows / buttons).
    static func mainWorkspaceAllowsHitTesting(isAnchored: Bool, isTrayExpanded: Bool) -> Bool {
        if isAnchored { return true }
        return !isTrayExpanded
    }

    /// Tray interactive controls only receive clicks when the tray is actually visible.
    static func trayControlsAreHitTestable(isTrayVisible: Bool) -> Bool {
        isTrayVisible
    }

    /// Resolve which tray control (if any) owns a point inside the visible tray column.
    static func hitTestControl(
        at point: CGPoint,
        metrics: LayoutMetrics,
        frames: [TrayControl: CGRect]
    ) -> TrayControl? {
        let trayVisible = metrics.isAnchored || metrics.isTrayExpanded
        guard trayControlsAreHitTestable(isTrayVisible: trayVisible) else { return nil }

        let owningRegion = region(at: point, metrics: metrics)
        switch owningRegion {
        case .historyTray, .historyPill:
            break
        case .preview:
            let previewOrder: [TrayControl] = [.closePreview, .copyToClipboard]
            for control in previewOrder {
                if let frame = frames[control], frame.contains(point) {
                    return control
                }
            }
            return nil
        case .mainWorkspace, .outside:
            return nil
        }

        // Prefer specific controls over generic tray chrome.
        let order: [TrayControl] = [
            .searchField,
            .historyRow,
            .clearUnpinned,
            .anchorToggle,
            .pauseButton,
            .copyToClipboard,
            .closePreview
        ]
        for control in order {
            if let frame = frames[control], frame.contains(point) {
                return control
            }
        }
        return nil
    }

    static func mainEditorWidth(containerWidth: CGFloat, isAnchored: Bool) -> CGFloat {
        if isAnchored {
            return max(0, containerWidth - trayWidth)
        }
        return containerWidth
    }
}

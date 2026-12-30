import CoreGraphics

/// Frames this far from a display edge still count as touching it.
let FILL_TOLERANCE: CGFloat = 1

/// Frames with a coordinate beyond this are treated as garbage.
private let MAX_COORDINATE: CGFloat = 1_000_000

enum Edge: Sendable { case top, bottom }

/// An exposed strip along a display edge.
/// Coordinates are global display coordinates: origin at the top left of the
/// main display, Y growing downward. Event locations and Accessibility window
/// frames use the same space.
struct EdgeBand: Equatable, Sendable {
    let minX: CGFloat
    let maxX: CGFloat
    let edge: Edge
    let boundary: CGFloat
    let margin: CGFloat

    // maxY is exclusive. Measure from the last addressable row at the bottom.
    var target: CGFloat { edge == .top ? boundary + margin : boundary - 1 - margin }

    /// The point moved to just inside the display beyond the strip, or nil when the point is not in it.
    func clamped(_ point: CGPoint) -> CGPoint? {
        let isInSpan = point.x >= minX && point.x < maxX
        let isInStrip = edge == .top
            ? point.y >= boundary && point.y < target
            : point.y < boundary && point.y > target
        guard isInSpan && isInStrip else { return nil }
        return CGPoint(x: point.x, y: target)
    }
}

/// Leave shared sections open so the pointer can cross between displays.
func edgeBands(_ edge: Edge, for display: CGRect, displays: [CGRect], margin: CGFloat) -> [EdgeBand] {
    let boundary = edge == .top ? display.minY : display.maxY
    let covered = displays
        .filter { other in
            other != display
                && abs((edge == .top ? other.maxY : other.minY) - boundary) <= FILL_TOLERANCE
                && other.minX < display.maxX && other.maxX > display.minX
        }
        .map { (max($0.minX, display.minX), min($0.maxX, display.maxX)) }
        .sorted { $0.0 < $1.0 }
    var bands: [EdgeBand] = []
    var start = display.minX
    for (coverStart, coverEnd) in covered {
        if coverStart > start {
            bands.append(EdgeBand(minX: start, maxX: coverStart, edge: edge, boundary: boundary, margin: margin))
        }
        start = max(start, coverEnd)
    }
    if start < display.maxX {
        bands.append(EdgeBand(minX: start, maxX: display.maxX, edge: edge, boundary: boundary, margin: margin))
    }
    return bands
}

/// The first band's clamp of `point`, or nil when no band applies.
func clamp(_ point: CGPoint, bands: [EdgeBand]) -> CGPoint? {
    for band in bands {
        if let moved = band.clamped(point) {
            return moved
        }
    }
    return nil
}

/// Where the event tap should move a pointer event, or nil to leave it alone.
/// Only the combination of Control and Option bypasses both edges.
func adjustedLocation(_ point: CGPoint, flags: CGEventFlags, bands: [EdgeBand]) -> CGPoint? {
    guard !flags.contains([.maskControl, .maskAlternate]), !bands.isEmpty else { return nil }
    return clamp(point, bands: bands)
}

/// One window as read through Accessibility.
/// `isFullScreen` is nil when the app does not report the attribute.
struct WindowInfo: Equatable, Sendable {
    let frame: CGRect
    let isFullScreen: Bool?
}

/// True when a frame read from another process is finite, of real size, and
/// within any plausible display arrangement.
func isUsable(_ frame: CGRect) -> Bool {
    let values = [frame.origin.x, frame.origin.y, frame.size.width, frame.size.height]
    guard values.allSatisfy({ $0.isFinite && abs($0) < MAX_COORDINATE }) else { return false }
    return frame.width > 1 && frame.height > 1
}

/// True when `frame` matches `display` on every edge.
func fills(_ display: CGRect, with frame: CGRect) -> Bool {
    abs(frame.minX - display.minX) <= FILL_TOLERANCE
        && abs(frame.minY - display.minY) <= FILL_TOLERANCE
        && abs(frame.maxX - display.maxX) <= FILL_TOLERANCE
        && abs(frame.maxY - display.maxY) <= FILL_TOLERANCE
}

/// True when `window` is full screen on `display`.
/// A window that reports full screen counts for the display under its center.
/// A window that does not report it counts only when it fills a display exactly.
private func isFullScreen(_ window: WindowInfo, on display: CGRect) -> Bool {
    switch window.isFullScreen {
    case .some(true):
        return display.contains(CGPoint(x: window.frame.midX, y: window.frame.midY))
    case .some(false):
        return false
    case .none:
        return fills(display, with: window.frame)
    }
}

/// The displays that hold a full-screen window.
func fullScreenDisplays(windows: [WindowInfo], displays: [CGRect]) -> [CGRect] {
    displays.filter { display in
        windows.contains { isFullScreen($0, on: display) }
    }
}

/// How far below the display's top edge the full-screen window starts, or nil
/// when no window is full screen there. On a Mac with a camera housing in the
/// screen, macOS places full-screen windows below the menu bar area and leaves
/// that area black. The pointer still opens this Mac's menu bar anywhere in it.
func fullScreenTopInset(windows: [WindowInfo], display: CGRect) -> CGFloat? {
    let insets = windows
        .filter { isFullScreen($0, on: display) }
        .map { min(max($0.frame.minY - display.minY, 0), MAX_TOP_INSET) }
    return insets.min()
}

/// The largest gap above a full-screen window that counts as the menu bar area.
/// Anything larger is a frame caught mid-animation.
let MAX_TOP_INSET: CGFloat = 80

/// Bands for every display that holds a full-screen window. Only the top needs the inset.
func bandsForFullScreen(windows: [WindowInfo], displays: [CGRect], margin: CGFloat) -> [EdgeBand] {
    displays.flatMap { display -> [EdgeBand] in
        guard let inset = fullScreenTopInset(windows: windows, display: display) else { return [] }
        return edgeBands(.top, for: display, displays: displays, margin: inset + margin)
            + edgeBands(.bottom, for: display, displays: displays, margin: margin)
    }
}

import CoreGraphics

/// Frames this far from a display edge still count as touching it.
let FILL_TOLERANCE: CGFloat = 1

/// Frames with a coordinate beyond this are treated as garbage.
private let MAX_COORDINATE: CGFloat = 1_000_000

enum Edge: Sendable {
    case top, bottom, left, right

    static func dock(_ orientation: String?) -> Edge {
        switch orientation?.lowercased() {
        case "left": return .left
        case "right": return .right
        default: return .bottom
        }
    }

    var isSide: Bool { self == .left || self == .right }
    var isMinimum: Bool { self == .top || self == .left }

    func start(_ rect: CGRect) -> CGFloat { isSide ? rect.minY : rect.minX }
    func end(_ rect: CGRect) -> CGFloat { isSide ? rect.maxY : rect.maxX }
    func position(_ rect: CGRect, opposite: Bool = false) -> CGFloat {
        let useMinimum = isMinimum != opposite
        if isSide { return useMinimum ? rect.minX : rect.maxX }
        return useMinimum ? rect.minY : rect.maxY
    }
}

/// An exposed strip along a display edge.
/// Coordinates are global display coordinates: origin at the top left of the
/// main display, Y growing downward. Event locations and Accessibility window
/// frames use the same space.
struct EdgeBand: Equatable, Sendable {
    let spanStart: CGFloat
    let spanEnd: CGFloat
    let edge: Edge
    let boundary: CGFloat
    let margin: CGFloat

    // The far bounds are exclusive. Measure from the last addressable row or column.
    var target: CGFloat { edge.isMinimum ? boundary + margin : boundary - 1 - margin }

    func clamped(_ point: CGPoint) -> CGPoint? {
        let along = edge.isSide ? point.y : point.x
        let across = edge.isSide ? point.x : point.y
        guard along >= spanStart && along < spanEnd else { return nil }
        let inside = edge.isMinimum
            ? across >= boundary && across < target
            : across < boundary && across > target
        guard inside else { return nil }
        return edge.isSide ? CGPoint(x: target, y: point.y) : CGPoint(x: point.x, y: target)
    }
}

/// Leave shared sections open so the pointer can cross between displays.
func edgeBands(_ edge: Edge, for display: CGRect, displays: [CGRect], margin: CGFloat) -> [EdgeBand] {
    let boundary = edge.position(display)
    let lower = edge.start(display)
    let upper = edge.end(display)
    let covered = displays
        .filter { other in
            other != display
                && abs(edge.position(other, opposite: true) - boundary) <= FILL_TOLERANCE
                && edge.start(other) < upper && edge.end(other) > lower
        }
        .map { (max(edge.start($0), lower), min(edge.end($0), upper)) }
        .sorted { $0.0 < $1.0 }
    var bands: [EdgeBand] = []
    var start = lower
    for (coverStart, coverEnd) in covered {
        if coverStart > start {
            bands.append(EdgeBand(spanStart: start, spanEnd: coverStart, edge: edge, boundary: boundary, margin: margin))
        }
        start = max(start, coverEnd)
    }
    if start < upper {
        bands.append(EdgeBand(spanStart: start, spanEnd: upper, edge: edge, boundary: boundary, margin: margin))
    }
    return bands
}

/// Test the original point against both strips so a corner moves on both axes.
func clamp(_ point: CGPoint, bands: [EdgeBand]) -> CGPoint? {
    var result = point
    for band in bands {
        guard let moved = band.clamped(point) else { continue }
        if band.edge.isSide { result.x = moved.x } else { result.y = moved.y }
    }
    return result == point ? nil : result
}

/// Where the event tap should move a pointer event, or nil to leave it alone.
/// Hold all configured modifiers to bypass both edges.
func adjustedLocation(_ point: CGPoint, flags: CGEventFlags, bands: [EdgeBand], keys: OverrideKeys) -> CGPoint? {
    guard !flags.contains(keys.flags), !bands.isEmpty else { return nil }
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
func bandsForFullScreen(windows: [WindowInfo], displays: [CGRect], margin: CGFloat, dock: Edge = .bottom) -> [EdgeBand] {
    displays.flatMap { display -> [EdgeBand] in
        guard let inset = fullScreenTopInset(windows: windows, display: display) else { return [] }
        return edgeBands(.top, for: display, displays: displays, margin: inset + margin)
            + edgeBands(dock, for: display, displays: displays, margin: margin)
    }
}

struct RemoteHover: Equatable, Sendable {
    static let marker: Int64 = 0x4D4247484F564552
    let point: CGPoint
    let flags: CGEventFlags
    let pid: Int32

    // The local target is exactly one configured margin inside the content.
    // Undo that margin only on clamped axes, preserving any camera inset.
    static func plan(point: CGPoint, local: CGPoint?, margin: CGFloat,
                     type: CGEventType, flags: CGEventFlags, pid: Int32?) -> RemoteHover? {
        guard type == .mouseMoved, let local, let pid, pid > 0, local != point else { return nil }
        func edge(_ original: CGFloat, _ safe: CGFloat) -> CGFloat {
            if original == safe { return safe }
            return original < safe ? safe - margin : safe + margin
        }
        let target = CGPoint(x: edge(point.x, local.x), y: edge(point.y, local.y))
        return RemoteHover(point: target, flags: flags, pid: pid)
    }
}

/// Keep at most one delivery scheduled. A later ordinary move, click, drag,
/// or override cancels the pending hover before it can reach Screen Sharing.
struct HoverBuffer: Sendable {
    private var pending: RemoteHover?
    private var scheduled = false
    private var updatedAt: Double = 0

    mutating func replace(_ hover: RemoteHover?, now: Double) -> Bool {
        pending = hover
        updatedAt = now
        guard hover != nil, !scheduled else { return false }
        scheduled = true
        return true
    }

    mutating func take(now: Double) -> RemoteHover? {
        defer { pending = nil; scheduled = false }
        return now - updatedAt < 0.1 ? pending : nil
    }
}

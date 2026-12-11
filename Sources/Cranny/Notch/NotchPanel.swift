import AppKit
import SwiftUI

/// Borderless, transparent panel that sits above the menu bar and hosts the notch UI.
///
/// Once pinned to a frame by `NotchController`, external move and resize requests (for example
/// from window managers using Accessibility, or AppKit clamping windows below the menu bar)
/// are rejected so the notch never drifts away from the top of the screen.
final class NotchPanel: NSPanel {
    private(set) var pinnedFrame: NSRect?
    private var applyingPin = false

    init(frame: NSRect) {
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isMovable = false
        isMovableByWindowBackground = false
        canHide = false
        isExcludedFromWindowsMenu = true
        isRestorable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        acceptsMouseMovedEvents = true
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// The only way the panel should move or resize.
    func pin(to frame: NSRect) {
        pinnedFrame = frame
        guard self.frame != frame else { return }
        applyingPin = true
        defer { applyingPin = false }
        super.setFrame(frame, display: true)
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        pinnedFrame ?? frameRect
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        if !applyingPin, let pinnedFrame {
            if self.frame != pinnedFrame { pin(to: pinnedFrame) }
            return
        }
        super.setFrame(frameRect, display: flag)
    }

    override func setFrame(_ frameRect: NSRect, display displayFlag: Bool, animate animateFlag: Bool) {
        if !applyingPin, let pinnedFrame {
            if self.frame != pinnedFrame { pin(to: pinnedFrame) }
            return
        }
        super.setFrame(frameRect, display: displayFlag, animate: animateFlag)
    }

    override func setFrameOrigin(_ point: NSPoint) {
        if !applyingPin, let pinnedFrame {
            if self.frame != pinnedFrame { pin(to: pinnedFrame) }
            return
        }
        super.setFrameOrigin(point)
    }

    override func setFrameTopLeftPoint(_ point: NSPoint) {
        if !applyingPin, let pinnedFrame {
            if self.frame != pinnedFrame { pin(to: pinnedFrame) }
            return
        }
        super.setFrameTopLeftPoint(point)
    }

    override func setAccessibilityFrame(_ value: NSRect) {}

    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        if selector == #selector(NSAccessibilityProtocol.setAccessibilityFrame(_:)) { return false }
        return super.isAccessibilitySelectorAllowed(selector)
    }

    // Window managers like Rectangle move windows through the legacy AXPosition attribute,
    // which AppKit still reports as settable even when `isMovable` is false.
    @available(*, deprecated)
    override func accessibilityIsAttributeSettable(_ attribute: NSAccessibility.Attribute) -> Bool {
        if attribute == .position || attribute == .size { return false }
        return super.accessibilityIsAttributeSettable(attribute)
    }

    @available(*, deprecated)
    override func accessibilitySetValue(_ value: Any?, forAttribute attribute: NSAccessibility.Attribute) {
        if attribute == .position || attribute == .size { return }
        super.accessibilitySetValue(value, forAttribute: attribute)
    }
}

/// Hosting view that reacts to the first click even though the app never becomes active.
final class NotchHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The notch outline: concave "ears" where it meets the top of the screen and
/// rounded bottom corners. `top` is the ear radius, `bottom` the lower corner radius.
struct NotchShape: Shape {
    var top: CGFloat
    var bottom: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(top, bottom) }
        set { top = newValue.first; bottom = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let t = max(0, min(top, rect.width / 4, rect.height / 2))
        let b = max(0, min(bottom, (rect.width - 2 * t) / 2, rect.height - t))
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.minX + t, y: rect.minY + t), control: CGPoint(x: rect.minX + t, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + t, y: rect.maxY - b))
        p.addQuadCurve(to: CGPoint(x: rect.minX + t + b, y: rect.maxY), control: CGPoint(x: rect.minX + t, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - t - b, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - t, y: rect.maxY - b), control: CGPoint(x: rect.maxX - t, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - t, y: rect.minY + t))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.maxX - t, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

import AppKit

/// A soft light around the screen, shaped like the screen itself: round corners, and around the notch.
/// The pictures are drawn once and only fade, so showing them costs the app nothing.
final class EdgeGlow {
    enum Look { case off, me, quiet }

    private var panel: NSPanel?
    private let near = CALayer(), far = CALayer()
    private var pictures: [Look: (near: CGImage, far: CGImage)] = [:]
    private var drawnFor: (frame: CGRect, accent: NSColor)?
    private(set) var look = Look.off
    var color = NSColor.controlAccentColor

    /// Draws the pictures, which takes about half a second. Do it before they are needed.
    func prepare() {
        guard let screen = NSScreen.main, let accent = resolvedColor else { return }
        if let drawnFor, drawnFor == (screen.frame, accent) { return }
        let outline = Self.outline(of: screen)
        for (look, color, strength) in [(Look.me, accent, 1.0), (.quiet, NSColor(white: 0.78, alpha: 1), 0.5)] {
            pictures[look] = Self.draw(outline, size: screen.frame.size, scale: screen.backingScaleFactor, color: color, strength: strength)
        }
        drawnFor = (screen.frame, accent)
    }

    private var resolvedColor: NSColor? {
        var resolved: NSColor?
        NSApp.effectiveAppearance.performAsCurrentDrawingAppearance { resolved = color.usingColorSpace(.sRGB) }
        return resolved
    }

    func show(_ new: Look) {
        guard new != look else { return }
        let wasOff = look == .off
        look = new
        if wasOff { place() }
        guard let panel, let light = panel.contentView?.layer else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.6)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeInEaseOut))
        CATransaction.setCompletionBlock { [weak self] in
            MainActor.assumeIsolated { if self?.look == .off { panel.orderOut(nil) } }
        }
        if let pictures = pictures[new] {
            crossfade(near, to: pictures.near)
            crossfade(far, to: pictures.far)
        }
        fade(light, to: new == .off ? 0 : 1)
        CATransaction.commit()
    }

    private func place() {
        guard let screen = NSScreen.main else { return }
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.setFrame(screen.frame, display: false)
        prepare()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (layer, delay) in [(near, 0.0), (far, 0.5)] {
            layer.frame = CGRect(origin: .zero, size: screen.frame.size)
            layer.contents = nil
            layer.removeAllAnimations()
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { breathe(layer, after: delay) }
        }
        CATransaction.commit()
        panel.orderFrontRegardless()
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel.overlay()
        let view = NSView()
        view.wantsLayer = true
        view.layer?.opacity = 0
        view.layer?.addSublayer(far)
        view.layer?.addSublayer(near)
        panel.contentView = view
        return panel
    }

    /// The wide light follows the near one a moment later, so it moves like light and not like a lamp being dimmed.
    private func breathe(_ layer: CALayer, after delay: Double) {
        let breath = CABasicAnimation(keyPath: "opacity")
        breath.fromValue = 1
        breath.toValue = 0.7
        breath.duration = 1.4
        breath.beginTime = CACurrentMediaTime() + delay
        breath.autoreverses = true
        breath.repeatCount = .infinity
        breath.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        breath.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
        layer.add(breath, forKey: "breath")
    }

    private func crossfade(_ layer: CALayer, to image: CGImage) {
        let change = CABasicAnimation(keyPath: "contents")
        change.fromValue = layer.presentation()?.contents ?? layer.contents
        layer.contents = image
        if change.fromValue != nil { layer.add(change, forKey: "contents") }
    }

    private func fade(_ layer: CALayer, to opacity: Float) {
        let change = CABasicAnimation(keyPath: "opacity")
        change.fromValue = layer.presentation()?.opacity ?? layer.opacity
        layer.opacity = opacity
        layer.add(change, forKey: "opacity")
    }

    /// The visible part of the screen, from its bottom left corner.
    static func outline(of screen: NSScreen) -> CGPath {
        // macOS knows the exact shape but has no public way to ask, so be ready for no answer.
        let question = NSSelectorFromString("bezelPath")
        if screen.responds(to: question), let path = screen.perform(question)?.takeUnretainedValue() as? NSBezierPath, !path.isEmpty {
            var toOrigin = CGAffineTransform(translationX: -path.bounds.minX, y: -path.bounds.minY)
            if let moved = path.cgPath.copy(using: &toOrigin) { return moved }
        }
        // Screens with a notch have round corners at the top only.
        let size = screen.frame.size, radius: CGFloat = screen.safeAreaInsets.top > 0 ? 18 : 0
        let path = CGMutablePath()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: size.width, y: 0))
        path.addArc(tangent1End: CGPoint(x: size.width, y: size.height), tangent2End: CGPoint(x: 0, y: size.height), radius: radius)
        path.addArc(tangent1End: CGPoint(x: 0, y: size.height), tangent2End: .zero, radius: radius)
        path.closeSubpath()
        return path
    }

    /// Light that comes from just outside the outline: a faint rim, then three wider and weaker layers.
    static func draw(
        _ outline: CGPath, size: CGSize, scale: CGFloat, color: NSColor, strength: CGFloat
    ) -> (near: CGImage, far: CGImage)? {
        func picture(_ scale: CGFloat, _ lights: [(width: CGFloat, strength: CGFloat)], rim: CGFloat) -> CGImage? {
            guard let context = CGContext(
                data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                // 8 bits leave visible steps in light this faint.
                bitsPerComponent: 16, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.extendedSRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                    | CGBitmapInfo.byteOrder16Little.rawValue)
            else { return nil }
            context.scaleBy(x: scale, y: scale)
            context.addPath(outline)
            context.clip()
            if rim > 0 {
                context.addPath(outline)
                context.setStrokeColor(color.withAlphaComponent(rim * strength).cgColor)
                context.setLineWidth(2)  // Half of it is outside.
                context.strokePath()
            }
            // Only the shadow of the outside is drawn. The outside itself is far off the picture.
            let away = size.width * 3
            for light in lights {
                context.setShadow(
                    offset: CGSize(width: away * scale, height: 0), blur: light.width * scale,
                    color: color.withAlphaComponent(light.strength * strength).cgColor)
                context.addRect(CGRect(x: -away, y: 0, width: size.width, height: size.height).insetBy(dx: -400, dy: -400))
                context.addPath(outline, transform: CGAffineTransform(translationX: -away, y: 0))
                context.setFillColor(.black)
                context.fillPath(using: .evenOdd)
            }
            return context.makeImage()
        }
        guard let near = picture(scale, [(20, 0.5)], rim: 0.2), let far = picture(scale / 4, [(60, 0.4), (150, 0.25)], rim: 0)
        else { return nil }
        return (near, far)
    }
}

private extension CGContext {
    func addPath(_ path: CGPath, transform: CGAffineTransform) {
        var transform = transform
        if let moved = path.copy(using: &transform) { addPath(moved) }
    }
}

import Cocoa

/// Finds the notification banner under the mouse using the Accessibility API.
struct Banner {
    let element: AXUIElement
    let subrole: String
    let description: String?
    let stackingID: String?

    static func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
    }
    static func text(_ e: AXUIElement, _ a: String) -> String? {
        let v = get(e, a)
        return (v as? String) ?? (v as? NSAttributedString)?.string
    }
    static func frame(_ e: AXUIElement) -> CGRect? {
        guard let p = get(e, kAXPositionAttribute), let s = get(e, kAXSizeAttribute),
              CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
        var pt = CGPoint.zero, sz = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &pt); AXValueGetValue(s as! AXValue, .cgSize, &sz)
        return CGRect(origin: pt, size: sz)
    }
    static func parent(_ e: AXUIElement) -> AXUIElement? {
        guard let p = get(e, kAXParentAttribute), CFGetTypeID(p) == AXUIElementGetTypeID() else { return nil }
        return (p as! AXUIElement)
    }

    init?(_ e: AXUIElement) {
        guard let s = Banner.text(e, kAXSubroleAttribute), s.hasPrefix("AXNotificationCenter") else { return nil }
        element = e; subrole = s
        description = Banner.text(e, kAXDescriptionAttribute) ?? Banner.text(e, "AXAttributedDescription")
        stackingID = Banner.text(e, "AXStackingIdentifier")
    }

    /// Clicking a pile only fans it out, so piles keep their normal behavior.
    var isStack: Bool { subrole.hasSuffix("Stack") }

    /// Cheap check so ordinary clicks never touch the Accessibility API.
    static func notificationCenterPID(at p: CGPoint) -> pid_t? {
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first?.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }
        let hit = list.contains {
            guard ($0[kCGWindowOwnerPID as String] as? pid_t) == pid, ($0[kCGWindowLayer as String] as? Int ?? 0) > 0,
                  let b = $0[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b) else { return false }
            return r.contains(p)
        }
        return hit ? pid : nil
    }

    /// The banner whose body is under the point. nil for its close/options/reply buttons.
    static func at(_ p: CGPoint, pid: pid_t) -> Banner? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.2)
        let deadline = Date().addingTimeInterval(0.4)

        var hit: AXUIElement?
        if AXUIElementCopyElementAtPosition(app, Float(p.x), Float(p.y), &hit) == .success {
            var cur = hit, buttons: [AXUIElement] = []
            for _ in 0..<12 {
                guard let e = cur, Date() < deadline else { break }
                if let b = Banner(e) { return pressesControl(buttons, in: b) ? nil : b }
                let role = text(e, kAXRoleAttribute) ?? ""
                if ["AXButton", "AXMenuButton", "AXPopUpButton", "AXTextField", "AXTextArea"].contains(role) { buttons.append(e) }
                cur = parent(e)
            }
        }
        // Fallback when hit testing stops short of the banner: search by frame.
        var queue: [(AXUIElement, Int)] = [(app, 0)]
        while !queue.isEmpty, Date() < deadline {
            let (e, depth) = queue.removeFirst()
            if let b = Banner(e) {
                if frame(e)?.contains(p) == true { return pressesControl(controls(in: e, at: p, deadline: deadline), in: b) ? nil : b }
                continue
            }
            if depth < 9 { queue += (get(e, kAXChildrenAttribute) as? [AXUIElement] ?? []).map { ($0, depth + 1) } }
        }
        return nil
    }

    private static func controls(in e: AXUIElement, at p: CGPoint, deadline: Date) -> [AXUIElement] {
        var out: [AXUIElement] = [], queue = [(e, 0)]
        while !queue.isEmpty, Date() < deadline {
            let (x, d) = queue.removeFirst()
            if d > 0, text(x, kAXRoleAttribute) == "AXButton", frame(x)?.contains(p) == true { out.append(x) }
            if d < 4 { queue += (get(x, kAXChildrenAttribute) as? [AXUIElement] ?? []).map { ($0, d + 1) } }
        }
        return out
    }

    /// A button filling most of the banner is the banner body itself, not a control.
    private static func pressesControl(_ buttons: [AXUIElement], in b: Banner) -> Bool {
        guard let bf = frame(b.element) else { return !buttons.isEmpty }
        return buttons.contains { guard let f = frame($0) else { return true }; return f.width * f.height < bf.width * bf.height * 0.7 }
    }

    func dismiss() {
        var names: CFArray?
        AXUIElementCopyActionNames(element, &names)
        if let close = (names as? [String])?.first(where: { $0 == "Close" || $0.hasPrefix("Name:Close\n") }) {
            AXUIElementPerformAction(element, close as CFString)
        } else { debugLog("no close action: \((names as? [String]) ?? [])") }
    }
}

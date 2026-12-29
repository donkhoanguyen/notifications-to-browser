import Cocoa

/// Watches left clicks on its own thread. Only clicks on a matching banner are taken over;
/// everything else passes straight through.
final class ClickTap {
    var rules: () -> [Rule] = { [] }
    var onHit: (Rule, Banner) -> Void = { _, _ in }
    private var tap: CFMachPort?
    private var pending: (Rule, Banner, CGPoint)?

    func start() -> Bool {
        guard tap == nil else { return true }
        let mask: CGEventMask = [CGEventType.leftMouseDown, .leftMouseUp, .leftMouseDragged].reduce(0) { $0 | (1 << $1.rawValue) }
        let me = Unmanaged.passUnretained(self).toOpaque()
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, ctx in
                Unmanaged<ClickTap>.fromOpaque(ctx!).takeUnretainedValue().handle(type, event) ? nil : Unmanaged.passUnretained(event)
            }, userInfo: me) else { return false }
        tap = t
        let th = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
            CGEvent.tapEnable(tap: t, enable: true)
            CFRunLoopRun()
        }
        th.qualityOfService = .userInteractive
        th.start()
        return true
    }

    /// Returns true when the event should be swallowed.
    private func handle(_ type: CGEventType, _ e: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            pending = nil
            if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
            return false
        case .leftMouseDown:
            pending = nil
            let active = rules()
            let p = e.location
            guard !active.isEmpty, let pid = Banner.notificationCenterPID(at: p), let b = Banner.at(p, pid: pid) else { return false }
            let rule = Matcher.rule(description: b.description, stackingID: b.stackingID, in: active)
            debugLog("banner \(b.subrole) app=\(Matcher.appName(from: b.description) ?? "?") id=\(Matcher.bundleID(from: b.stackingID) ?? "?") match=\(rule?.apps.first ?? "no")")
            guard let rule, !b.isStack else { return false }
            pending = (rule, b, p)
            return true
        case .leftMouseDragged:
            return pending != nil
        case .leftMouseUp:
            guard let (rule, b, start) = pending else { return false }
            pending = nil
            if hypot(e.location.x - start.x, e.location.y - start.y) < 12 { onHit(rule, b) }
            return true
        default: return false
        }
    }
}

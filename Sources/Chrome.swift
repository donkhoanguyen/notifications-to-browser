import Cocoa

/// Talks to Chrome through its official AppleScript interface. Main thread only.
enum Chrome {
    static let bundleID = "com.google.Chrome"
    static var isRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty }

    private static func run(_ source: String) throws -> NSAppleEventDescriptor {
        var err: NSDictionary?
        guard let r = NSAppleScript(source: source)?.executeAndReturnError(&err) else {
            throw NSError(domain: "Chrome", code: err?[NSAppleScript.errorNumber] as? Int ?? -1,
                          userInfo: [NSLocalizedDescriptionKey: err?[NSAppleScript.errorMessage] as? String ?? "script failed"])
        }
        return r
    }

    private static func quote(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// The most recently used non-incognito window (Chrome lists windows front to back), or none.
    static func recentWindows() throws -> [Window] {
        guard isRunning else { return [] }
        let r = try run("""
        with timeout of 5 seconds
        tell application id "\(bundleID)"
          repeat with w in windows
            if mode of w is not "incognito" then
              return {(id of w) as text, (mode of w) as text, active tab index of w, id of tabs of w, URL of tabs of w}
            end if
          end repeat
        end tell
        return {}
        end timeout
        """)
        guard r.numberOfItems == 5, let ids = r.atIndex(4), let urls = r.atIndex(5) else { return [] }
        let tabs = (0..<ids.numberOfItems).map {
            Tab(id: ids.atIndex($0 + 1)?.stringValue ?? "", url: urls.atIndex($0 + 1)?.stringValue ?? "")
        }
        return [Window(id: r.atIndex(1)?.stringValue ?? "", mode: r.atIndex(2)?.stringValue ?? "",
                       activeIndex: Int(r.atIndex(3)?.int32Value ?? 1), tabs: tabs)]
    }

    static func perform(_ plan: Plan) throws {
        let body: String
        let window: String
        switch plan {
        case .newWindow(let url):
            openDirectly(url); return
        case .useTab(let w, let t, let nav):
            window = w
            body = """
              set n to 0
              repeat with i from 1 to count of tabs of w
                if ((id of tab i of w) as text) is \(quote(t)) then set n to i
              end repeat
              if n is 0 then error "tab closed"
              \(nav.map { "set URL of tab n of w to \(quote($0))" } ?? "")
              set active tab index of w to n
            """
        case .newTab(let w, let url):
            window = w
            body = "make new tab at end of tabs of w with properties {URL:\(quote(url))}"
        }
        _ = try run("""
        with timeout of 5 seconds
        tell application id "\(bundleID)"
          set w to missing value
          repeat with x in windows
            if ((id of x) as text) is \(quote(window)) then
              set w to contents of x
              exit repeat
            end if
          end repeat
          if w is missing value then error "window closed"
          \(body)
          if minimized of w then set minimized of w to false
          set index of w to 1
          activate
        end tell
        end timeout
        """)
    }

    /// Hands the link to Chrome like any clicked link. Needs no Automation permission.
    static func openDirectly(_ url: String) {
        guard let u = URL(string: url) else { return }
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { NSWorkspace.shared.open(u); return }
        NSWorkspace.shared.open([u], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    static func go(_ rule: Rule) {
        do { try perform(Planner.plan(rule: rule, windows: recentWindows())) }
        catch { debugLog("chrome error: \(error.localizedDescription)"); openDirectly(rule.url) }
    }
}

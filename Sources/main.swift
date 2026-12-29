import Cocoa
import ServiceManagement

/// Off unless NTB_DEBUG names a file. Never includes message text.
func debugLog(_ s: String) {
    guard let path = ProcessInfo.processInfo.environment["NTB_DEBUG"], let d = (s + "\n").data(using: .utf8) else { return }
    if !FileManager.default.fileExists(atPath: path) { FileManager.default.createFile(atPath: path, contents: nil) }
    if let h = FileHandle(forWritingAtPath: path) { h.seekToEndOfFile(); h.write(d); try? h.close() }
}

/// Brings a Mac app to the front, launching it if needed.
func openApp(_ bundleID: String) {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { debugLog("app not installed: \(bundleID)"); return }
    let options = NSWorkspace.OpenConfiguration()
    options.activates = true
    NSWorkspace.shared.openApplication(at: url, configuration: options) { _, error in
        debugLog(error.map { "app error: \($0.localizedDescription)" } ?? "opened \(bundleID)")
    }
}

final class Store {
    private static let support = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
    static let file = support.appendingPathComponent("Notifications to Browser/rules.json")
    /// Where versions before 1.2 kept the rules.
    private static let oldFile = support.appendingPathComponent("NotiJump/rules.json")
    private let lock = NSLock()
    private var config = Config.defaults
    private var on = true
    var enabled: Bool { get { lock.withLock { on } } set { lock.withLock { on = newValue } } }
    var activeRules: [Rule] { lock.withLock { on ? config.rules : [] } }

    /// Returns an error message if the file is broken; the previous rules stay in effect.
    func load() -> String? {
        do {
            try Config.copyRules(from: Self.oldFile, to: Self.file)
            if !FileManager.default.fileExists(atPath: Self.file.path) {
                try FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
                let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
                try enc.encode(Config.defaults).write(to: Self.file)
            }
            let c = try JSONDecoder().decode(Config.self, from: Data(contentsOf: Self.file))
            guard c.isValid else { return "Every rule needs an app, or a url starting with http:// or https://" }
            lock.withLock { config = c }
            return nil
        } catch { return "rules.json could not be read: \(error.localizedDescription)" }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let store = Store(), tap = ClickTap()
    var item: NSStatusItem!, running = false, problem: String?

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "bell.and.waves.left.and.right", accessibilityDescription: "Notifications to Browser")
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        UserDefaults.standard.register(defaults: ["showInDock": true])
        NSApp.mainMenu = appMenu()
        applyDockSetting()
        problem = store.load()
        tap.rules = { [store] in store.activeRules }
        tap.onHit = { rule, banner in
            DispatchQueue.main.async { rule.app.map(openApp) ?? Chrome.go(rule) }
            DispatchQueue.global().async { banner.dismiss() }
        }
        AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        startWhenAllowed()
    }

    func startWhenAllowed() {
        if AXIsProcessTrusted(), tap.start() {
            running = true; debugLog("watching")
            // Ask for Chrome control now, not in the middle of the first click.
            _ = try? Chrome.recentWindows()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.startWhenAllowed() }
    }

    // MARK: Dock

    private var showInDock: Bool { UserDefaults.standard.bool(forKey: "showInDock") }
    private func applyDockSetting() { NSApp.setActivationPolicy(showInDock ? .regular : .accessory) }
    @objc func toggleDock() { UserDefaults.standard.set(!showInDock, forKey: "showInDock"); applyDockSetting() }

    /// Clicking the Dock icon opens the menu at the pointer, since there is no window to show.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            debugLog("dock menu")
            let m = NSMenu(); self.menuNeedsUpdate(m)
            m.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        }
        return false
    }

    /// Right-clicking the Dock icon. macOS adds Quit itself.
    func applicationDockMenu(_ app: NSApplication) -> NSMenu? {
        let m = NSMenu(); fill(m); return m
    }

    private func appMenu() -> NSMenu {
        let bar = NSMenu(), slot = NSMenuItem(), m = NSMenu(title: "Notifications to Browser")
        m.delegate = self; slot.submenu = m; bar.addItem(slot)
        return bar
    }

    func menuNeedsUpdate(_ m: NSMenu) {
        fill(m)
        m.addItem(.separator())
        m.addItem(NSMenuItem(title: "Quit Notifications to Browser", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func fill(_ m: NSMenu) {
        m.removeAllItems()
        func add(_ t: String, _ a: Selector?, on: Bool = false) {
            let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; i.state = on ? .on : .off; m.addItem(i)
        }
        if let p = problem { add("⚠️ " + p, nil) }
        if !running {
            add("Not allowed yet: open Privacy & Security…", #selector(openPrivacy))
            add("then System & App Protection Override > + > Notifications to Browser", nil)
        }
        add("Redirect iPhone notifications", #selector(toggle), on: store.enabled)
        add("Start at login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add("Show in Dock", #selector(toggleDock), on: showInDock)
        m.addItem(.separator())
        add("Edit apps and websites…", #selector(edit))
        add("Reload after editing", #selector(reload))
    }

    @objc func openPrivacy() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy")!) }
    @objc func toggle() { store.enabled.toggle() }
    @objc func toggleLogin() {
        do { try SMAppService.mainApp.status == .enabled ? SMAppService.mainApp.unregister() : SMAppService.mainApp.register() }
        catch { problem = "Start at login failed: \(error.localizedDescription)" }
    }
    @objc func edit() { NSWorkspace.shared.open([Store.file], withApplicationAt: URL(fileURLWithPath: "/System/Applications/TextEdit.app"), configuration: NSWorkspace.OpenConfiguration()) }
    @objc func reload() { problem = store.load() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

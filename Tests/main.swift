import Foundation
var failed = 0, count = 0
func check(_ ok: Bool, _ name: String) { count += 1; if !ok { failed += 1; print("FAIL:", name) } }

let rules = Config.defaults.rules
func rule(_ n: String) -> Rule { rules.first { $0.apps.contains(n) }! }
func tab(_ id: String, _ u: String) -> Tab { Tab(id: id, url: u) }
func win(_ id: String, _ tabs: [Tab], active: Int = 1, mode: String = "normal") -> Window {
    Window(id: id, mode: mode, activeIndex: active, tabs: tabs)
}
let ig = rule("Instagram"), fb = rule("Facebook"), ms = rule("Messenger"), gm = rule("Gmail")

// Which app a banner belongs to
check(Matcher.rule(description: "Instagram, bob, hey, you up?", stackingID: nil, in: rules)?.url == ig.url, "matches by leading app name")
check(Matcher.rule(description: "INSTAGRAM, bob", stackingID: nil, in: rules)?.url == ig.url, "name match ignores case")
check(Matcher.rule(description: "Messages, Instagram, code 123", stackingID: nil, in: rules) == nil, "app name in the message text does not match")
check(Matcher.rule(description: "Instagrammer, hi", stackingID: nil, in: rules) == nil, "no prefix match")
check(Matcher.rule(description: "whatever", stackingID: "bundleIdentifier=com.burbn.instagram,threadIdentifier=x", in: rules)?.url == ig.url, "matches by bundle id")
check(Matcher.rule(description: "Instagram, bob", stackingID: "bundleIdentifier=com.google.Chrome.framework.AlertNotificationService,threadIdentifier=", in: rules) == nil, "Chrome's own web notifications left alone")
check(Matcher.rule(description: nil, stackingID: nil, in: rules) == nil, "nothing readable, no match")

// Where to go
check(Planner.plan(rule: ig, windows: []) == .newWindow(url: ig.url), "no windows")
let recent = win("1", [tab("a", "https://x.com/"), tab("b", "https://www.instagram.com/")])
let older = win("2", [tab("c", "https://www.instagram.com/direct/inbox/")])
check(Planner.plan(rule: ig, windows: [recent, older]) == .useTab(window: "1", tab: "b", navigateTo: ig.url), "reuses tab in most recent window even if older window has a better one")
check(Planner.plan(rule: ig, windows: [win("1", [tab("a", "https://x.com/")]), older]) == .newTab(window: "1", url: ig.url), "never jumps to an older window")
check(Planner.plan(rule: ig, windows: [win("1", [tab("a", "https://www.instagram.com/direct/t/123/")])]) == .useTab(window: "1", tab: "a", navigateTo: nil), "already in DMs, do not reload")
check(Planner.plan(rule: gm, windows: [win("1", [tab("a", "https://mail.google.com/mail/u/1/#inbox?compose=new")])]) == .useTab(window: "1", tab: "a", navigateTo: nil), "Gmail never navigated, drafts safe")
let recentX = win("1", [tab("a", "https://x.com/")])
let two = win("1", [tab("f", "https://www.facebook.com/"), tab("m", "https://www.facebook.com/messages/t/9")])
check(Planner.plan(rule: ms, windows: [two]) == .useTab(window: "1", tab: "f", navigateTo: nil), "Messenger just shows an open Facebook tab")
check(Planner.plan(rule: ms, windows: [recentX]) == .newTab(window: "1", url: "https://www.facebook.com/"), "Messenger opens plain Facebook when none is open")
check(Planner.plan(rule: fb, windows: [two]) == .useTab(window: "1", tab: "f", navigateTo: fb.url), "Facebook does not take over a chat tab")
check(Planner.plan(rule: fb, windows: [win("1", [tab("m", "https://www.facebook.com/messages/t/9")])]) == .newTab(window: "1", url: fb.url), "only a chat tab: open a new one")
check(Planner.plan(rule: ig, windows: [win("1", [tab("a", "https://www.instagram.com/"), tab("b", "https://www.instagram.com/")], active: 2)]) == .useTab(window: "1", tab: "b", navigateTo: ig.url), "prefers the tab on screen")
check(Planner.plan(rule: ig, windows: [win("i", [tab("z", "https://www.instagram.com/")], mode: "incognito"), recent]) == .useTab(window: "1", tab: "b", navigateTo: ig.url), "skips incognito")
check(Planner.plan(rule: ig, windows: [win("1", [tab("a", "https://evil.com/?u=https://www.instagram.com/"), tab("b", "https://www.instagram.com.evil.com/")])]) == .newTab(window: "1", url: ig.url), "host must match exactly")
check(Planner.plan(rule: ig, windows: [win("1", [tab("a", "https://www.instagram.com/directory/")])]) == .useTab(window: "1", tab: "a", navigateTo: ig.url), "path match is on whole segments")

// Config
check(Matcher.rule(description: "Claude, done, reply", stackingID: nil, in: rules)?.url == "https://claude.ai/", "Claude is built in")
check(Set(rules.flatMap(\.apps)).count == rules.flatMap(\.apps).count, "no app is listed twice")
let rt = try! JSONDecoder().decode(Config.self, from: JSONEncoder().encode(Config.defaults))
check(rt.rules.count == rules.count, "config round trips")
check(!Config(rules: [Rule(apps: ["x"], bundleIDs: [], url: "file:///etc/passwd", hosts: [], stayOn: [], avoid: [])]).isValid, "only web links allowed")
check(Config.defaults.isValid, "defaults valid")
// Opening a Mac app instead of a website
let appRules = [Rule(apps: ["Notes"], app: "com.apple.Notes")]
check(Matcher.rule(description: "Notes, title, body", stackingID: nil, in: appRules)?.app == "com.apple.Notes", "a rule can open a Mac app")
check(Matcher.rule(description: "Notes (Beta), hi", stackingID: nil, in: appRules) == nil, "a similar name is left alone")
check(rules.allSatisfy { $0.app == nil }, "built in apps open websites")
let short = try! JSONDecoder().decode(Config.self, from: Data(#"{"rules":[{"apps":["Z"],"app":"com.z"},{"apps":["W"],"url":"https://w.com/"}]}"#.utf8))
check(short.isValid && short.rules[0].app == "com.z" && short.rules[1].hosts == [], "unused fields can be left out")
check(!Config(rules: [Rule(apps: ["x"])]).isValid, "a rule needs a website or an app")
check(!Config(rules: [Rule(apps: ["x"], app: "")]).isValid, "empty app is not valid")
// Rules carry over from the old folder
let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let old = tmp.appendingPathComponent("old/rules.json"), new = tmp.appendingPathComponent("new/rules.json")
try! Config.copyRules(from: old, to: new)
check(!FileManager.default.fileExists(atPath: new.path), "nothing to carry over")
try! FileManager.default.createDirectory(at: old.deletingLastPathComponent(), withIntermediateDirectories: true)
try! Data("mine".utf8).write(to: old)
try! Config.copyRules(from: old, to: new)
check((try? String(contentsOf: new, encoding: .utf8)) == "mine", "old rules are carried over")
try! Data("newer".utf8).write(to: new)
try! Config.copyRules(from: old, to: new)
check((try? String(contentsOf: new, encoding: .utf8)) == "newer", "existing rules are never replaced")
try? FileManager.default.removeItem(at: tmp)
print("\(count - failed)/\(count) passed"); exit(failed == 0 ? 0 : 1)

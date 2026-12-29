import Foundation

/// One "this app's notifications go to this website" entry. Edited by the user in rules.json.
struct Rule: Codable, Equatable {
    var apps: [String]        // app names as shown on the banner
    var bundleIDs: [String]   // iPhone app ids, used when macOS exposes them
    var url: String           // page to open
    var hosts: [String]       // an open tab on one of these hosts gets reused
    var stayOn: [String]      // if the tab's path is under one of these, just show it, don't reload
    var avoid: [String]       // never reuse tabs whose path is under one of these
    var app: String?          // bundle id of a Mac app to open instead of a website

    init(apps: [String], bundleIDs: [String] = [], url: String = "", hosts: [String] = [],
         stayOn: [String] = [], avoid: [String] = [], app: String? = nil) {
        (self.apps, self.bundleIDs, self.url, self.hosts) = (apps, bundleIDs, url, hosts)
        (self.stayOn, self.avoid, self.app) = (stayOn, avoid, app)
    }

    /// Everything except `apps` can be left out of rules.json.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func list(_ k: CodingKeys) throws -> [String] { try c.decodeIfPresent([String].self, forKey: k) ?? [] }
        self.init(apps: try c.decode([String].self, forKey: .apps), bundleIDs: try list(.bundleIDs),
                  url: try c.decodeIfPresent(String.self, forKey: .url) ?? "", hosts: try list(.hosts),
                  stayOn: try list(.stayOn), avoid: try list(.avoid),
                  app: try c.decodeIfPresent(String.self, forKey: .app))
    }
}

struct Config: Codable {
    var rules: [Rule]

    var isValid: Bool {
        rules.allSatisfy { r in
            if let app = r.app { return !app.isEmpty }
            guard let u = URL(string: r.url), let s = u.scheme?.lowercased() else { return false }
            return (s == "https" || s == "http") && u.host != nil
        }
    }

    /// Carries rules over from an older location. Leaves the old file, and never replaces existing rules.
    static func copyRules(from old: URL, to new: URL) throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: old.path), !fm.fileExists(atPath: new.path) else { return }
        try fm.createDirectory(at: new.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fm.copyItem(at: old, to: new)
    }

    static let defaults = Config(rules: [
        Rule(apps: ["Instagram"], bundleIDs: ["com.burbn.instagram"],
             url: "https://www.instagram.com/direct/inbox/", hosts: ["www.instagram.com", "instagram.com"],
             stayOn: ["/direct"], avoid: []),
        Rule(apps: ["Facebook"], bundleIDs: ["com.facebook.Facebook"],
             url: "https://www.facebook.com/notifications", hosts: ["www.facebook.com", "facebook.com"],
             stayOn: ["/notifications"], avoid: ["/messages"]),
        Rule(apps: ["Messenger"], bundleIDs: ["com.facebook.Messenger"],
             url: "https://www.facebook.com/", hosts: ["www.facebook.com", "facebook.com"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["Gmail"], bundleIDs: ["com.google.Gmail"],
             url: "https://mail.google.com/mail/", hosts: ["mail.google.com"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["Outlook", "Microsoft Outlook"], bundleIDs: ["com.microsoft.Office.Outlook"],
             url: "https://outlook.office.com/mail/", hosts: ["outlook.office.com", "outlook.office365.com", "outlook.cloud.microsoft", "outlook.live.com"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["Claude"], bundleIDs: [],
             url: "https://claude.ai/", hosts: ["claude.ai"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["ChatGPT"], bundleIDs: [],
             url: "https://chatgpt.com/", hosts: ["chatgpt.com", "chat.openai.com"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["Gemini", "Google Gemini"], bundleIDs: [],
             url: "https://gemini.google.com/app", hosts: ["gemini.google.com"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["Grok"], bundleIDs: [],
             url: "https://grok.com/", hosts: ["grok.com"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["Perplexity"], bundleIDs: [],
             url: "https://www.perplexity.ai/", hosts: ["www.perplexity.ai"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["YouTube"], bundleIDs: [],
             url: "https://www.youtube.com/", hosts: ["www.youtube.com"],
             stayOn: ["/"], avoid: []),
        Rule(apps: ["X", "Twitter"], bundleIDs: [],
             url: "https://x.com/notifications", hosts: ["x.com", "twitter.com"],
             stayOn: ["/notifications", "/messages", "/i/chat"], avoid: []),
        Rule(apps: ["LinkedIn"], bundleIDs: [],
             url: "https://www.linkedin.com/notifications/", hosts: ["www.linkedin.com"],
             stayOn: ["/notifications", "/messaging"], avoid: []),
        Rule(apps: ["Reddit"], bundleIDs: [],
             url: "https://www.reddit.com/notifications", hosts: ["www.reddit.com"],
             stayOn: ["/notifications", "/chat"], avoid: []),
        Rule(apps: ["Discord"], bundleIDs: [],
             url: "https://discord.com/channels/@me", hosts: ["discord.com"],
             stayOn: ["/channels"], avoid: []),
        Rule(apps: ["Jobright", "Jobright - AI Job Search"], bundleIDs: ["ai.jobright.orion"],
             url: "https://jobright.ai/jobs/recommend", hosts: ["jobright.ai", "www.jobright.ai"],
             stayOn: ["/"], avoid: []),
    ])
}

enum Matcher {
    static func bundleID(from stackingID: String?) -> String? {
        guard let s = stackingID, let r = s.range(of: "bundleIdentifier=") else { return nil }
        return String(s[r.upperBound...].prefix { $0 != "," && $0 != ";" })
    }

    /// Only the first part of the banner's description (the app name) is ever looked at.
    static func appName(from description: String?) -> String? {
        guard let first = description?.split(separator: ",", maxSplits: 1).first else { return nil }
        let name = first.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    static func rule(description: String?, stackingID: String?, in rules: [Rule]) -> Rule? {
        if let id = bundleID(from: stackingID)?.lowercased() {
            if id.hasPrefix("com.google.chrome") { return nil }
            if let r = rules.first(where: { $0.bundleIDs.contains { $0.lowercased() == id } }) { return r }
        }
        guard let name = appName(from: description)?.lowercased() else { return nil }
        return rules.first { $0.apps.contains { $0.lowercased() == name } }
    }
}

struct Tab: Equatable { var id: String; var url: String }
struct Window: Equatable { var id: String; var mode: String; var activeIndex: Int; var tabs: [Tab] }

enum Plan: Equatable {
    case useTab(window: String, tab: String, navigateTo: String?)
    case newTab(window: String, url: String)
    case newWindow(url: String)
}

enum Planner {
    private static func path(_ path: String, isUnder prefix: String) -> Bool {
        let p = prefix.hasSuffix("/") ? String(prefix.dropLast()) : prefix
        return p.isEmpty || path == p || path.hasPrefix(p + "/")
    }

    /// `windows` must be ordered most recently used first.
    static func plan(rule: Rule, windows: [Window]) -> Plan {
        guard let w = windows.first(where: { $0.mode != "incognito" }) else { return .newWindow(url: rule.url) }
        var best: (score: Int, plan: Plan)?
        for (i, t) in w.tabs.enumerated() {
            guard let c = URLComponents(string: t.url), let host = c.host?.lowercased(), rule.hosts.contains(host) else { continue }
            let p = c.path.isEmpty ? "/" : c.path
            if rule.avoid.contains(where: { path(p, isUnder: $0) }) { continue }
            let stay = rule.stayOn.contains { path(p, isUnder: $0) }
            let score = (stay ? 2 : 0) + (i + 1 == w.activeIndex ? 1 : 0)
            if best == nil || score > best!.score {
                best = (score, .useTab(window: w.id, tab: t.id, navigateTo: stay ? nil : rule.url))
            }
        }
        return best?.plan ?? .newTab(window: w.id, url: rule.url)
    }
}

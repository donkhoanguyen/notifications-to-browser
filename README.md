<img src="Icon/icon.svg" width="128" alt="Logo: a jumping bell that is also a frog">

# Notifications to Browser

Open iPhone notifications in your browser instead of going through iPhone Mirroring.

**The problem:** your Mac can show notifications from your iPhone. But when you click one, your Mac opens iPhone Mirroring, which shows your phone's screen in a window and has you use the phone app from there. If you normally use the website, that gets annoying.

**What this does:** you click the notification and the website opens in Chrome. If you already have it open in a tab, you go to that tab. If you don't, it opens a new one.

It's a small Mac app that sits in the menu bar and Dock. If you know a better way to solve this, or it doesn't work for you, please open an issue.

## Supported versions

| macOS | Status |
|---|---|
| 27.3 | Developed and tested here (27.3.1) |
| 27.0 to 27.2 | Should work, not tested |
| 26 Tahoe | Should work, not tested |
| 15 Sequoia | Should work, not tested |
| 14 and earlier | No use: these can't show iPhone notifications |

The iPhone needs iOS 18 or later, with iPhone Mirroring set up so its notifications reach the Mac. If you try an untested version, please open an issue saying how it went.

## How it behaves

- Only the Chrome window you used most recently is searched (incognito is skipped).
- If the site is already open there, that tab is shown. If not, it opens in a new tab in that window.
- Only apps on the list are redirected. Everything else behaves as usual.
- Click the Dock icon or the menu bar bell for the menu. Untick Show in Dock to keep only the bell.

Built in: Instagram, Facebook, Messenger, Gmail, Outlook, Claude, ChatGPT, Gemini, Grok, Perplexity, YouTube, X, LinkedIn, Reddit, Discord, Jobright.

## Install

Needs an Apple silicon Mac, Google Chrome, and the Xcode Command Line Tools. It has worked with real iPhone notifications from Claude and Instagram. The other built-in apps haven't been tested yet.

```sh
git clone https://github.com/donkhoanguyen/notifications-to-browser.git
cd notifications-to-browser
./build.sh
mkdir -p ~/Applications
ditto "build/Notifications to Browser.app" ~/Applications/"Notifications to Browser.app"
open ~/Applications/"Notifications to Browser.app"
```

Then allow it in System Settings > Privacy & Security:

- macOS 27.3: System & App Protection Override > + > Notifications to Browser > Override System Protections
- macOS 27.0 to 27.2: Device Control and Data Access
- macOS 15 and 26: Accessibility

Also allow it to control Google Chrome when asked. Without that it can still open sites, but can't find your open tabs.

The build is ad hoc signed, so macOS treats every rebuild as a new app. Remove the old entry and allow it again each time. Until you do, clicks still go to iPhone Mirroring and the menu says "Not allowed yet".

## Privacy

The permission is broad: macOS lets an app that has it control your Mac and see what you type. This app uses it to see left clicks and to read the app name on the notification you clicked. It has no network code, stores no history, and does not log unless you turn on debugging.

## Rules

Menu bar icon > Edit apps and websites, then Reload after editing. The file is `~/Library/Application Support/Notifications to Browser/rules.json`. No rebuild needed.

| Field | Meaning |
|---|---|
| `apps` | App name as shown on the notification |
| `bundleIDs` | iPhone app IDs, used only if macOS exposes them |
| `url` | Page to open |
| `hosts` | Open tabs on these hosts are reused |
| `stayOn` | On these paths the tab is shown without reloading |
| `avoid` | Tabs on these paths are never reused |
| `app` | Bundle ID of a Mac app to open instead of a website |

Only `apps` plus either `url` or `app` is required.

## Limits

- It opens the site, not the exact message.
- Matching is by app name, so a Mac app with the same name is redirected too.
- Clicking a stacked group still just expands it.
- If an iPhone app is also installed on the Mac, macOS shows only the Mac app's notifications, so there is no iPhone one to redirect.

## Changing the logo

Edit `Icon/icon.svg`, then:

```sh
mkdir -p build && swiftc Icon/render.swift -o build/render
build/render Icon/icon.svg build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o Icon/AppIcon.icns
```

## Debugging

`open --env NTB_DEBUG=/path/log.txt ~/Applications/"Notifications to Browser.app"` logs app names and decisions, never message text.

## License

[MIT](LICENSE). Not affiliated with Apple, Google, or any app listed here.

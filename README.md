<img src="Icon/icon.svg" width="128" alt="NotiJump logo: a jumping bell that is also a frog">

# NotiJump

Links your iPhone notifications to your Mac. Click an iPhone notification on your Mac and the website opens in Chrome (or a Mac app opens) instead of iPhone Mirroring. It's a small app that lives in the menu bar and Dock.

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

Needs an Apple silicon Mac, Google Chrome, and the Xcode Command Line Tools. The redirect has been confirmed with real iPhone notifications from Claude, and not yet with the other built-in apps.

```sh
./build.sh
mkdir -p ~/Applications && ditto build/NotiJump.app ~/Applications/NotiJump.app
open ~/Applications/NotiJump.app
```

Then allow it in System Settings > Privacy & Security:

- macOS 27.3: System & App Protection Override > + > NotiJump > Override System Protections
- macOS 27.0 to 27.2: Device Control and Data Access
- macOS 15 and 26: Accessibility

Also allow it to control Google Chrome when asked. Without that it can still open sites, but can't find your open tabs.

The build is ad hoc signed, so after rebuilding you need to remove the old entry and allow it again.

## Privacy

The permission is broad: macOS lets an app that has it control your Mac and see what you type. NotiJump uses it to see left clicks and to read the app name on the notification you clicked. It has no network code, stores no history, and does not log unless you turn on debugging.

## Rules

Menu bar icon > Edit apps and websites, then Reload after editing. The file is `~/Library/Application Support/NotiJump/rules.json`. No rebuild needed.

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
build/render Icon/icon.svg build/NotiJump.iconset
iconutil -c icns build/NotiJump.iconset -o Icon/NotiJump.icns
```

## Debugging

`open --env NOTIJUMP_DEBUG=/path/log.txt ~/Applications/NotiJump.app` logs app names and decisions, never message text.

## License

[MIT](LICENSE). Not affiliated with Apple, Google, or any app listed here.

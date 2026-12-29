# NotiJump

A small macOS menu bar app. Click an iPhone notification on your Mac and the website opens in Chrome instead of iPhone Mirroring.

- Only the Chrome window you used most recently is searched (incognito is skipped).
- If the site is already open there, that tab is shown. If not, it opens in a new tab in that window.
- Only apps on the list are redirected. Everything else behaves as usual.

Built in: Instagram, Facebook, Messenger, Gmail, Outlook, Claude, ChatGPT, Gemini, Grok, Perplexity, YouTube, X, LinkedIn, Reddit, Discord.

## Install

Needs an Apple silicon Mac, Google Chrome, and the Xcode Command Line Tools. Developed on macOS 27.3; the redirect has been confirmed there with real notifications from Claude, and not yet with the other apps.

```sh
./build.sh
mkdir -p ~/Applications && ditto build/NotiJump.app ~/Applications/NotiJump.app
open ~/Applications/NotiJump.app
```

Then allow it in System Settings > Privacy & Security:

- macOS 27.3: System & App Protection Override > + > NotiJump > Override System Protections
- macOS 26 and earlier: Accessibility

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

## Limits

- It opens the site, not the exact message.
- Matching is by app name, so a Mac app with the same name is redirected too.
- Clicking a stacked group still just expands it.

## Debugging

`open --env NOTIJUMP_DEBUG=/path/log.txt ~/Applications/NotiJump.app` logs app names and decisions, never message text.

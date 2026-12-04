<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="Safari Router icon">
</p>

# Safari Router

A macOS app that acts as the default browser and opens each link in the Safari
profile your rules assign to it. Links that match no rule go to a fallback
profile, and private browsing is a destination like any other.

It has no window and no Dock icon: it only reacts to links clicked in other
apps. Links clicked inside Safari do not go through it.

## Rules

Rules live in `~/.config/safari-router/rules.json` and are read on every link,
so changes apply without restarting anything.

```json
{
  "fallback": "Personal",
  "pickerModifier": "option",
  "rules": [
    { "match": "*.example.com", "target": "Work" },
    { "match": "github.com/my-org/*", "target": "Work" },
    { "match": "*.mybank.com", "target": "private" }
  ]
}
```

- `fallback`: the profile for links that match no rule, and for local files
  (`file://`), which have no host to match.
- `rules`: evaluated in order; the first match wins.
- `target`: a profile name as shown in Safari, or `private`.
- `pickerModifier`: the key that brings up the picker (`option`, `shift`,
  `control`, `command` or `function`). Defaults to `option`.

How `match` works:

- It is case-insensitive and must match the whole string.
- `*` stands for any run of characters, `/` included.
- Without a `/`, it is compared with the host: `github.com` matches any path
  on `github.com`, but not `gist.github.com`.
- With a `/`, it is compared with host and path, leaving out the scheme, port,
  query and fragment: `github.com/foo` does not match `github.com/foo/bar`;
  use `github.com/foo/*` for that.
- A pattern starting with `*.` also matches the bare domain: `*.example.com`
  matches `example.com`.

## Picker

Hold the `pickerModifier` key while clicking a link and a small list appears
next to the pointer with every profile plus the private window. Choose with the
number key, with the arrow keys and Return, or with a click; Esc or a click
elsewhere cancels.

## When something goes wrong

A link is never lost: it opens in Safari as is and a notification says why
(unknown profile, invalid rules, missing permission). Every decision is logged
to `~/Library/Logs/SafariRouter.log`.

## Install

With Homebrew:

```bash
brew install --cask bglezseoane/tap/safari-router
```

Safari Router is not notarized by Apple, so macOS blocks its first launch. To
allow it, either open System Settings > Privacy & Security and click "Open
Anyway" after trying to launch it, or run:

```bash
xattr -dr com.apple.quarantine "/Applications/Safari Router.app"
```

Or from source, which needs only the Xcode Command Line Tools:

```bash
scripts/build_app.sh --install
```

Then open Safari Router from Applications. Its window shows the current status
and offers the three setup steps:

1. Set it as the default browser.
2. Grant it Accessibility access. On the first link, macOS also asks for
   permission to control Safari and System Events.
3. Create an example rules file.

Opening the app again brings that window back; it is also where you quit the
app.

The app is ad-hoc signed and the signature changes on every build, so after
updating or reinstalling you have to remove Safari Router from the
Accessibility list and add it again.

## How it works

Safari has no API for profiles. The app uses Accessibility to click the File
menu items that open a window for a profile or a private window, and loads the
URL through AppleScript. If a window of that profile is already open, it adds a
tab there instead: Safari prefixes its window titles with the profile name, and
windows without one are private.

Menu items are found by position rather than by title, so it works in any
system language. Profile names are obtained by removing from the menu titles
the wording they all share; if every profile started or ended with the same
word, that word would be lost.

## Development

```bash
scripts/test.sh                  # unit tests
swift scripts/make_icon.swift    # regenerate Resources/AppIcon.icns and .png
swift run SafariRouter --profiles
swift run SafariRouter --open https://example.com Personal
```

Tests run through `scripts/test.sh` because plain `swift test` builds them but
does not run them without Xcode.

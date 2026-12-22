![anglais fixing an email](docs/images/hero.png)

# anglais

A small menu bar app for macOS that fixes, rewrites and translates text wherever you write. Select some text, or just stop typing, and click the icon.

It is native Swift with no dependencies, and uses your own OpenAI API key.

## What it does

![Fix, Rewrite and Translate](docs/images/modes.png)

- **Fix** underlines mistakes in red and possible improvements in yellow, each with a short reason. Accept them one by one or all at once.
- **Rewrite** gives you a clearer version of the whole text.
- **Translate** detects the language and translates into the one you pick.

Accepting a correction changes only the words that need it, so bold text, links and mentions around them stay as they were.

### Underline as you type

![Corrections underlined in the message being typed](docs/images/typing.png)

Turn on **Underline as I type** to see corrections right in the field you are writing in. Click an underlined word to fix just that word. This is off by default, because it sends text without a click.

### Text you can't edit

Received messages, web pages and PDFs are treated as read-only: you see the suggestions and can copy the result. So are terminals, where pasting could run a command.

### Turning it off

Right-click the icon next to your text, or Option-click it, to turn anglais off for 30 minutes, in this app for 30 minutes, or in this app for good. The menu bar icon has the same options and turns it back on. The settings list the apps you turned off for good.

While it is off, nothing shows up and nothing is read. Terminals never get suggestions while you type, and neither do the most common code editors.

## Download

Get `anglais-<version>.dmg` from the Releases page. It is signed and notarized, and runs on macOS 14 or later, on Apple silicon and Intel. Open it, drag anglais to Applications, then follow steps 1 and 2 below.

You need your own [OpenAI API key](https://platform.openai.com/api-keys), with credit on the account.

## Build from source

You need macOS 14 or later and Xcode 27. Older versions of Xcode are not tested.

```sh
git clone <this repository>
cd anglais
scripts/build.sh --install
```

This builds the app, puts it in `/Applications` and opens it. Then, whether you built it or downloaded it:

1. In the settings window, click **Allow** and turn on anglais under Accessibility. It needs this to read and replace text in other apps.
2. Paste your OpenAI key.

The script signs with your Developer ID or Apple Development certificate if you have one. Without a certificate the app still works, but macOS asks for the Accessibility permission again after every build.

You can also save the key from the command line. It is read from standard input, so it stays out of your shell history:

```sh
pbpaste | /Applications/Anglais.app/Contents/MacOS/Anglais --set-key
```

### Releasing

Pushing a tag like `v0.1.3` makes GitHub build, sign, notarize and publish the disk image. The certificate and the App Store Connect key it needs are repository secrets; their names are at the top of `.github/workflows/release.yml`.

To make the same signed disk image on your own Mac, run `scripts/dmg.sh`. It needs [uv](https://docs.astral.sh/uv) and a Developer ID certificate, and can notarize too; the options are at the top of the script.

## Settings

![Settings in light and dark mode](docs/images/settings.png)

The interface and the explanations are available in English, Portuguese, Spanish, French, German and Italian.

## Privacy

- Text goes only to the OpenAI API, with `store` set to `false`. There is no other server and no analytics.
- Nothing is sent until you choose Fix, Rewrite or Translate, unless **Underline as I type** is on. Then the text of the field you are in is sent when you stop on it, and after that only the paragraphs that change. That includes text that was already there. Search, address and other single-line fields need at least three words.
- To place its icon, anglais reads the field you are typing in. That stays on your Mac.
- Password fields are always skipped.
- Your key is kept in the macOS Keychain.
- The log records decisions and timings, never your text.

## Cost

You pay OpenAI directly. With the default model, `gpt-6-luna`, fixing a short email cost about US$0.0001 in December 2026, so around 10,000 corrections per dollar. Each tab makes its own request, and only when you open it.

## Limitations

- Some editors draw their own text and hide it from other apps. There you can only copy the result.
- Rewriting keeps formatting only on the words that did not change, and translating does not keep it.
- One request takes up to 12,000 characters. Underlining as you type stops at 4,000.
- Browsers, and apps built on one, need about two seconds to get ready the first time you switch to them.

## Development

```sh
swift build
swift test
```

Tests that call the real API are skipped unless `OPENAI_API_KEY` is set.

To render every screen to PNG, in any of the interface languages:

```sh
mkdir -p shots
ANGLAIS_SNAPSHOTS=shots ANGLAIS_LANGUAGE=en swift run Anglais
```

To see why the icon or the Accept button did not show up somewhere:

```sh
/usr/bin/log show --predicate 'subsystem == "com.yurimiguel.anglais"' --last 10m
```

| Folder | What is in it |
| --- | --- |
| `Sources/AnglaisCore` | Everything that needs no screen: prompts, API client, corrections, positions, phrases |
| `Sources/Anglais/App` | Start-up, menu bar, floating panels |
| `Sources/Anglais/Selection` | Reading and replacing text in other apps |
| `Sources/Anglais/Popover` | Fix, Rewrite and Translate |
| `Sources/Anglais/Live` | Underlining while you type |
| `Sources/Anglais/Settings` | Settings window and Keychain |
| `Sources/Anglais/Design` | Colours, logo, buttons |

See [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## License

[MIT](LICENSE). The tab icons are from Lucide; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

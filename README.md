# GifStrike

A World of Warcraft add-on that plays your own GIFs on kills, crits, loot, level-ups and more.

![The GifStrike window](docs/window.png)

- 31 triggers, each with its own GIF, position, size, opacity, sound, chance and cooldown
- Your own GIFs as files or links, through the included converter page
- Shares your pictures with [XP Atelier](https://github.com/juckthaltnicht/XPAtelier), in both directions
- GIF groups: random, shuffled or in order
- 10 original animations included
- 10 languages

[Deutsche Kurzfassung](#deutsch)

## Install

1. Download `GifStrike-<version>.zip` from the **Releases** page.
2. Unpack it into `World of Warcraft\<game version>\Interface\AddOns`.
3. Start the game and type `/gifs`.

The green **Code > Download ZIP** button gives you the source code. It does not contain the converter page, which is created by the build.

## Add your own GIFs

The game cannot open GIF files or links. The converter page turns them into textures:

1. Open `GifStrike\Converter\GifStrike-Converter.html` in Chrome or Edge.
2. Drop GIFs on the page or paste a link, then click **Save to WoW**.
3. Type `/reload` in the game.

Pictures and GIFs you made for XP Atelier show up in GifStrike by themselves.

The page runs on your computer and uploads nothing. It only downloads the links you paste.

## Build it yourself

You need [Node.js](https://nodejs.org) 22.2 or newer. There is nothing else to install.

```
npm test
npm run build
```

`npm run build` creates the converter page and writes the finished package to `dist/GifStrike-<version>.zip`.

| Command | What it does |
| --- | --- |
| `npm test` | Runs the add-on in a stand-in for the game client and tests the converter |
| `npm run build` | Builds the converter page and the ZIP |
| `npm run art` | Draws all bundled animations and icons again (slow, rarely needed) |

### What is where

| Path | Content |
| --- | --- |
| `GifStrike/` | The add-on: Lua code, translations and media |
| `dev/converter.html`, `dev/converter-core.js`, `dev/converter-texts.js` | Source of the converter page |
| `dev/art.js` | Draws the bundled animations and icons |
| `dev/build.js` | Builds the package |
| `dev/release.js`, `.github/workflows/` | Release every new version on GitHub and CurseForge |
| `dev/test/` | Tests |

### Change something

- **Texts:** edit `GifStrike/Locales/` for the add-on and `dev/converter-texts.js` for the converter.
- **Triggers:** they are defined in `GifStrike/Core/Triggers.lua`.
- **Version:** raise it in `GifStrike/GifStrike.toc`, in the first line of `GifStrike/README.txt` and at the top of `GifStrike/CHANGELOG.txt`. The build stops if they differ.
- **What's new:** add the changes to `GifStrike/Core/News.lua` in every language. The tests compare the English lines with the changelog.

## License

[PolyForm Noncommercial 1.0.0](LICENSE). In short:

- You may use, change and share GifStrike, and upload your own version, for noncommercial purposes.
- Pass on the license and its "Required Notice" line with every copy.
- Commercial use needs permission from the author. Open an issue to ask.

The license text is what counts, not this summary.

GifStrike is a fan project. It is not affiliated with or endorsed by Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment, Inc.

## Deutsch

GifStrike spielt in World of Warcraft deine eigenen GIFs ab, zum Beispiel bei Kills, Crits, Beute oder Levelaufstiegen.

- **Installieren:** Lade die ZIP-Datei unter **Releases** herunter und entpacke sie nach `Interface\AddOns`. Im Spiel öffnest du das Fenster mit `/gifs`.
- **Eigene GIFs:** Öffne `GifStrike\Converter\GifStrike-Converter.html` in Chrome oder Edge, füge GIFs hinzu, speichere und gib im Spiel `/reload` ein. Bilder aus XP Atelier erscheinen von selbst auch in GifStrike und umgekehrt.
- **Selbst bauen:** Installiere Node.js ab Version 22.2. Führe dann `npm test` und `npm run build` aus. Das fertige Paket liegt danach in `dist`.
- **Lizenz:** Du darfst GifStrike verändern, weitergeben und hochladen, solange es nicht kommerziell ist. Kommerzielle Nutzung braucht eine Erlaubnis.

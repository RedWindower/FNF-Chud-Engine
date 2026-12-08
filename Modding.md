will write ts later

## Character editor: local atlas path

In the **Character** tab, enter the atlas path in **PNG/XML atlas path (desktop)**, for example `C:\MyMod\images\samel`, `C:\MyMod\images\samel.png`, or `C:\MyMod\images\samel.xml`. The PNG and Sparrow XML must have the same basename. Press **Load atlas** (or Preview / Enter) to load them from disk without rebuilding. Missing files or invalid atlases show a warning. **Load atlas** also reloads files changed on disk; **Use shared** returns to the compiled atlas.

The disk path is preview-only and is not exported into JSON. Set **Shared atlas name (exported)** to the intended name, such as `samel`; copy the PNG/XML into `assets/shared/images` under that name, save the JSON into `assets/shared/data/characters`, and rebuild for gameplay and the offset editor. Local atlas paths are unavailable in web builds.

## Title-to-menu animation

Confirming the title screen slides its logo off to the left while GF and the Enter prompt fade out. The main-menu background then slides in from the right, with staggered menu options rising from below. Input is locked until the entrance finishes. Only this title-to-menu route skips the default tiled transition.

## Windows engine updates

Windows release builds check the latest release of `RedWindower/FNF-Chud-Engine` in the background. Use a numeric release tag such as `v0.2.7.2`, update the application version in `Project.xml` for each release, and attach a Windows distribution named `bin.zip`. The ZIP must contain the game executable at its root, optionally inside one enclosing folder. Players can install the update from the prompt, open the release page, or continue without updating. The installer merges the release into the game directory without replacing `mods` or `assets/replays`; it leaves its staging folder in place. Debug and non-Windows builds do not use this updater.

## Windows multiplayer

Multiplayer uses a separate relay server and two-player room codes. Run the server on a computer with Node.js 18 or later:

```
node multiplayer\relay.js
```

The relay's focused tests can be run with `node --test multiplayer\relay.test.js`.

It listens on TCP port 8000 by default; set `PORT` and optionally `HOST` in the server's environment to change this. For LAN play, use the relay computer's LAN IP and allow the port through its firewall. For internet play, run the relay on a publicly reachable host and allow TCP port 8000 there. Players do not need to forward their own ports. The server is not deployed automatically and no public server address is included.

### Hosting the relay on Railway

1. Commit and push the relay files to the GitHub repository Railway will use.
2. In Railway, create a project with an empty service. Set its **Root Directory** to `/multiplayer`, connect the repository, and deploy. Railway uses the `Dockerfile` in that directory.
3. Set the service variable `PORT` to `8000`. Under **Settings > Networking > TCP Proxy**, create a TCP proxy targeting port `8000`. Use one replica: rooms are stored in that relay's memory and do not work across multiple replicas.
4. After the deployment is running, Railway displays a proxy hostname and public port. In the game's **Online > SERVER** screen, enter the hostname as the address and the **public proxy port** as the port; save the settings. All players must use the same address and port.
5. Test by creating a public room on one game client and finding and joining it from another. A relay restart disconnects players and clears rooms.

Railway's free service may sleep; check the current plan limits and pricing before deploying. The relay uses plain TCP: the proxy does not make connections encrypted. There is no hosted server until you deploy it and obtain its address.

On the main menu press **M** to open the online menu. Set a relay address and port under **SERVER**. **HOST** creates a public or private room, **JOIN** joins using a six-character code, and **FIND** lists up to 100 public rooms on that relay. Anyone with a private room's code can still join it. The host chooses **Versus** (both play the player chart and compare scores) or **Duet** (host plays Boyfriend's notes and guest plays the opponent's notes), then chooses a song and difficulty. Both players need the same chart, song assets and Etterna Mode setting. Songs and mods are not transferred. Multiplayer does not save replays or high scores; ESC leaves a match. Scores are client-reported and are not cheat-proof.

The relay protocol is unencrypted and room codes are not authentication. Use a trusted relay and network; do not send passwords or private information through it. Timing depends on latency and is not sample-accurate across the internet.

## Mod browser (Windows)

Press **B** on the main menu, or choose **MOD DOWNLOADER** in the online menu, to browse and search GameBanana's Friday Night Funkin' mods, or paste a GameBanana mod-page URL. Select **View** to see its files, then **Download** to save a file into `mods/downloads`. Use Q/E to change pages. Downloads are limited to 512 MiB. A Game Jolt game-page URL opens in the browser; it does not list files in-game.

Downloaded files are **not installed or converted**. This engine does not yet have a functioning runtime mod loader, and Psych Engine scripts, custom events and other engine-specific features are not supported. Never run downloaded executables unless you trust their source.
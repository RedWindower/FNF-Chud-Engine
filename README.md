will write later

## Windows updater

Releases use numeric version tags (such as `v1.1`) and a `bin.zip` containing the game executable at the archive root (or inside one common top-level folder). Set the installed version in `Project.xml` when building a release cuz im so cool.

After downloading an update, the game closes and the installer copies the new files from `update-temp`, removes that folder, and restarts the game. Existing mods and replays are preserved. If installation fails, the update files remain in `update-temp`; check them before removing or renaming the folder to retry.

## Multiplayer and local co-op

Press M in the main menu to open Chud Online. Creating or joining an online room opens a character scene. Each player can choose a character; the host can choose the stage background and select a song after the other player enters. Both clients need matching character assets. Redeploy `multiplayer/relay.js` for the new room character and stage messages.

Choose **LOCAL CO-OP** to play without a server. Click a lane button to bind it; all eight keys must be distinct. Defaults are WASD for player 1 (opponent / left side) and arrow keys for player 2 (boyfriend / right side). Choose **Pick song** to open Freeplay. Players have separate score, combo breaks, combo, accuracy, and health. The main health bar belongs to player 2; player 1's health is shown in the stats text. Game over is disabled, and co-op scores and replays are not saved. Enter pauses; restarting keeps co-op enabled.

Online matches display the other player's score, combo breaks, combo, and accuracy separately. Both players must rebuild for the expanded stats messages.

Local co-op does not test internet connectivity, relay deployment, or online synchronization. Online connections disable automatic pause on focus loss so two game windows can keep their heartbeats running. Restore normal automatic pause by leaving multiplayer. An older relay will reject the new room messages: redeploy it before testing the updated clients.

## Basic Psych mod installation

In the mod browser, click **ZIP only** to enable **Basic install**, then select a ZIP download. This explicitly opts into limited conversion: songs, charts, Sparrow-atlas characters, and Psych 1.0 static object stages. Lua scripts, events, shaders, videos and custom UI do not run. Unsupported custom note types, split vocal tracks, missing assets and incompatible stage formats reject installation.

Previously downloaded ZIPs can be installed by selecting the same file again with Basic install enabled. Installed mods go into `mods/installed/<file-id>`, without replacing built-in assets. Click **Play mod** to open Freeplay with the mod enabled. **Disable mod** restores built-in content without deleting installed files. The selected mod is remembered across restarts; only one mod is active at a time.

The full list of skipped scripts is stored in the installed mod's `chud-mod.json`. BFRL's songs, characters and static scene are targeted by this basic mode, not its scripted effects. This is not full Psych Engine compatibility.

Psych 1.x (`psych_v1`) note lanes are converted when charts load, preserving player/opponent ownership independently of camera sections. This also applies to previously installed charts; no reinstall is needed for this note-side fix. Legacy charts retain their section-relative lane behavior.

After updating, select the downloaded ZIP again with **Basic install** enabled to import stage camera offsets into the new versioned install. Older installed files are left untouched. Scripted camera events still do not run.

# Chud Engine 1.2

## Multiplayer

- Added public and LAN multiplayer with room codes and public room discovery.
- Added character selection, host-selected stage backgrounds, and a shared room scene.
- Added online opponent score, combo, combo breaks, and accuracy.
- Added local co-op with configurable controls and separate player stats.
- Redesigned the multiplayer menus, rooms, and results screen.

## Mods

- Added a GameBanana mod browser and downloader.
- Added optional basic installation for supported Psych Engine ZIPs, including charts, characters, audio, and static stages.
- Improved Psych character and stage camera positioning and note-side handling.
- Redesigned the mod browser.

## Updater

- Added a Windows updater that downloads releases, installs them after the game closes, and restarts the game.
- Existing mods and replays are preserved during updates.

## Gameplay

- Improved section and BPM tracking for camera and gameplay behavior.
- Fixed note cleanup that could access notes after they were destroyed.

## Compatibility notes

- Basic Psych installation does not support Lua scripts, events, shaders, videos, or custom UI. Some mods may not install or play as intended.
- Local co-op does not test online connectivity. Online players need matching character assets and compatible client and relay versions.
- The new features and fixes still need gameplay and updater testing.

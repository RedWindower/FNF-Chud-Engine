will write later

## Windows updater

Releases use numeric version tags (such as `v1.1`) and a `bin.zip` containing the game executable at the archive root (or inside one common top-level folder). Set the installed version in `Project.xml` when building a release.

After downloading an update, the game closes and the installer copies the new files from `update-temp`, removes that folder, and restarts the game. Existing mods and replays are preserved. If installation fails, the update files remain in `update-temp`; check them before removing or renaming the folder to retry.

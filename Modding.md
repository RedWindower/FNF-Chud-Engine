will write ts later

## Character editor: local atlas path

In the **Character** tab, enter the atlas path in **PNG/XML atlas path (desktop)**, for example `C:\MyMod\images\samel`, `C:\MyMod\images\samel.png`, or `C:\MyMod\images\samel.xml`. The PNG and Sparrow XML must have the same basename. Press **Load atlas** (or Preview / Enter) to load them from disk without rebuilding. Missing files or invalid atlases show a warning. **Load atlas** also reloads files changed on disk; **Use shared** returns to the compiled atlas.

The disk path is preview-only and is not exported into JSON. Set **Shared atlas name (exported)** to the intended name, such as `samel`; copy the PNG/XML into `assets/shared/images` under that name, save the JSON into `assets/shared/data/characters`, and rebuild for gameplay and the offset editor. Local atlas paths are unavailable in web builds.

## Title-to-menu animation

Confirming the title screen slides its logo off to the left while GF and the Enter prompt fade out. The main-menu background then slides in from the right, with staggered menu options rising from below. Input is locked until the entrance finishes. Only this title-to-menu route skips the default tiled transition; other menu transitions and release-build outdated-version handling remain unchanged.
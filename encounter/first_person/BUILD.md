# Build the first-person shop

Use [Godot 4.6.2 Standard](https://godotengine.org/download/archive/4.6.2-stable/) with matching export templates. Install them through **Editor → Manage Export Templates**. Open `encounter/project.godot` and let the import finish. Use the **Shop** presets under **Project → Export**. **Personal Mac** targets the older illustrated game.

The Shop presets use the `shop_floor` feature. The shop reuses the original catalog and names from `week_content.gd`. Its continuing campaign, transactions and checkpoints live in `first_person/store.gd`. Native exports keep `shop-floor.json` in the `replay-junction-floor-v1` user directory. Web exports use the current site's local storage key `replay-junction.shop-floor.v1`. Clearing site data erases that progress. Saves do not sync across devices.

## iPhone and iPad

1. Select **Shop iOS**. Leave **Export Project Only** selected. Godot requires a non-empty Team ID even to generate a project. The preset uses `YOURTEAMID` as a placeholder. Use a unique bundle identifier for your team if the development identifier is unavailable.
2. Export to an empty directory with a simple project name such as `ReplayJunction`. Keep the generated resources and frameworks beside the Xcode project.
3. On a Mac, open the generated `.xcodeproj`. In the app target’s **Signing & Capabilities**, choose your own development team. Select your connected device in Xcode and run the app.

This preset targets arm64 with Godot’s Compatibility renderer. A project export does not install or sign an app. Device checks should include touch input, safe areas and a size change while carrying a case.

## Desktop and browser

Run these commands from the repository root with Godot 4.6.2 on your PATH. Choose a fresh output directory for each build.

```sh
out="$(mktemp -d)"
godot --headless --path encounter --editor --import --quit
godot --headless --path encounter --export-release "Shop Linux" "$out/ReplayJunction.x86_64"
godot --headless --path encounter --export-release "Shop Windows" "$out/ReplayJunction.exe"
godot --headless --path encounter --export-release "Shop Mac" "$out/ReplayJunction-Mac.zip"
mkdir "$out/web"
godot --headless --path encounter --export-release "Shop Web" "$out/web/index.html"
echo "$out"
```

- Linux and Windows x86-64 builds include the game data in one executable. The Windows build is unsigned.
- The universal Mac ZIP is unsigned and unnotarized. macOS may block it, especially on Apple silicon. To play from source on a Mac, open the project in Godot and press F5.
- The Web build uses WebGL 2 and a single-threaded WebAssembly runtime. Keep the entire `web` directory together. For a local test, run `python3 -m http.server 8765 --bind 127.0.0.1 --directory "$out/web"` and open [localhost](http://127.0.0.1:8765/).

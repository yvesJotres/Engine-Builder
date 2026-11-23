# OTA update boundary: what a patch fixes, and what still needs a reinstall

The app fixes itself over the air. It downloads a **patch** — a signed Godot `.pck` of the game's own
files — from the patch server, and mounts it on top of the installed game the next time it starts
(`scripts/platform/updates/patcher.gd:106`). A patch is a few megabytes; a reinstall is a new download of
the whole engine and a new APK (`patcher.gd:3-5`). This page is the line between them.

Short version: **a patch replaces files the game loads as resources. It cannot replace anything the
executable or the operating system loads before the game gets a chance to mount it.**

## A. Covered by a patch — no reinstall

All of these are just files inside `res://`, so a patch can carry them and the app picks them up on the
next start:

- **GDScript code** — any `.gd` file that already exists in the installed build, or a new script file that
  does not declare a `class_name` (`patch_info.gd:4` adds a script for exactly this reason).
- **Scenes and resources** — `.tscn` / `.tres`, node trees, materials, meshes, animation data.
- **Game data** — engine presets and JSON (`assets/engines/*.json`, `config/`, `calibration/`), tutorial
  script data (`assets/tutorial/`), curves, images and audio samples.
- **Text and localisation files** read with `FileAccess`.
- **Fixes to a bug in the current build** as long as the fix stays inside the file kinds above: physics
  numbers, dyno maths, tutorial wiring, UI scripts, audio layer code.

Two more things a patch does safely:

- **A delta patch** carries only the files that changed since the base patch, and the app overlays it on
  the base it already has (`patcher.gd:25`, `patcher.gd:201-219`). A file the delta never mentions keeps
  its base content; a file the delta carries replaces it. Proven by
  `tests/integration/updates/patch_delta_test.gd`.
- **Each platform is patched separately** — `windows` and `android` are different channels
  (`patcher.gd:543-546`, `server/patch_server.py:40-42`), so a Windows fix never touches Android.

Guards that apply to every patch, base or delta: the server must mark it final
(`patcher.gd:14`), it must be built for the exact Godot version the app runs on (`patcher.gd:15`,
`patcher.gd:102`), its SHA-256 must match what the server published (`patcher.gd:102`, `patcher.gd:337`),
and it must carry a signature made with the update private key (`patcher.gd:572-581`, public half baked in
at `patcher.gd:30-38`). A patch that fails any of these is deleted and the built-in game runs
(`patcher.gd:16-17`).

## B. Still needs a new install / APK

1. **A change to the Patcher itself.** `patcher.gd` is an autoload of the installed app
   (`project.godot:26`) and it is the code that mounts patches, so it always runs from the install:
   *"The Patcher itself is loaded before any patch, so changes to it still need a new APK"*
   (`patcher.gd:487`). Same for `standalone_updater.gd`, the patch folder layout and the embedded
   public key.
2. **A new `class_name` script.** The app's global class-name cache is baked in when the build is exported;
   a mounted patch cannot teach it a new global name (`patcher.gd:18-19`). A patch may add a plain script
   file, and other patched scripts can `preload` it — that is the workaround
   (`patch_info.gd:1-4`). Adding or renaming a `class_name` is a new install.
3. **Native code — the GDExtension.** `engine_sim` loads real DLL/SO files from
   `gdextension/bin/` (`gdextension/engine_sim.gdextension` `[libraries]`), and the engine opens them at
   start-up, before any script runs, with `reloadable = false`. A `.pck` is a resource archive, not a
   place the OS loader looks. Any `.cpp`/`.h` change, any new native class, and any
   `compatibility_minimum` change is a new install.
4. **A different Godot version.** `4.7.2` and `4.7.3` do not accept each other's patches
   (`patcher.gd:15`, `patcher.gd:102`; `server/publish_update.py:34` pins `ENGINE = "4.7.2"`). Bumping the
   engine means a new APK and a new full base patch.
5. **Anything the app reads from the install before or beside the resource system:** `project.godot`
   settings (renderer, window and stretch mode, the autoload list, `config/version`), export presets,
   Android manifest, permissions, icons, the NSIS installer, and the `.exe`/APK itself. A mounted patch
   swaps resource files; it does not re-configure the binary.
6. **The signing key.** Rotating `server/signing/private.pem` means the new public key has to reach the
   app (`patcher.gd:30-38`), which lives in the Patcher — see item 1. Old installs would refuse patches
   signed by a new key.

## What the player feels

A downloaded patch is applied at the next start (`patcher.gd:7-11`). In play, the app waits for the main
menu and then offers **Restart now** or **Ignore** (`patcher.gd:372-374`); Restart relaunches the app so
every script loads fresh from the patch (`patcher.gd:516-524`). If a relaunch is impossible the app
reloads the menu in place instead, and the notice says so in the code comment: *not every script is
replaced then* (`patcher.gd:486`, `patcher.gd:517`). So "Update ready" is not the same as "this session is
already running the patch".

## How much patching is allowed before a new base

`server/publish_update.py` cuts a delta against the current base with Godot's `--export-patch`
(`publish_update.py:85`). If a delta would be bigger than 60% of the full patch, or 15 deltas have piled
up on one base, it publishes a new full base instead (`publish_update.py:36-37`, `publish_update.py:209`).
That is still no reinstall — it is only a bigger download (`patcher.gd:196-197`).

## Proven by

- `tests/integration/updates/patch_delta_test.gd` — one running Godot 4.7.2 process builds a base patch and
  a delta patch, has them signed by `server/signing/private.pem` through the server's own
  `patch_common.sign`, and then: chooses the delta (`patcher.gd:186-198`), accepts its signature and refuses
  a tampered one (`patcher.gd:572-581`), mounts base then delta with the production path
  (`patcher.gd:202-219`), reads the changed file back as the **delta** content and the untouched file as the
  **base** content, and ends in the **same process id** it started with. No server, no publish, no install.
- `server/test_patch_server.py` — both channels serve their own `delta.pck` byte for byte with a signature
  that verifies, `/info` exposes the final delta, and the draft is neither named nor reachable.

Run them:

```
"D:\Program Files (x86)\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:\Projects\Engine Builder" -s res://tests/integration/updates/patch_delta_test.gd
cd server && python -m unittest test_patch_server -v
```

The client test needs a Python with `cryptography` next to it to make the signature (Godot's `CryptoKey`
can verify but cannot sign); it says so out loud and skips those two groups if there is none — override
with `EB_PYTHON` or `PYTHON`.

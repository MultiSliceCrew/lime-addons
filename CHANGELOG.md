# Changelog

## 1.6.1

- On Windows the `restore` and `save` actions keep the precompiled header with the cached objects. Without it the compiler makes another one, which made every cached object out of date, so each build compiled everything again.
- `cache prune` keeps the precompiled headers that linked objects depend on, and removes the ones that nothing uses.

## 1.6.0

- Clean builds are 2 to 3 times faster with `-Dlime_addons_jumbo=auto`, which the `fast` profile and the `restore` action turn on. It needs the MultiSliceCrew hxcpp.
- `haxelib run lime-addons start-test` opens an APK on a simulated Android and tells if the game crashes, closes or does not draw, with the native stack of the crash. The `start-test` action does it on GitHub Actions.
- `haxelib run lime-addons check` finds what keeps an APK or AAB from installing or opening.
- `TraceRecorder` records frames, memory, threads and measured parts to a file for ui.perfetto.dev.
- `size` reads only the index of the package, so it is instant and no longer loads the whole file into memory.

## 1.5.0

- `HitchDetector` records long frames with a label and reports them grouped by label.
- `Watchdog` notices from a background thread when the main loop stops and when it comes back.
- `StartupTimer` measures startup phases and reports the slowest one.
- `haxelib run lime-addons size` shows what takes space in an APK, AAB, IPA, zip or folder.

## 1.4.0

- `AssetQueue` loads files, text and images in the background with progress and error callbacks.
- `AdaptiveQuality` raises or lowers a quality level from the frame rate, with thresholds, delays and a cooldown.
- `LruCache` keeps the most recently used values within an entry count or size budget.

## 1.3.0

- `Jobs` runs work on background threads and calls back on the main thread, with `all()` for many jobs at once.
- `FrameBudget` spreads main thread work over frames with a time budget per frame.
- `Profiler` measures labeled parts of the game and prints a report.
- `haxelib run lime-addons assets` reports asset sizes by type, the biggest files, images too big for one texture and duplicate files.
- New `haxelib` GitHub action that caches the project's libraries and installs them only when they change.
- Command line sizes under 1 MB are shown in KB.

## 1.2.0

- `FrameStats` reports FPS, average and worst frame time, 1% lows and hitches, with an `onSpike` callback.
- `FrameRate.throttleInBackground()` lowers the frame rate while the window is unfocused or minimized.
- `Memory.watch()`, `Memory.peak`, `Memory.sample()` and `Memory.megabytes()`.
- `-Dlime_addons_report` prints a short build summary after Haxe generates the code.
- `LimeAddons.VERSION` now matches the library version.
- The repository moved to MultiSliceCrew.

## 1.1.0

- `Prewarm` sends textures to the GPU ahead of time, all at once or a few per frame, so the first frame that draws them does not stutter.
- `-Dlime_addons_no_traces` removes every `trace()` from release builds. The `speed` profile does it too unless `-Dlime_addons_keep_traces` is set.
- The restore action no longer waits a second before marking the cache.

## 1.0.0

- Automatic hxcpp compile cache for every Lime build (`~/.hxcpp_cache`).
- Build profiles with `-Dlime_addons_profile=fast|balanced|speed`.
- `haxelib run lime-addons` with `cache`, `env` and `doctor` commands.
- `cache prune` keeps only the objects linked by the last build.
- GitHub Actions `actions/restore` and `actions/save` for the compile cache.
- Runtime helpers `GcTuner`, `Memory` and `FrameRate`.

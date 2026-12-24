# lime-addons

A Lime assistant for Haxe. It makes hxcpp builds faster on your machine and on GitHub Actions, and adds small runtime helpers for better performance.

## Install

```
haxelib git lime-addons https://github.com/MultiSliceCrew/lime-addons
```

Project.xml:

```xml
<haxelib name="lime-addons" />
```

project.hxp:

```haxe
addHaxelib('lime-addons');
```

## Faster builds

Once the library is added, every native build uses the hxcpp compile cache. Objects that did not change are reused instead of compiled again, so the second build of a project is much faster.

- The cache folder is `~/.hxcpp_cache` unless `HXCPP_COMPILE_CACHE` is already set.
- `-Dlime_addons_cache=<dir>` changes the folder.
- `-Dlime_addons_cache_mb=<size>` changes the maximum size (default 4096 MB).
- `-Dlime_addons_no_cache` turns the cache off.
- `-Dlime_addons_jumbo=auto` joins the generated C++ files in chunks, so clean builds compile 2 to 3 times faster. A number sets how many chunks there are and `off` keeps the files separate. It needs the [MultiSliceCrew hxcpp](https://github.com/MultiSliceCrew/hxcpp), other versions ignore it.

### Build profiles

| Define | Effect |
| --- | --- |
| `-Dlime_addons_profile=fast` | Faster linking (`HXCPP_FAST_LINK`) and jumbo chunks. |
| `-Dlime_addons_profile=balanced` | Default hxcpp settings. |
| `-Dlime_addons_profile=speed` | Link time optimization on release builds (thin LTO on Apple platforms). Slower to link, faster game. |

### Release builds

- `-Dlime_addons_no_traces` removes every `trace()` call from release builds, which makes the game a bit faster and smaller.
- `-Dlime_addons_report` prints the target, profile, compile cache folder and how long Haxe took once the code is generated.

## Command line

```
haxelib run lime-addons cache info
haxelib run lime-addons cache trim 2048
haxelib run lime-addons cache prune export
haxelib run lime-addons cache clear
haxelib run lime-addons env
haxelib run lime-addons doctor
haxelib run lime-addons assets assets --top 20 --duplicates
haxelib run lime-addons size export/release/android/bin/app/build/outputs/apk/release/app-release.apk
haxelib run lime-addons check app-release.apk
haxelib run lime-addons start-test app-release.apk --seconds 90 --frames 60
```

`assets` shows how much space each file type takes, the biggest files, PNG images bigger than `--max-size` pixels (4096 by default, too big for one texture on some phones) and, with `--duplicates`, files with the same contents.

`size` lists what takes space inside an APK, AAB, IPA or zip (or a folder), grouped by folder with `--depth`, with the biggest files and how well each one compresses.

`check` finds what keeps an APK or AAB from installing or opening: libraries that are missing or built for another processor, C++ functions that do not exist in the packaged libraries, text relocations, relocations that need a newer Android than the minimum version, pages of 4 KB on 64-bit devices, wrong alignment inside the package and a missing signature.

`start-test` opens an ARM64 APK made with Lime on a simulated Android, without a device, and fails when the game crashes, closes or draws less than `--frames` frames in `--seconds`. A crash prints the signal and the native stack. It runs the real libraries of the APK with the C library of Android over `qemu-aarch64`, so it finds crashes that only happen on ARM. The screen and the sound are replaced by empty ones and there is no Java code, so it does not show pictures or test Java extensions. It needs Linux with `qemu-user`, `clang` and `lld`.

`cache prune` reads the link lists hxcpp writes in the build folders and deletes the cached objects that the build no longer uses, which keeps the cache small.

## GitHub Actions

```yaml
permissions:
  contents: read
  actions: write

steps:
  - uses: MultiSliceCrew/lime-addons/actions/restore@main
    with:
      key: android

  - run: haxelib run lime build android -release

  - uses: MultiSliceCrew/lime-addons/actions/save@main
    if: always()
    with:
      key: android
```

- `restore` sets `HXCPP_COMPILE_CACHE`, `HXCPP_COMPILE_THREADS`, `HXCPP_CACHE_MB` and `HXCPP_JUMBO` (the `jumbo` input, `auto` by default and `off` to turn it off), restores the newest cache and removes stale precompiled headers.
- `save` only uploads when the build compiled new objects, prunes the objects that were not linked and deletes the older caches of the same branch.
- `version` can hold the hxcpp commit so a new hxcpp starts a new cache.

The `haxelib` action restores the project's libraries (the `.haxelib` folder of hmm) from the cache, and installs and saves them only when `hmm.json` or the other listed files change:

```yaml
  - uses: MultiSliceCrew/lime-addons/actions/haxelib@main
    with:
      key: haxe-4.3.7
```

`install` replaces the install command, `files` changes which files decide the key and `path` changes the libraries folder.

The `start-test` action runs `check` and `start-test` on an APK in a Linux job and uploads the log:

```yaml
  - uses: MultiSliceCrew/lime-addons/actions/start-test@main
    with:
      apk: build/*.apk
      seconds: 90
      frames: 60
```

## Runtime helpers

```haxe
import lime.addons.GcTuner;
import lime.addons.Memory;
import lime.addons.FrameRate;

GcTuner.enterLoading();
GcTuner.finishLoading();
GcTuner.enterGameplay();
GcTuner.leaveGameplay(true);
GcTuner.lowMemory();

Memory.format(Memory.used());

FrameRate.matchDisplay();

Prewarm.textures([bitmapA, bitmapB]);
Prewarm.queueTextures(manyBitmaps);

FrameRate.throttleInBackground(10);

FrameStats.start();
FrameStats.onSpike = ms -> trace('Hitch of $ms ms');
trace(FrameStats.summary());

Memory.watch(1.5 * 1024 * 1024 * 1024, used -> GcTuner.lowMemory());
Memory.format(Memory.peak);
```

`Prewarm` sends textures to the GPU before they are drawn. `queueTextures` spreads the work over a few frames.

`FrameRate.throttleInBackground(rate)` drops the frame rate while the window is unfocused or minimized and restores it when the player comes back, which saves battery on laptops and phones.

`FrameStats` measures the last frames (`sampleSize`, 240 by default) and reports the average FPS, the average and worst frame time, the 1% low FPS and how many frames took longer than `spikeThreshold` times the average. `onSpike` is called for each of those hitches.

`Memory.watch(limit, callback)` calls `callback` once when the memory used goes over `limit`, and again only after it drops below 90% of it. `Memory.peak` keeps the highest value seen by `Memory.sample()` and the watchers.

`GcTuner.apply(BALANCED, true)` applies the balanced values after changing them, `GcTuner.enterGameplay()` keeps a bigger memory reserve so the garbage collector runs less often while the game is running, and `finishLoading()` collects everything a loading screen left behind.

### Background work, frame budgets and profiling

```haxe
import lime.addons.FrameBudget;
import lime.addons.Jobs;
import lime.addons.Profiler;

Jobs.run(() -> parseChart(text), chart -> startSong(chart), error -> trace(error));
Jobs.all([() -> loadA(), () -> loadB()], results -> trace(results));

FrameBudget.budgetMs = 3;
FrameBudget.each(sprites, sprite -> sprite.prepare(), () -> trace("ready"));
FrameBudget.addStep(() -> buildNextChunk());

Profiler.begin("notes");
updateNotes();
Profiler.end("notes");
trace(Profiler.report());
```

`Jobs` runs work on a Lime thread pool (`maxThreads`, 2 by default) and calls back on the main thread; on targets without threads it runs the work right away. The work must not touch display objects.

`FrameBudget` runs queued main thread work for at most `budgetMs` milliseconds each frame. `add()` runs a task once, `addStep()` runs it every frame until it returns `true`, `each()` spreads a loop over frames and `flush()` finishes everything at once.

`Profiler` keeps the calls, average, worst and total time of each label. `measure()` times a function and `add()` records a time measured elsewhere.

### Loading, adaptive quality and caches

```haxe
import lime.addons.AdaptiveQuality;
import lime.addons.AssetQueue;
import lime.addons.LruCache;

var queue = new AssetQueue();
queue.addImage("assets/images/stage.png", image -> stageImage = image);
queue.addText("assets/data/chart.json", text -> chartText = text);
queue.onProgress = progress -> bar.scale.x = progress;
queue.onComplete = () -> startSong();
queue.start();

AdaptiveQuality.onChange = (level, previous) -> applyQuality(level);
AdaptiveQuality.start(3, 60);

var cache = new LruCache<BitmapData>(0, 256 * 1024 * 1024, bitmap -> bitmap.width * bitmap.height * 4);
cache.onEvict = (key, bitmap) -> bitmap.dispose();
```

`AssetQueue` reads files and decodes images on `Jobs` threads and reports progress on the main thread. Files are read from disk first and from Lime assets after.

`AdaptiveQuality` follows the frame rate and lowers the level after `lowerAfter` seconds below `targetFps * lowerBelow`, and raises it after `raiseAfter` seconds at `targetFps * raiseAbove`, waiting `cooldown` seconds between changes. Level `levels - 1` is the best quality.

`LruCache` drops the least recently used entries when it holds more than `maxEntries` or more than `maxSize` (measured by `sizeOf`), and counts hits and misses.

### Hitches, stalls and startup time

```haxe
HitchDetector.start();
HitchDetector.mark("loading song");
trace(HitchDetector.report());

Watchdog.timeoutSeconds = 4;
Watchdog.onStall = waited -> trace('Main thread stuck for $waited ms');
Watchdog.start();

StartupTimer.mark("assets");
StartupTimer.mark("save data");
StartupTimer.finish();
trace(StartupTimer.report());
```

- `HitchDetector` records frames longer than `thresholdMs` (50 ms) for the last `windowSeconds`, tagged with the label from `mark()`, and groups them with `byLabel()` and `report()`.
- `Watchdog` checks from a background thread that the main loop is still running and calls `onStall` once when it stops for `timeoutSeconds`, then `onRecover` with how long it was stuck. Callbacks run on the watchdog thread.
- `StartupTimer` measures each startup phase from the moment the game started and finds the slowest one.

### Performance recordings

```haxe
TraceRecorder.start();
TraceRecorder.mark("song start");
TraceRecorder.measure("load chart", () -> loadChart());
TraceRecorder.counter("notes", notes.length);
TraceRecorder.stop();
TraceRecorder.save("performance.json");
trace(TraceRecorder.report());
```

`TraceRecorder` writes down what the game does over time, with every frame, the memory in use, the parts measured with `Profiler` and one row per thread. The file opens in [ui.perfetto.dev](https://ui.perfetto.dev) or `chrome://tracing`. It costs nothing while it is not recording and stops adding events at `maxEvents` (200,000).

## License

MIT

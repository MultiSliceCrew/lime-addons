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

### Build profiles

| Define | Effect |
| --- | --- |
| `-Dlime_addons_profile=fast` | Faster linking (`HXCPP_FAST_LINK`). |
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
```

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

- `restore` sets `HXCPP_COMPILE_CACHE`, `HXCPP_COMPILE_THREADS` and `HXCPP_CACHE_MB`, restores the newest cache and removes stale precompiled headers.
- `save` only uploads when the build compiled new objects, prunes the objects that were not linked and deletes the older caches of the same branch.
- `version` can hold the hxcpp commit so a new hxcpp starts a new cache.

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

## License

MIT

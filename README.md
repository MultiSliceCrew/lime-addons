# lime-addons

A Lime assistant for Haxe. It makes hxcpp builds faster on your machine and on GitHub Actions, and adds small runtime helpers for better performance.

## Install

```
haxelib git lime-addons https://github.com/BrenninhoTools/lime-addons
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
  - uses: BrenninhoTools/lime-addons/actions/restore@main
    with:
      key: android

  - run: haxelib run lime build android -release

  - uses: BrenninhoTools/lime-addons/actions/save@main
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
```

`Prewarm` sends textures to the GPU before they are drawn. `queueTextures` spreads the work over a few frames.

`GcTuner.apply(BALANCED, true)` applies the balanced values after changing them, `GcTuner.enterGameplay()` keeps a bigger memory reserve so the garbage collector runs less often while the game is running, and `finishLoading()` collects everything a loading screen left behind.

## License

MIT

# Changelog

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

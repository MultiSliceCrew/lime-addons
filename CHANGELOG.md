# Changelog

## 1.0.0

- Automatic hxcpp compile cache for every Lime build (`~/.hxcpp_cache`).
- Build profiles with `-Dlime_addons_profile=fast|balanced|speed`.
- `haxelib run lime-addons` with `cache`, `env` and `doctor` commands.
- `cache prune` keeps only the objects linked by the last build.
- GitHub Actions `actions/restore` and `actions/save` for the compile cache.
- Runtime helpers `GcTuner`, `Memory` and `FrameRate`.

# Running Godot

Use `--headless` by default for Godot and exported game runs. Keep the user's desktop free of windows and focus changes. For checks that require rendering, use an isolated virtual display if available. Ask before opening a visible window unless the user explicitly requested one.

# Build outputs

Keep the current Linux build at `build/Sixtrack.x86_64` and the current gameplay preview at `build/Sixtrack-gameplay.mp4`. Reuse these names for updates. Verify new outputs before replacing the current pair. Keep `build/.gdignore` in place.

Use a temporary directory for test saves, logs, captures, intermediate renders and one-off tools. Avoid accumulating versioned copies. If an older deliverable needs to be retained, use `build/archive/YYYY-MM-DD/`.

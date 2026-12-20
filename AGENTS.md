# Running Godot

Use `--headless` by default for Godot and exported game runs. Keep the user's desktop free of windows and focus changes. For checks that require rendering, use an isolated virtual display if available. Ask before opening a visible window unless the user explicitly requested one.

# Build outputs

Keep the current Linux build at `build/Sixtrack.x86_64` for manual playtesting. Skip video generation on routine changes. When a gameplay preview is requested, reuse `build/Sixtrack-gameplay.mp4`. Verify each new output before replacing its current file. Keep `build/.gdignore` in place.

Use a temporary directory for test saves, logs, captures, intermediate renders and one-off tools. Avoid accumulating versioned copies. If an older deliverable needs to be retained, use `build/archive/YYYY-MM-DD/`.

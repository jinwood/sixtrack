#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
output=${1:-build/web}
steam_godot="$HOME/.local/share/Steam/steamapps/common/Godot Engine/godot.x11.opt.tools.64"
if [[ -z ${GODOT:-} && -x "$steam_godot" ]] && ! command -v godot >/dev/null; then
    GODOT=$steam_godot
fi
godot=${GODOT:-godot}
mkdir -p build
touch build/.gdignore
"$godot" --headless --export-release Web "$work/index.html"

# Godot can exit successfully even if it failed to write project.binary.
if ! XDG_DATA_HOME="$work/data" "$godot" --headless --main-pack "$work/index.pck" --quit \
    >"$work/check.log" 2>&1 || grep -q 'ERROR:' "$work/check.log"; then
    cat "$work/check.log" >&2
    exit 1
fi

# The engine exceeds the 25 MiB asset limit. Serve it as a gzip file and
# stream decoded bytes into Godot's progress tracker and WebAssembly compiler.
gzip -n -9 "$work/index.wasm"
loader="$work/index.js"
if [[ $(grep -cF 'return fetch(file).then(function (response) {' "$loader") != 1 ]]; then
    echo "Godot's web loader changed. Check the compressed engine download." >&2
    exit 1
fi
sed -i '/return fetch(file)\.then(function (response) {/c\
        const compressed = file === "index.wasm";\
        return fetch(compressed ? file + ".gz" : file).then(function (response) {\
            if (compressed && response.ok) {\
                response = new Response(response.body.pipeThrough(new DecompressionStream("gzip")), {\
                    headers: { "Content-Type": "application/wasm" }\
                });\
            }' "$loader"
cp art/logo.png "$work/index.png"
cat > "$work/_headers" <<'EOF'
/*
  X-Robots-Tag: noindex, nofollow, noarchive
  Referrer-Policy: no-referrer
  X-Content-Type-Options: nosniff

/index.wasm.gz
  Content-Type: application/gzip
EOF

mkdir -p "$output"
cp "$work"/index.* "$work/_headers" "$output/"

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

usage() {
    cat <<'EOF'
Usage: tools/deploy.sh [--dry-run | --preview | --promote VERSION_ID]
  No arguments          Build and publish the live Cloudflare playtest.
  --dry-run             Build and check the deployment without uploading.
  --preview             Build and upload a preview without changing live traffic.
  --promote VERSION_ID  Send all traffic to an uploaded version without rebuilding.
EOF
}

if command -v wrangler >/dev/null; then
    wrangler=(wrangler)
else
    wrangler=(npx --yes wrangler@4)
fi

case "$#:${1-}" in
    0:) args=(deploy) ;;
    1:-h|1:--help) usage; exit 0 ;;
    1:--dry-run) args=(deploy --dry-run) ;;
    1:--preview) args=(versions upload) ;;
    2:--promote)
        if [[ ! $2 =~ ^[[:alnum:]][[:alnum:]-]*$ ]]; then
            usage >&2
            exit 2
        fi
        exec "${wrangler[@]}" versions deploy "$2@100%"
        ;;
    *) usage >&2; exit 2 ;;
esac

# Only publish files from this export, even if build/web contains older files.
assets=$(mktemp -d)
trap 'rm -rf "$assets"' EXIT
tools/web.sh "$assets"
"${wrangler[@]}" "${args[@]}" --assets "$assets"

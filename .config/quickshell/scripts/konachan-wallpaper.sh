#!/usr/bin/env bash
set -euo pipefail

API_URL='https://konachan.com/post.json?limit=1&tags=order:random%20rating:safe'
USER_AGENT='Mozilla/5.0 (X11; Linux x86_64; rv:160.0) Gecko/20100101 Firefox/160.0'

KONACHAN_API_OUTPUT="$(curl -fsSL -A "$USER_AGENT" "$API_URL")"

jq -r '.[0].file_url' <<< "$KONACHAN_API_OUTPUT" | while IFS= read -r KONACHAN_IMAGE_URL; do
    /home/lumentae/.config/quickshell/scripts/set-wallpaper.sh "$KONACHAN_IMAGE_URL"
done

#!/usr/bin/env bash
set -euo pipefail

API_URL='https://fd.api.iris.microsoft.com/v4/api/selection?placement=88000820&bcnt=1&country=US&locale=en-US&fmt=json'
USER_AGENT='Mozilla/5.0 (X11; Linux x86_64; rv:160.0) Gecko/20100101 Firefox/160.0'

SPOTLIGHT_API_OUTPUT="$(curl -fsSL -A "$USER_AGENT" "$API_URL")"

jq -r '
  .batchrsp.items[]
  | .item
  | fromjson
  | .ad.landscapeImage.asset
' <<< "$SPOTLIGHT_API_OUTPUT" | while IFS= read -r SPOTLIGHT_IMAGE_URL; do
    /home/lumentae/.config/quickshell/scripts/set-wallpaper.sh "$SPOTLIGHT_IMAGE_URL"
done

#!/usr/bin/env bash
if [ $# -eq 0 ]; then
    path="$(zenity --file-selection --filename='$HOME/wallpapers/')" || exit 0
    [[ -z "$path" ]] && exit 0
else    
    URL="$1"
    path="$(mktemp)"
    curl -fsSL -o "$path" "$URL"
fi

awww img "$path" --transition-type center --transition-fps 180 --transition-step 255 --transition-duration 1
sleep .35
matugen image "$path" -t scheme-content --prefer lightness --source-color-index 0 --continue-on-error

unlink ~/.config/hypr/wallpaper
cp "$path" ~/.config/hypr/wallpaper

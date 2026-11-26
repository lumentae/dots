function fish_greeting
    fastfetch
    bash ~/dots/scripts/greet.sh $GEO_LATITUDE $GEO_LONGITUDE
end

function updatePearDesktop
    git clone https://github.com/pear-devs/pear-desktop
    cd pear-desktop
    # git checkout 90a31daf24f53528e1f3086bfdd5544999a34f65
    pnpm install --frozen-lockfile
    pnpm dist:linux
    cp pack/YouTube\ Music-3.11.0.AppImage ~/.local/bin/pear-desktop/YouTubeMusic.AppImage
    rm -rf pear-desktop
end

function fixHyprland
    hyprctl --instance 0 eval "hl.config({ misc = {allow_session_lock_restore = true}})"
    hyprctl --instance 0 eval "hl.dispatch(hl.dsp.exec_cmd('hyprlock'))"
    hyprctl --instance 0 dispatch 'hl.dsp.dpms({action="enable"})' 
end

function executeInHyprland --description 'Run a command through Hyprland exec_cmd'
    set -l cmd (string join ' ' -- $argv)
    # escape for a Lua double-quoted string
    set cmd (string replace -a '\\' '\\\\' -- $cmd)
    set cmd (string replace -a '"' '\\"' -- $cmd)
    hyprctl --instance 0 eval "hl.dispatch(hl.dsp.exec_cmd(\"$cmd\"))"
end

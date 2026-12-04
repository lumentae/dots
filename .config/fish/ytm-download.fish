#!/usr/bin/env fish
# Mirror YouTube Music playlists locally (opus), write .m3u playlists, sync to
# Navidrome, make MP3 copies and link them into GTA V's Self Radio folder.
# Run with --help for options.

# ── config ───────────────────────────────────────────────────────────────────
# Every path can be overridden from the environment, e.g. YTM_MUSIC_DIR=/x ytm-download.fish
function _cfg --argument-names var fallback
    set -q $var; and echo $$var; or echo $fallback
end

set -g MUSIC_DIR     (_cfg YTM_MUSIC_DIR     "$HOME/Music/YoutubeMusic")
set -g MUSIC_DIR_MP3 (_cfg YTM_MUSIC_DIR_MP3 "$MUSIC_DIR/../YoutubeMusicMP3")
set -g ARCHIVE       (_cfg YTM_ARCHIVE       "$MUSIC_DIR/downloaded.txt")
set -g NAVIDROME_DIR (_cfg YTM_NAVIDROME_DIR "/mnt/server/root/container/113/opt/navidrome/music/")
set -g GTA_DIR       (_cfg YTM_GTA_DIR       "$HOME/.steam/steam/steamapps/compatdata/3240220/pfx/drive_c/users/steamuser/Documents/Rockstar Games/GTAV Enhanced/User Music/")
# Zen's default profile, read from its profiles.ini (Zen moved from ~/.zen to ~/.config/zen)
function _zen_profile
    for base in "$HOME/.config/zen" "$HOME/.zen"
        test -f "$base/profiles.ini"; or continue
        set -l p (awk -F= '
            function flush() {
                if (sec ~ /^\[Install/ && def != "") inst = def
                if (sec ~ /^\[Profile/ && isdef && prof == "") prof = path
                if (sec ~ /^\[Profile/ && first == "") first = path
            }
            /^\[/ { flush(); sec = $0; path = ""; def = ""; isdef = 0; next }
            $1 == "Path"    { path = substr($0, 6) }
            $1 == "Default" { if ($2 == "1") isdef = 1; else def = substr($0, 9) }
            END { flush(); print (inst != "" ? inst : (prof != "" ? prof : first)) }
        ' "$base/profiles.ini")
        test -n "$p"; or continue
        string match -q '/*' -- $p; and echo $p; or echo "$base/$p"
        return 0
    end
    return 1
end
set -g COOKIE        (_cfg YTM_COOKIE        "firefox:"(_zen_profile))
set -g LOG_DIR       (_cfg YTM_LOG_DIR       (_cfg XDG_STATE_HOME "$HOME/.local/state")"/ytm-download")

set -g PLAYLISTS \
    "https://www.youtube.com/playlist?list=LM" \
    "https://www.youtube.com/playlist?list=PL-GgbkABINgXHrEwEdLxUGu7Qx3lStaVQ" \
    "https://www.youtube.com/playlist?list=PL-GgbkABINgWT14SsTvYDpK_OB6cWXb_v" \
    "https://www.youtube.com/playlist?list=PL-GgbkABINgXMYYrt9fb2-Ksi4INfhASd" \
    "https://www.youtube.com/playlist?list=PLcB-5VfaxzHk" \
    "https://www.youtube.com/playlist?list=PLYorHuxrXY2I" \
    "https://www.youtube.com/playlist?list=PLfETnzB4nkO8" \
    "https://www.youtube.com/playlist?list=PLJ0TIh54wjsk" \
    "https://www.youtube.com/playlist?list=PLCnVRprdYcL8"

# yt-dlp ERROR/WARNING lines meaning the login cookies went stale or YouTube is
# throttling us. Everything yt-dlp does after that point is unreliable.
# Stale cookies: the browser rotates them while you use YouTube, but yt-dlp only
# reads them at startup, so just restarting yt-dlp usually fixes it.
set -g COOKIE_PATTERNS \
    'cookies are no longer valid' \
    'sign in to confirm you.?re not a bot'
set -g COOKIE_AUTO_RETRIES 3   # silent retries with fresh cookies before asking you
set -g GENRE_COUNT (_cfg YTM_GENRE_COUNT 2)   # --genres: max genres per track, joined with "; "
set -g BLOCK_PATTERNS $COOKIE_PATTERNS \
    'HTTP Error 429' \
    'too many requests' \
    'rate.?limit' \
    'content isn.?t available, try again later'

# ── helpers ──────────────────────────────────────────────────────────────────
function usage
    echo "Usage: "(status basename)" [OPTIONS] [PLAYLIST_URL...]

Download YouTube Music playlists and sync them to Navidrome. Optionally tag
genres, write .m3u playlists, convert to MP3 and link the MP3s into GTA V.
With PLAYLIST_URLs, only those playlists are processed instead of the built-in list.

Default steps (each can be skipped):
  -d, --skip-download    don't download new tracks
  -S, --skip-sync        don't rsync to Navidrome

Optional steps (off by default):
  -G, --genres           fill in missing GENRE tags from MusicBrainz
                         (cached; first run on a big library takes a while)
  -p, --playlists        write a .m3u file per playlist into the music dir
  -m, --mp3              convert new opus files to mp3 and link them into
                         the MP3 folder ($MUSIC_DIR_MP3)
  -g, --gta              link the mp3s into GTA V's Self Radio folder
                         (implies --mp3)

Options:
  -j, --jobs N           parallel ffmpeg conversions for --mp3 (default: 12)
  -U, --no-update        don't run 'yt-dlp -U' first
  -q, --quiet            drop yt-dlp's verbose (-v) output
  -n, --no-wait          if the session expires / you get rate limited, exit
                         instead of waiting for you to log in again and retrying
  -h, --help             show this help

Cookies are read from your default Zen profile (~/.config/zen/profiles.ini).
When they go stale mid-run (Zen rotates them while you use YouTube), the
current playlist is retried with fresh cookies up to 3 times automatically.
If that doesn't help, or YouTube rate limits you, yt-dlp is stopped and you
get a desktop notification: refresh your login in the browser and press Enter.

Paths are configurable via YTM_MUSIC_DIR, YTM_MUSIC_DIR_MP3, YTM_ARCHIVE,
YTM_NAVIDROME_DIR, YTM_GTA_DIR, YTM_COOKIE and YTM_LOG_DIR.
Per-playlist yt-dlp logs are kept in: $LOG_DIR"
end

function info; echo "    $argv"; end
function ok;   echo (set_color green)"    ✓ $argv"(set_color normal); end
function warn; echo (set_color yellow)"    ! $argv"(set_color normal) >&2; end
function err;  echo (set_color brred)"    ✗ $argv"(set_color normal) >&2; end

set -g STEP 0
function step
    set -g STEP (math $STEP + 1)
    set -g STEP_START (date +%s)
    echo
    echo (set_color -o blue)"==> [$STEP/$STEP_TOTAL] $argv"(set_color normal)
end
function step_done
    echo (set_color brblack)"    ("(fmt_secs (math (date +%s) - $STEP_START))")"(set_color normal)
end
function fmt_secs --argument-names s
    printf '%dm%02ds' (math --scale 0 "floor($s / 60)") (math "$s % 60")
end

function playlist_id --argument-names url
    string match -rg 'list=([^&]+)' -- $url; or echo unknown
end

function notify --argument-names title body
    printf '\a'
    command -q notify-send
    and notify-send --urgency=critical --app-name=ytm-download -- "$title" "$body" 2>/dev/null
end

# Is this yt-dlp output line a sign of expired cookies / rate limiting?
function is_block_line --argument-names line url
    string match -qr '^(ERROR|WARNING):' -- $line; or return 1
    for p in $BLOCK_PATTERNS
        string match -qri -- $p $line; and return 0
    end
    # Liked Music only exists while logged in
    string match -q '*list=LM*' -- $url
    and string match -qi '*playlist does not exist*' -- $line
end

# Stale cookies are first retried silently (fresh cookies are read from the
# browser on every yt-dlp start). Otherwise tell the user and wait for them to
# fix the login (returns 0 = retry), or exit when we can't / shouldn't wait.
function handle_block --argument-names url line
    set -q BLOCK_RETRIES; or set -g BLOCK_RETRIES 0
    set -l stale 0
    for p in $COOKIE_PATTERNS
        string match -qri -- $p $line; and set stale 1
    end
    if test $stale = 1 -a $BLOCK_RETRIES -lt $COOKIE_AUTO_RETRIES
        set -g BLOCK_RETRIES (math $BLOCK_RETRIES + 1)
        echo
        warn "cookies went stale, re-reading them from the browser in 10s (attempt $BLOCK_RETRIES/$COOKIE_AUTO_RETRIES)"
        sleep 10
        return 0
    end
    set -g BLOCK_RETRIES 0
    echo
    err "YouTube session expired or rate limited while processing $url"
    err (string shorten -m 200 -- $line)
    notify "ytm-download: YouTube session expired / rate limited" \
        "Log in to YouTube Music again in the browser, then press Enter in the terminal to retry."
    if test "$NO_WAIT" = 1; or not isatty stdin
        err "Stopping. Refresh your login in the browser and re-run the script."
        exit 3
    end
    read -l -P (set_color -o yellow)"    Refresh your YouTube login in the browser, then press Enter to retry (q to quit): "(set_color normal) answer
    or exit 3 # EOF / ^D
    string match -qi 'q*' -- $answer; and exit 3
    return 0
end

# run_ytdlp LOG URL YTDLP_ARGS...
# Run yt-dlp in the background, stream its output (progress on one line) and
# kill it as soon as it reports expired cookies / rate limiting.
# Returns 0 (and sets BLOCK_LINE) if it was blocked, 1 otherwise.
function run_ytdlp --argument-names log url
    set -g BLOCK_LINE
    printf '' >$log
    yt-dlp $argv[3..] >$log 2>&1 &
    set -g YTDLP_PID $last_pid

    set -l tty 0
    isatty stdout; and set tty 1
    set -l in_progress 0
    set -l cols (math (_cfg COLUMNS 80) - 6)

    tail -n +1 -f --pid=$YTDLP_PID $log 2>/dev/null | while read -l line
        if test $tty = 1; and string match -qr '^\[download\]\s+[\d.]+%' -- $line
            printf '\r\e[K    %s' (string shorten -m $cols -- $line)
            set in_progress 1
            continue
        end
        test $in_progress = 1; and printf '\n'
        set in_progress 0

        if string match -qr '^ERROR:' -- $line
            echo (set_color red)"    $line"(set_color normal)
        else if string match -qr '^WARNING:' -- $line
            echo (set_color yellow)"    $line"(set_color normal)
        else if string match -qr '^\[download\] Downloading item' -- $line
            echo (set_color -o)"    $line"(set_color normal)
        else
            echo "    $line"
        end

        if is_block_line $line $url
            set -g BLOCK_LINE $line
            kill $YTDLP_PID 2>/dev/null
            break
        end
    end
    test $in_progress = 1; and printf '\n'
    wait $YTDLP_PID 2>/dev/null
    set -e YTDLP_PID
    test -n "$BLOCK_LINE"
end

# Symlink every mp3 in the music dir into DIR (flat, by file name), skipping existing ones.
function link_mp3s --argument-names dir
    mkdir -p "$dir"; or return 1
    set -l linked 0
    for mp3 in (find "$MUSIC_DIR" -type f -name '*.mp3')
        set -l name (path basename -- $mp3)
        set -l link (path normalize -- "$dir/$name")
        if not test -L "$link" -o -e "$link"
            ln -s "$mp3" "$link"; or continue
            set linked (math $linked + 1)
            info "linked: $name"
        end
    end
    ok "$linked new link(s) in "(path normalize -- $dir)
end

function cleanup --on-event fish_exit
    set -q YTDLP_PID; and kill $YTDLP_PID 2>/dev/null
    set -q TMP; and test -d "$TMP"; and rm -rf "$TMP"
end

# ── arguments ────────────────────────────────────────────────────────────────
set -l options h/help d/skip-download S/skip-sync G/genres p/playlists m/mp3 g/gta \
    'j/jobs=!_validate_int --min 1' U/no-update q/quiet n/no-wait
argparse $options -- $argv
or begin
    echo "Try '"(status basename)" --help'." >&2
    exit 2
end
if set -q _flag_help
    usage
    exit 0
end
set -q _flag_jobs; or set _flag_jobs 12
set -g NO_WAIT 0; set -q _flag_no_wait; and set NO_WAIT 1

if test (count $argv) -gt 0
    for url in $argv
        if not string match -q '*list=*' -- $url
            echo "Not a playlist URL (no list=...): $url" >&2
            exit 2
        end
    end
    set PLAYLISTS $argv
end

set -l do_download 1;  set -q _flag_skip_download;  and set do_download 0
set -l do_genres 0;    set -q _flag_genres;         and set do_genres 1
set -l do_playlists 0; set -q _flag_playlists;      and set do_playlists 1
set -l do_sync 1;      set -q _flag_skip_sync;      and set do_sync 0
set -l do_gta 0;       set -q _flag_gta;            and set do_gta 1
set -l do_mp3 $do_gta; set -q _flag_mp3;            and set do_mp3 1
set -g STEP_TOTAL (math $do_download + $do_genres + $do_playlists + $do_sync + $do_mp3 + $do_gta)

# ── preflight ────────────────────────────────────────────────────────────────
set -l need
test $do_download = 1 -o $do_playlists = 1; and set -a need yt-dlp
test $do_playlists = 1; and set -a need python3
test $do_sync = 1;      and set -a need rsync
test $do_mp3 = 1;       and set -a need ffmpeg
set -l missing
for cmd in $need
    command -q $cmd; or set -a missing $cmd
end
if test (count $missing) -gt 0
    echo (set_color brred)"Missing required commands: $missing"(set_color normal) >&2
    exit 1
end

# --genres needs python3 with mutagen; borrow one from nixpkgs if it isn't installed
set -g GENRES_PY "$(status dirname)/ytm-genres.py"
set -g PY_MUTAGEN
if test $do_genres = 1
    if not test -f "$GENRES_PY"
        echo (set_color brred)"Genre tagger not found: $GENRES_PY"(set_color normal) >&2
        exit 1
    end
    if command -q python3; and python3 -c 'import mutagen' 2>/dev/null
        set PY_MUTAGEN python3
    else if command -q nix
        set PY_MUTAGEN nix shell --impure --expr \
            'let p = (builtins.getFlake "nixpkgs").legacyPackages.${builtins.currentSystem}; in p.python3.withPackages (ps: [ ps.mutagen ])' \
            -c python3
    else
        echo (set_color brred)"--genres needs python3 with the 'mutagen' module"(set_color normal) >&2
        exit 1
    end
end

set -l cookie_path (string split -m1 ':' -- $COOKIE)[2]
if test $do_download = 1 -o $do_playlists = 1
    if test -z "$cookie_path"; or not test -f "$cookie_path/cookies.sqlite"
        echo (set_color brred)"No browser cookies found at '$cookie_path'. Set YTM_COOKIE (e.g. firefox:/path/to/profile)."(set_color normal) >&2
        exit 1
    end
    echo (set_color brblack)"Using cookies from $cookie_path"(set_color normal)
end

mkdir -p "$MUSIC_DIR" "$LOG_DIR"; or exit 1
touch "$ARCHIVE"; or exit 1
set -g TMP (mktemp -d -t ytm-download.XXXXXX); or exit 1

set -l run_start (date +%s)
set -l archive_before (count < "$ARCHIVE")
set -l n_playlists (count $PLAYLISTS)
set -l errored_playlists
set -l unavailable_archived 0

# ── download ─────────────────────────────────────────────────────────────────
if test $do_download = 1
    step "Downloading $n_playlists playlists"

    if not set -q _flag_no_update
        info "Updating yt-dlp..."
        yt-dlp -U 2>&1 | string replace -r '^' '    '
    end

    set -l ytdlp_args \
        -f bestaudio \
        --extract-audio \
        --audio-format opus \
        --audio-quality 0 \
        --cookies-from-browser "$COOKIE" \
        --embed-thumbnail \
        --convert-thumbnails jpg \
        --embed-metadata \
        --yes-playlist \
        --trim-filenames 200 \
        --sleep-interval 2 \
        --max-sleep-interval 5 \
        --download-archive "$ARCHIVE" \
        --replace-in-metadata "artist,album,title" "/" "-" \
        --replace-in-metadata "artist,album,title" "\"" ' ' \
        --output-na-placeholder Unknown \
        --match-filter "!is_live" \
        --ignore-errors \
        --newline \
        -o "$MUSIC_DIR/"'%(artist,uploader)s/%(album,webpage_url_domain)s/%(title).200s [%(id)s].%(ext)s'
    set -q _flag_quiet; or set -p ytdlp_args -v

    set -l i 0
    for url in $PLAYLISTS
        set i (math $i + 1)
        set -l log "$LOG_DIR/"(playlist_id $url)".log"
        echo
        echo (set_color -o)"  [$i/$n_playlists] $url"(set_color normal)

        while run_ytdlp $log $url $ytdlp_args $url
            handle_block $url $BLOCK_LINE
            echo (set_color -o)"  [$i/$n_playlists] retrying $url"(set_color normal)
        end
        set -g BLOCK_RETRIES 0

        # Permanently gone videos go into the archive so they aren't retried
        # every run. "try again later" is rate limiting: never archive that.
        set -l gone (string match -rvi 'try again later' <$log \
            | string match -rg '\[youtube\] ([A-Za-z0-9_-]+):.*(?:Video unavailable|Terms of Service|Community Guidelines)' \
            | sort -u)
        for id in $gone
            if not grep -qxF "youtube $id" "$ARCHIVE"
                echo "youtube $id" >>"$ARCHIVE"
                set unavailable_archived (math $unavailable_archived + 1)
                echo (set_color brred)"    archived unavailable: $id"(set_color normal)
            end
        end

        set -l n_err (string match -r '^ERROR:' <$log | count)
        if test $n_err -gt 0
            set -a errored_playlists $url
            warn "$n_err error(s), log: $log"
        else
            ok done
        end
    end
    step_done
end

# ── genres ───────────────────────────────────────────────────────────────────
# Before the sync and mp3 steps, so Navidrome and new mp3s get the genres too.
if test $do_genres = 1
    step "Tagging genres from MusicBrainz"
    $PY_MUTAGEN "$GENRES_PY" "$MUSIC_DIR" --cache "$LOG_DIR/genre-cache.json" --count $GENRE_COUNT
    or warn "genre tagging stopped early (status $status), it continues where it left off next run"
    step_done
end

# ── playlists (.m3u) ─────────────────────────────────────────────────────────
# Reads yt-dlp --dump-json lines, writes "<playlist title>.m3u" with paths
# relative to the music dir, in playlist order. Prints "found<TAB>total<TAB>file".
set -g M3U_PY '
import json, os, re, sys
dump, index, music_dir, fallback = sys.argv[1:5]
by_id = {}
with open(index, "rb") as f:
    for p in f.read().split(b"\0"):
        p = os.fsdecode(p)
        m = re.search(r"\[([A-Za-z0-9_-]+)\]\.opus$", p)
        if m:
            by_id.setdefault(m.group(1), os.path.relpath(p, music_dir))
title, total, entries = None, 0, []
with open(dump, encoding="utf-8") as f:
    for line in f:
        try:
            e = json.loads(line)
        except ValueError:
            continue
        total += 1
        title = title or e.get("playlist_title")
        if e.get("id") in by_id:
            entries.append(by_id[e["id"]])
if total == 0:
    sys.exit(2)
name = (title or fallback).replace("/", "-").strip() or fallback
out = os.path.join(music_dir, name + ".m3u")
with open(out + ".tmp", "w", encoding="utf-8") as f:
    f.write("#EXTM3U\n")
    f.writelines(e + "\n" for e in entries)
os.replace(out + ".tmp", out)
print(f"{len(entries)}\t{total}\t{out}")
'

if test $do_playlists = 1
    step "Writing $n_playlists .m3u playlists"
    find "$MUSIC_DIR" -type f -name '*.opus' -print0 >"$TMP/index"
    set -l i 0
    for url in $PLAYLISTS
        set i (math $i + 1)
        set -l id (playlist_id $url)
        set -l dump "$TMP/$id.json"
        echo "  [$i/$n_playlists] $url"

        while true
            yt-dlp --cookies-from-browser "$COOKIE" --yes-playlist --flat-playlist --dump-json \
                "$url" >"$dump" 2>"$TMP/$id.err"
            set -l bad
            for line in (cat "$TMP/$id.err")
                if is_block_line $line $url
                    set bad $line
                    break
                end
            end
            test -z "$bad"; and break
            handle_block $url $bad
        end
        set -g BLOCK_RETRIES 0

        set -l res (python3 -c "$M3U_PY" "$dump" "$TMP/index" "$MUSIC_DIR" "$id" | string split \t)
        if test (count $res) -eq 3
            ok "$res[3] ($res[1]/$res[2] tracks found locally)"
        else
            warn "couldn't read playlist, keeping the old .m3u"
            tail -n 3 "$TMP/$id.err" | string replace -r '^' '      ' >&2
            contains -- $url $errored_playlists; or set -a errored_playlists $url
        end
    end
    step_done
end

# ── sync to navidrome ────────────────────────────────────────────────────────
if test $do_sync = 1
    step "Syncing opus files and playlists to Navidrome"
    if not test -d "$NAVIDROME_DIR"
        warn "$NAVIDROME_DIR not found (server not mounted?), skipping sync"
    else
        rsync -a --human-readable --info=name1,progress2 \
            --include="*/" \
            --include="*.opus" \
            --include="*.m3u" \
            --exclude="*" \
            "$MUSIC_DIR/" \
            "$NAVIDROME_DIR"
        and ok synced
        or warn "rsync failed (status $status)"
    end
    step_done
end

# ── convert to mp3 ───────────────────────────────────────────────────────────
if test $do_mp3 = 1
    step "Converting new opus files to MP3"
    set -l todo
    for f in (find "$MUSIC_DIR" -type f -name '*.opus')
        test -e (string replace -r '\.opus$' '.mp3' -- $f); or set -a todo $f
    end
    if test (count $todo) -eq 0
        ok "nothing to convert"
    else
        info "converting "(count $todo)" file(s) with $_flag_jobs jobs"
        # write to .part first so an interrupted run never leaves a broken .mp3
        printf '%s\0' $todo | xargs -0 -n1 -P $_flag_jobs sh -c '
            out="${1%.opus}.mp3"
            if ffmpeg -nostdin -n -hide_banner -loglevel error -i "$1" \
                -c:a libmp3lame -q:a 2 -map_metadata 0:s:a:0 -id3v2_version 3 -f mp3 "$out.part"; then
                mv "$out.part" "$out" && echo "    converted: ${1##*/}"
            else
                rm -f "$out.part"; echo "    FAILED: $1" >&2
            fi' sh
        ok done
    end
    link_mp3s "$MUSIC_DIR_MP3"
    step_done
end

# ── link mp3s for GTA V ──────────────────────────────────────────────────────
if test $do_gta = 1
    step "Linking MP3s to GTA V Enhanced Self Radio"
    link_mp3s "$GTA_DIR"
    step_done
end

# ── summary ──────────────────────────────────────────────────────────────────
echo
echo (set_color -o green)"==> Done in "(fmt_secs (math (date +%s) - $run_start))(set_color normal)
if test $do_download = 1
    set -l new_tracks (math (count < "$ARCHIVE") - $archive_before - $unavailable_archived)
    info "new tracks: $new_tracks, unavailable archived: $unavailable_archived"
end
if test (count $errored_playlists) -gt 0
    warn "playlists with errors (logs in $LOG_DIR):"
    for url in $errored_playlists
        warn "  $url"
    end
end

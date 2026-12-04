#!/usr/bin/env python3
"""Fill in the GENRE tag of downloaded .opus files from MusicBrainz.

Used by ytm-download.fish --genres. Only files without a genre are touched,
and only the GENRE tag is written (cover art and other tags stay as they are).
A matching .mp3 next to the .opus gets the same genre if it has none.

Genres come from the album's MusicBrainz tags, falling back to the artist's,
filtered to MusicBrainz's official genre list. Lookups are cached, so every
artist/album is only fetched once (misses are retried after 30 days).

Needs: python3 with mutagen.
"""

import argparse
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

try:
    import mutagen
    from mutagen.oggopus import OggOpus
except ImportError:
    sys.exit("ytm-genres: python module 'mutagen' is required")

API = "https://musicbrainz.org/ws/2"
USER_AGENT = "ytm-download/1.0 ( personal music library script )"
MISS_TTL = 30 * 24 * 3600  # retry lookups that found nothing after 30 days
GENRE_LIST_TTL = 30 * 24 * 3600
UPPER = {"uk", "us", "edm", "idm", "ebm", "r&b", "dnb", "nyc", "ccm", "j-pop", "k-pop", "j-rock"}
LOWER = {"and", "of", "n", "the", "in"}


class MusicBrainz:
    def __init__(self, cache_path):
        self.cache_path = cache_path
        self.last = 0.0
        try:
            with open(cache_path, encoding="utf-8") as f:
                self.cache = json.load(f)
        except (OSError, ValueError):
            self.cache = {}
        for key in ("artists", "albums"):
            self.cache.setdefault(key, {})

    def save(self):
        tmp = self.cache_path + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(self.cache, f)
        os.replace(tmp, self.cache_path)

    def get(self, path, fmt="json", **params):
        params["fmt"] = fmt
        url = f"{API}/{path}?{urllib.parse.urlencode(params)}"
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        for attempt in range(5):
            wait = self.last + 1.1 - time.monotonic()  # MusicBrainz allows ~1 request/second
            if wait > 0:
                time.sleep(wait)
            self.last = time.monotonic()
            try:
                with urllib.request.urlopen(req, timeout=30) as r:
                    return json.load(r) if fmt == "json" else r.read().decode("utf-8")
            except urllib.error.HTTPError as e:
                if e.code not in (429, 500, 502, 503, 504):
                    raise
            except (urllib.error.URLError, TimeoutError, ValueError):
                pass
            time.sleep(2 ** attempt)
        raise RuntimeError(f"MusicBrainz unreachable: {url}")

    def genre_names(self):
        g = self.cache.get("genre_list")
        if not g or time.time() - g["t"] > GENRE_LIST_TTL:
            names = [n.strip() for n in self.get("genre/all", fmt="txt").splitlines() if n.strip()]
            if not names:
                raise RuntimeError("MusicBrainz returned an empty genre list")
            g = self.cache["genre_list"] = {"t": time.time(), "names": names}
        return set(g["names"])

    def _cached(self, table, key, fetch):
        hit = self.cache[table].get(key)
        if hit and (hit["tags"] or time.time() - hit["t"] < MISS_TTL):
            return hit
        hit = self.cache[table][key] = {"t": time.time(), **fetch()}
        return hit

    def artist(self, name):
        """-> {"id": mbid or None, "tags": [[name, count], ...]}"""
        def fetch():
            d = self.get("artist", query=f'artist:"{lucene(name)}"', limit=5)
            for a in d.get("artists", []):
                if a.get("score", 0) >= 90 and norm(a["name"]) == norm(name):
                    return {"id": a["id"], "tags": tags_of(a)}
            return {"id": None, "tags": []}
        return self._cached("artists", norm(name), fetch)

    def album(self, artist_id, title):
        def fetch():
            d = self.get("release-group", query=f'releasegroup:"{lucene(title)}" AND arid:{artist_id}', limit=5)
            for rg in d.get("release-groups", []):
                if rg.get("score", 0) >= 90 and norm(rg["title"]) == norm(title):
                    return {"tags": tags_of(rg)}
            return {"tags": []}
        return self._cached("albums", f"{artist_id}|{norm(title)}", fetch)


def lucene(s):
    return re.sub(r'([+\-&|!(){}\[\]^"~*?:\\/])', r"\\\1", s)


def norm(s):
    return re.sub(r"\W+", " ", s.casefold()).strip()


def tags_of(entity):
    return [[t["name"], t.get("count", 0)] for t in entity.get("tags", [])]


def pretty(genre):
    words = genre.split(" ")
    out = []
    for i, w in enumerate(words):
        if w in UPPER:
            out.append(w.upper())
        elif w in LOWER and i > 0:
            out.append(w)
        else:
            out.append("-".join(p[:1].upper() + p[1:] for p in w.split("-")))
    return " ".join(out)


def pick(tag_lists, valid, count):
    """First tag list that has real genres wins; top `count` by votes."""
    for tags in tag_lists:
        genres = sorted((t for t in tags if t[0] in valid and t[1] > 0), key=lambda t: -t[1])
        if genres:
            return [pretty(g[0]) for g in genres[:count]]
    return []


def first(tags, key):
    v = tags.get(key)
    return v[0].strip() if v and v[0].strip() else ""


def fmt_eta(seconds):
    m, s = divmod(int(seconds), 60)
    h, m = divmod(m, 60)
    return f"{h}h{m:02d}m" if h else f"{m}m{s:02d}s"


def set_mp3_genre(opus_path, genre):
    mp3 = opus_path[: -len(".opus")] + ".mp3"
    if not os.path.exists(mp3):
        return
    try:
        f = mutagen.File(mp3, easy=True)
        if f is None:
            return
        if f.tags is None:
            f.add_tags()
        if not f.get("genre"):
            f["genre"] = genre
            f.save()
    except Exception as e:  # never fail the run over an mp3 copy
        print(f"      ! couldn't tag {os.path.basename(mp3)}: {e}", file=sys.stderr)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("music_dir")
    ap.add_argument("--cache", required=True, help="JSON file for cached MusicBrainz lookups")
    ap.add_argument("--count", type=int, default=2, help="max genres per track (default: 2)")
    ap.add_argument("--separator", default="; ", help="joins multiple genres (default: '; ')")
    args = ap.parse_args()

    todo = []
    for root, _, files in os.walk(args.music_dir):
        for name in files:
            if name.endswith(".opus"):
                path = os.path.join(root, name)
                try:
                    f = OggOpus(path)
                except Exception as e:
                    print(f"    ! unreadable, skipped: {path}: {e}", file=sys.stderr)
                    continue
                if first(f.tags, "genre"):
                    continue
                todo.append((path, f))

    if not todo:
        print("    ✓ every track already has a genre")
        return 0

    mb = MusicBrainz(args.cache)
    found = 0
    try:
        valid = mb.genre_names()
        print(f"    looking up genres for {len(todo)} track(s)")
        start = time.monotonic()
        for i, (path, f) in enumerate(todo, 1):
            artist = first(f.tags, "artist").split(", ")[0]
            album = first(f.tags, "album")
            title = first(f.tags, "title") or os.path.basename(path)
            genres = []
            if artist and artist != "Unknown":
                a = mb.artist(artist)
                lists = []
                if a["id"] and album and album != "Unknown":
                    lists.append(mb.album(a["id"], album)["tags"])
                lists.append(a["tags"])
                genres = pick(lists, valid, args.count)

            elapsed = time.monotonic() - start
            eta = fmt_eta(elapsed / i * (len(todo) - i))
            label = f"    [{i}/{len(todo)}, ETA {eta}] {artist or '?'} - {title}"
            if genres:
                genre = args.separator.join(genres)
                f.tags["genre"] = [genre]
                f.save()
                set_mp3_genre(path, genre)
                found += 1
                print(f"{label}: \033[32m{genre}\033[0m", flush=True)
            else:
                print(f"{label}: \033[90mno genre found\033[0m", flush=True)
            if i % 25 == 0:
                mb.save()
    except KeyboardInterrupt:
        print("\n    interrupted, progress saved", file=sys.stderr)
        return 130
    except RuntimeError as e:
        print(f"    ✗ {e}", file=sys.stderr)
        return 1
    finally:
        mb.save()

    print(f"    ✓ tagged {found}/{len(todo)} track(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Copy a static font under a new family name.

Usage: rename-font.py SRC DST FAMILY

Ardia's UI (GPUI) matches font family names literally, ignoring fontconfig
aliases, so the only way to give it SF Pro / Cascadia is fonts that really
carry the names it looks for (see default.nix). Weight and style stay as the
source declares them (OS/2 usWeightClass, fsSelection).
"""
import sys

from fontTools.ttLib import TTFont

src, dst, family = sys.argv[1:4]
font = TTFont(src)
name = font["name"]

# Style as the source names it: typographic subfamily (17) if present,
# else the legacy subfamily (2)
style = (name.getDebugName(17) or name.getDebugName(2) or "Regular").strip()
ribbi = style in ("Regular", "Italic", "Bold", "Bold Italic")
legacy_family = family if ribbi else f"{family} {style}"
legacy_style = style if ribbi else ("Italic" if "Italic" in style else "Regular")
ps_name = f"{family.lstrip('.')}-{style}".replace(" ", "")

new = {
    1: legacy_family,
    2: legacy_style,
    3: f"ardia-renamed:{ps_name}",
    4: f"{family} {style}",
    6: ps_name,
    16: family,
    17: style,
}
for record in list(name.names):
    if record.nameID in new or record.nameID in (18, 21, 22):
        name.removeNames(nameID=record.nameID)
for name_id, value in new.items():
    name.setName(value, name_id, 3, 1, 0x409)  # Windows, Unicode BMP, en-US
    name.setName(value, name_id, 1, 0, 0)  # Mac, Roman, English

font.save(dst)

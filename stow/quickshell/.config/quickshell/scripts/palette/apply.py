"""Use Caelestia's generator for this shell without re-theming unrelated apps."""
import json
import subprocess
import sys
from pathlib import Path

from caelestia.utils.paths import (
    compute_hash, wallpaper_path_path, wallpaper_thumbnail_path, wallpapers_cache_dir,
)
from caelestia.utils.scheme import get_scheme, get_scheme_modes
from caelestia.utils.wallpaper import get_colours_for_wall, get_thumb

scheme = get_scheme()
action, value, *rest = sys.argv[1:]
if action == "preview":
    print(json.dumps(get_colours_for_wall(Path(value), no_smart=True)))
elif action in ("sync", "wallpaper"):
    wall = Path(value).resolve(strict=True)
    thumb = get_thumb(wall, wallpapers_cache_dir / compute_hash(wall))
    if action == "wallpaper":
        subprocess.run(["awww", "img", str(wall)], check=True)
    wallpaper_path_path.parent.mkdir(parents=True, exist_ok=True)
    wallpaper_path_path.write_text(str(wall))
    wallpaper_thumbnail_path.unlink(missing_ok=True)
    wallpaper_thumbnail_path.symlink_to(thumb)
    if scheme.name == "dynamic":
        scheme.update_colours()
elif action == "scheme":
    scheme.name = value
    scheme.flavour = rest[0]
elif action == "variant":
    scheme.variant = value
elif action == "mode":
    if value not in get_scheme_modes():
        scheme.name = "dynamic"
    scheme.mode = value
else:
    raise ValueError(action)

#!/usr/bin/env python3
"""Render park images into the app and rebuild the manifest the app reads.

    python3 design/ballpark/render_parks.py              # every park in parks/
    python3 design/ballpark/render_parks.py gocheok      # only the named parks
    python3 design/ballpark/render_parks.py --day daejeon   # also render the daylight version

Needs `blender` on PATH and macOS `sips`. Per park this writes, into the app's Resources:

    ballpark-<key>.heic           night game over a plain sky color
    ballpark-<key>-day.heic       daylight version (only with --day)
    ballpark-<key>-ground.heic    mask: white = park and surroundings, black = sky
    ballpark-<key>-seats-first.heic / -seats-third.heic
                                  masks of the spectators in the first- and third-base stands

High-quality JPEG originals of each are kept in design/ballpark/renders (not bundled), so the app
images can be re-encoded later without rendering again.

    python3 design/ballpark/render_parks.py --unbundle goyang   # take a park's images out of the app
    python3 design/ballpark/render_parks.py --bundle goyang     # put them back, without rendering

Images taken out of the app are kept in design/ballpark/renders/unbundled.

`ballparks.json` lists, per park, its venue names, fence, scoreboard screens, home side, and which of these exist.
"""

import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
PARKS = ROOT / "design/ballpark/parks"
SCRIPT = ROOT / "design/ballpark/build_ballpark.py"
RESOURCES = ROOT / "Packages/BaseballLiveKRFeatures/Sources/BaseballLiveKRFeatures/Resources"
FENCES = ROOT / "design/ballpark/fences.json"


def blender(config: pathlib.Path, out: str, *extra: str) -> None:
    subprocess.run(
        ["blender", "--background", "--factory-startup", "--python", str(SCRIPT), "--",
         # Rendered at 1.5x and scaled down, which keeps thousands of small seats crisp.
         "--out", out, "--park", str(config), "--width", "3600", "--height", "2025", "--samples", "256", *extra],
        check=True, stdout=subprocess.DEVNULL,
    )


ORIGINALS = ROOT / "design/ballpark/renders"


def to_jpeg(source: str, name: str, quality: int = 82) -> None:
    """Write the app's HEIC image, and keep a high-quality JPEG original under design/ballpark/renders."""
    ORIGINALS.mkdir(exist_ok=True)
    original = ORIGINALS / name
    subprocess.run(
        ["sips", "--resampleWidth", "2400", "-s", "format", "jpeg", "-s", "formatOptions", "92",
         source, "--out", str(original)],
        check=True, stdout=subprocess.DEVNULL,
    )
    subprocess.run(
        ["sips", "-s", "format", "heic", "-s", "formatOptions", str(min(quality, 72)),
         str(original), "--out", str(RESOURCES / name.replace(".jpg", ".heic"))],
        check=True, stdout=subprocess.DEVNULL,
    )


def render(config: pathlib.Path, day: bool) -> None:
    park = json.loads(config.read_text())
    key = park["key"]
    # Under a dome there is no daylight version: the lighting is the same at any hour.
    day = day and park.get("roof", {}).get("type") != "dome"
    with tempfile.TemporaryDirectory() as out:
        blender(config, out, "--masks")
        to_jpeg(f"{out}/ballpark-flat.png", f"ballpark-{key}.jpg")
        to_jpeg(f"{out}/ground.png", f"ballpark-{key}-ground.jpg", 90)
        to_jpeg(f"{out}/seats-first.png", f"ballpark-{key}-seats-first.jpg", 70)
        to_jpeg(f"{out}/seats-third.png", f"ballpark-{key}-seats-third.jpg", 70)
        # Fence distances and wall heights by angle, for drawing batted balls in the app.
        fences = json.loads(FENCES.read_text()) if FENCES.exists() else {}
        fences[key] = json.loads(pathlib.Path(out, "anchors.json").read_text())["park"]
        FENCES.write_text(json.dumps(fences, ensure_ascii=False, indent=1, sort_keys=True) + "\n")
    if day:
        with tempfile.TemporaryDirectory() as out:
            blender(config, out, "--time", "day")
            to_jpeg(f"{out}/ballpark-flat.png", f"ballpark-{key}-day.jpg")
    print("rendered", key)


# Size and place of the main scoreboard when a park's file leaves them out; the same as in build_ballpark.py.
DEFAULT_BOARD = {"angle": 0.0, "width": 54.0, "height": 16.5, "setback": 32.0, "base": 15.75}


def live_screens(park: dict, fence: list[list[float]]) -> list[dict]:
    """Where the park's scoreboard screens stand, for the app to draw the game on. In meters from home plate.

    A board's "live" is the share of its height the camera sees, from the top down (default all of it):
    seats or the batter's eye can hide the bottom. 0 leaves the rendered picture as it is.
    """
    screens = []
    for board in [{**DEFAULT_BOARD, **park.get("board", {})}, *park.get("extraBoards", [])]:
        live = board.get("live", 1.0)
        if live <= 0:
            continue
        angle = board["angle"]
        after = next((i for i, point in enumerate(fence) if point[0] >= angle and i > 0), len(fence) - 1)
        (a0, d0, _), (a1, d1, _) = fence[after - 1], fence[after]
        distance = d0 + (d1 - d0) * (angle - a0) / (a1 - a0) + board["setback"]
        top = board["base"] + board["height"]
        screen = {
            "angle": angle, "distance": round(distance, 2), "width": board["width"],
            "bottom": round(top - board["height"] * live, 2), "top": round(top, 2)
        }
        # A stretch at one end that shows further down, where a railing in front stops short.
        if corner := board.get("liveCorner"):
            edge, inner = board["width"] / 2, board["width"] * (0.5 - corner["width"])
            left, right = (inner, edge) if corner["side"] > 0 else (-edge, -inner)
            screen["corner"] = {
                "left": round(left, 2), "right": round(right, 2), "bottom": round(top - board["height"] * corner["live"], 2)
            }
        screens.append(screen)
    return screens


def write_manifest() -> None:
    fences = json.loads(FENCES.read_text()) if FENCES.exists() else {}
    parks = []
    for config in sorted(PARKS.glob("*.json")):
        park = json.loads(config.read_text())
        key = park["key"]
        if not (RESOURCES / f"ballpark-{key}.heic").exists():
            continue
        entry = {"key": key, "venues": park.get("venues", [])}
        # Optional yyyyMMdd bounds, for a venue name that moves to a different park.
        for bound in ("validFrom", "validUntil"):
            if park.get(bound):
                entry[bound] = park[bound]
        # Which side the home crowd sits on: "first" or "third".
        entry["homeSide"] = park.get("homeSide", "first")
        # For a park two clubs share: {"LG": "third", "OB": "first"}.
        if park.get("homeSideByTeam"):
            entry["homeSideByTeam"] = park["homeSideByTeam"]
        entry["usesOpenStreetMap"] = any("OpenStreetMap" in source for source in park.get("sources", []))
        entry["hasDay"] = (RESOURCES / f"ballpark-{key}-day.heic").exists()
        entry["hasLayers"] = (RESOURCES / f"ballpark-{key}-ground.heic").exists()
        if key in fences:
            entry["dome"] = fences[key]["dome"]
            entry["fence"] = fences[key]["fence"]      # [[angle, distance, wallHeight], ...]
            entry["screens"] = live_screens(park, entry["fence"])
        parks.append(entry)
    (RESOURCES / "ballparks.json").write_text(json.dumps({"parks": parks}, ensure_ascii=False, indent=1) + "\n")
    print("manifest:", ", ".join(park["key"] for park in parks))


UNBUNDLED = ORIGINALS / "unbundled"


def move_images(keys: set[str], source: pathlib.Path, target: pathlib.Path) -> None:
    target.mkdir(parents=True, exist_ok=True)
    for key in sorted(keys):
        images = [path for path in source.glob(f"ballpark-{key}*.heic")
                  if path.stem == f"ballpark-{key}" or path.stem.startswith(f"ballpark-{key}-")]
        if not images:
            print(f"{key}: nothing to move in {source}")
        for image in images:
            image.rename(target / image.name)


def main() -> None:
    arguments = sys.argv[1:]
    day = "--day" in arguments
    wanted = {argument for argument in arguments if not argument.startswith("--")}
    configs = sorted(PARKS.glob("*.json"))
    unknown = wanted - {config.stem for config in configs}
    if unknown:
        sys.exit(f"no park config for: {', '.join(sorted(unknown))}")
    if "--unbundle" in arguments or "--bundle" in arguments:
        if "--unbundle" in arguments:
            move_images(wanted, RESOURCES, UNBUNDLED)
        else:
            move_images(wanted, UNBUNDLED, RESOURCES)
        write_manifest()
        return
    if wanted or "--all" in arguments:
        for config in configs:
            if not wanted or config.stem in wanted:
                render(config, day)
    write_manifest()


if __name__ == "__main__":
    main()

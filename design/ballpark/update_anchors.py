#!/usr/bin/env python3
"""Copy the camera values from an anchors.json (written by build_ballpark.py) into the Swift constants.

    python3 design/ballpark/update_anchors.py <dir with anchors.json>

Run it whenever the camera or the infield geometry in build_ballpark.py changes.
"""

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ROOT / "Packages/BaseballLiveKRFeatures/Sources/BaseballLiveKRFeatures/GameDetail"

anchors = json.loads(pathlib.Path(sys.argv[1], "anchors.json").read_text())


def point(values):
    return f"CGPoint(x: {values[0]}, y: {values[1]})"


def ring(name):
    entry = anchors["rings"][name]
    return f"Ring(center: {point(entry['center'])}, size: CGSize(width: {entry['size'][0]}, height: {entry['size'][1]}))"


path = SOURCES / "LiveBallparkAnchors.swift"
text = path.read_text()
text = re.sub(r"static let home = CGPoint\([^)]*\)", f"static let home = {point(anchors['home'])}", text)
text = re.sub(r"static let pitcherHead = CGPoint\([^)]*\)", f"static let pitcherHead = {point(anchors['pitcherHead'])}", text)
for name in ("first", "second", "third"):
    text = re.sub(rf"(case \.{name}:\n\s+)Ring\(.*\)\)", lambda m, name=name: m.group(1) + ring(name), text)
path.write_text(text)

path = SOURCES / "LiveBallparkScene.swift"
text = path.read_text()
rows = [anchors["projection"][i:i + 4] for i in range(0, 16, 4)]
body = ",\n".join("        " + ", ".join(repr(value) for value in row) for row in rows)
text = re.sub(r"(private static let m: \[Double\] = \[\n).*?(\n    \])", lambda m: m.group(1) + body + m.group(2), text, flags=re.S)
path.write_text(text)
print("updated anchors and projection")

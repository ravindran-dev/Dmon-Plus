#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Build the Dmon Plus icons from the Dmon lion: make-icons.py /path/to/Dmon

Needs rsvg-convert. Run it again when the Dmon logo changes.
"""
import re
import subprocess
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
source = (Path(sys.argv[1]) / "assets/brand/svg/dmon-mark-small.svg").read_text()
lion = "\n".join(re.findall(r"<path\b[^>]*/>", source))
assert lion, "The Dmon mark holds no paths"
TILE, LIME = "#101419", "#C0F84C"


def art(cx, cy, size):
    """The lion with a phone in front of its lower right corner. The square is centred on cx, cy."""
    k = size / 100
    return f"""<g transform="translate({cx} {cy}) scale({k:.5f})">
    <g transform="translate(-5 -3) scale(.0735)">{lion}</g>
    <rect x="16" y="1" width="28" height="47" rx="8" fill="{TILE}"/>
    <rect x="19" y="4" width="22" height="41" rx="5.5" fill="{LIME}"/>
    <rect x="22" y="8.5" width="16" height="28" rx="2" fill="{TILE}"/>
    <path d="M27.5 41h5" stroke="{TILE}" stroke-width="2.4" stroke-linecap="round"/>
  </g>"""


def svg(body):
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" role="img" aria-label="Dmon Plus">
  <title>Dmon Plus</title>
  {body}
</svg>
"""


def png(name, text, pixels):
    subprocess.run(["rsvg-convert", "-w", str(pixels), "-h", str(pixels), "-o", str(here / name)],
                   input=text.encode(), check=True)


tile = svg(f'<rect x="3" y="3" width="90" height="90" rx="21" fill="{TILE}"/>\n  ' + art(48, 48, 82))
# The desktop icon (tray, launcher, window) has no tile; the phone's launcher picture keeps it.
(here / "dmon-plus.svg").write_text(svg(art(48, 48, 96)))
png("dmon-plus.png", tile, 192)
# Android masks the outer third of an adaptive icon, so the art stays inside the middle.
png("dmon-plus-foreground.png", svg(art(48, 48, 50)), 432)

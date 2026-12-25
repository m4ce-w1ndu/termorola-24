#!/usr/bin/env python3
"""LineageOS 24's setup wizard opens with a Lottie animation instead of @drawable/logo. Wrap the
Termorola welcome art (light and night) in one, so every layout that plays it shows our art.
The PNG is enlarged without smoothing first: Lottie filters images and would blur the pixel art.

Usage: scripts/mkwelcome.py <setup wizard overlay res dir>
"""
import base64, io, json, os, sys
from PIL import Image

SCALE = 3
res = sys.argv[1]
for src, dst in (("drawable-nodpi", "raw"), ("drawable-night-nodpi", "raw-night")):
    im = Image.open(os.path.join(res, src, "termorola_welcome.png")).convert("RGBA")
    im = im.resize((im.width * SCALE, im.height * SCALE), Image.NEAREST)
    w, h = im.size
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    still = lambda v: {"a": 0, "k": v}
    anim = {"v": "5.7.0", "fr": 60, "ip": 0, "op": 150, "w": w, "h": h, "nm": "termorola_welcome",
            "ddd": 0,
            "assets": [{"id": "art", "w": w, "h": h, "u": "", "e": 1,
                        "p": "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()}],
            "layers": [{"ddd": 0, "ind": 1, "ty": 2, "nm": "art", "refId": "art", "sr": 1,
                        "ks": {"o": still(100), "r": still(0), "p": still([w / 2, h / 2, 0]),
                               "a": still([w / 2, h / 2, 0]), "s": still([100, 100, 100])},
                        "ao": 0, "ip": 0, "op": 150, "st": 0, "bm": 0}],
            "markers": []}
    os.makedirs(os.path.join(res, dst), exist_ok=True)
    out = os.path.join(res, dst, "lottie_welcome.json")
    with open(out, "w") as f:
        json.dump(anim, f, separators=(",", ":"))
    print(out, w, h, os.path.getsize(out), "bytes")

"""Checks a banner SVG against the motion contract: first in its CSS, then in
real browsers, through an <img>, as a README shows it.

    uv run --no-project --with playwright --with pillow python verify.py <banner.svg> [motion_end]

Needs Playwright's Chromium and Firefox, installed by the same Playwright version:
`uv run --no-project --with playwright python -m playwright install chromium firefox`.

  css       no animation runs forever, and every animation is declared inside
            @media (prefers-reduced-motion: no-preference)
  loads     the browser decodes the SVG as an image (a broken image gives
            identical blank frames, which would pass the other checks)
  static    with the browser's own reduced-motion setting (Chromium's
            --force-prefers-reduced-motion, Firefox's ui.prefersReducedMotion),
            frames at 0.3 s and 2 s equal the finished frame
  stops     with motion allowed, five frames from motion_end (default 4.95 s)
            to 1.6 s later are identical: nothing moves after the limit
  animates  with motion allowed, an early frame differs (only a warning: a
            static banner passes too)

Playwright's page-level emulation (reduced_motion=) does not reach an <img>
document, so it cannot test the reduced-motion rule; the browser-level settings
above can. Screenshots go to a new temporary folder, printed first.
Exit 0 when every check passes, 1 otherwise.
"""
import pathlib
import re
import sys
import tempfile
import time

from PIL import Image, ImageChops
from playwright.sync_api import sync_playwright

src = pathlib.Path(sys.argv[1]).resolve()
if not src.is_file():
    sys.exit(f"verify: no file at {src}")
end = float(sys.argv[2]) if len(sys.argv) > 2 else 4.95
outdir = pathlib.Path(tempfile.mkdtemp(prefix="banner-verify-"))
print(f"screenshots: {outdir}")
page = outdir / "banner.html"
page.write_text(f'<body style="margin:0;background:#0d1117"><img src="{src.as_uri()}" width="1012"></body>')

# A blinking cursor is about 100 pixels, so the frames must be all but identical.
TOLERANCE = 10
ok = True


def report(passed, what):
    global ok
    print(f"{'ok  ' if passed else 'FAIL'} {what}")
    ok &= passed


# The CSS: every animation inside the no-preference block, none infinite.
text = src.read_text(encoding="utf-8")
css = "".join(re.findall(r"<style[^>]*>(.*?)</style>", text, re.S))
gated = ""
m = re.search(r"@media\s*\(\s*prefers-reduced-motion\s*:\s*no-preference\s*\)\s*\{", css)
if m:
    depth, i = 1, m.end()
    while i < len(css) and depth:
        depth += {"{": 1, "}": -1}.get(css[i], 0)
        i += 1
    gated, css = css[m.end():i - 1], css[:m.start()] + css[i:]
loose = re.findall(r"animation(?:-name)?\s*:", css) + re.findall(r'style="[^"]*animation(?:-name)?\s*:', text)
report(not re.search(r"\binfinite\b", text), "css: no animation runs forever")
report(not loose, "css: every animation is inside @media (prefers-reduced-motion: no-preference)"
       + (f" ({len(loose)} outside)" if loose else ""))


def diff(a, b):
    """The number of pixels that differ between two screenshots."""
    d = ImageChops.difference(Image.open(a).convert("RGB"), Image.open(b).convert("RGB")).convert("L")
    return d.point(lambda v: 255 if v > 24 else 0).histogram()[255]


def shots(browser, name, times):
    pg = browser.new_page(viewport={"width": 1012, "height": 320})
    pg.goto(page.as_uri())
    loaded = pg.evaluate("document.images[0].decode().then(() => document.images[0].naturalWidth > 0, () => false)")
    start, files = time.time(), []
    for at in times:
        time.sleep(max(0, at - (time.time() - start)))
        f = outdir / f"{name}-{at:g}.png"
        pg.screenshot(path=str(f))
        files.append(f)
    pg.close()
    return loaded, files


with sync_playwright() as p:
    for name, launcher, reduce_kw in (
        ("chromium", p.chromium, dict(args=["--force-prefers-reduced-motion"])),
        ("firefox", p.firefox, dict(firefox_user_prefs={"ui.prefersReducedMotion": 1})),
    ):
        try:
            br = launcher.launch(**reduce_kw)
        except Exception as e:
            report(False, f"{name}: cannot launch: {str(e).splitlines()[0]}")
            continue
        v = f"{name} {br.version}"
        loaded, (r0, r2) = shots(br, f"{name}-reduce", [0.3, 2.0])
        br.close()
        report(loaded, f"{v} loads: the SVG decodes as an image")
        if not loaded:
            continue
        br = launcher.launch()
        times = [0.3] + [round(end + 0.1 + k * 0.4, 2) for k in range(5)]
        _, (early, *late) = shots(br, f"{name}-motion", times)
        br.close()

        static = max(diff(r0, late[0]), diff(r2, late[0]))
        moving = max(diff(late[0], f) for f in late[1:])
        report(static <= TOLERANCE, f"{v} static: reduced motion shows the finished frame at once ({static} pixels differ)")
        report(moving <= TOLERANCE, f"{v} stops: nothing moves from {end}s on ({moving} pixels differ)")
        d = diff(early, late[0])
        print(f"{'ok  ' if d > TOLERANCE else 'warn'} {v} animates: {d} pixels differ in an early frame")
sys.exit(0 if ok else 1)

"""Writes a README banner: a self-contained SVG with a wordmark, a tagline and a
terminal that types a real transcript.

    uv run --with fonttools python banner.py <spec.json> <out.svg>

Every letter is a vector path taken from a TrueType font, so the banner looks
the same for every reader, whatever fonts they have. The SVG has no script, no
external reference and no web font, so GitHub and other renderers show it as an
image.

Motion contract: the finished frame is what shows without animation. Motion runs
only under prefers-reduced-motion: no-preference, and every animation runs a
fixed number of times and stops by MOTION_END seconds. A renderer that does not
animate, and a reader who asked for less motion, see the finished terminal.

The spec is JSON (see assets/spec.example.json):

    title       the wordmark, e.g. "justz"
    prompt      drawn before the title in the accent colour, e.g. "$" ("" for none)
    tagline     one short line under the title, under 40 characters
    label       the accessible name: say what the terminal shows
    window      the terminal's title bar text
    transcript  a text file in the spec's directory or below it: real output, abridged
                (optional with "motion": false, for a banner with no terminal).
                A line starting "$ " is a command and is typed; a blank line is
                a short gap; a line of box-drawing dashes is drawn as a rule.
    styles      [{"match": regex, "color": name}], first match wins, for output
                lines; names are the keys of colors
    colors      bg panel line fg dim accent accent2 accent3 (all optional)
    motion      true (default) or false for a static banner. With motion, a
                command types at 0.06 s a character (faster past 25, at most
                1.5 s) and an output line takes 0.08 s; it all must end by 3.95 s
    fonts       {"regular": path, "bold": path} to .ttf files (optional; the
                default is DejaVu Sans Mono from FONT_DIR or the Debian path)

It fails, rather than draws something wrong, when a character is missing from
the font, a line does not fit, or the transcript is too long to finish in time.

The default font is DejaVu Sans Mono, under the DejaVu fonts license
(https://dejavu-fonts.github.io/License.html). Record the font, its version and
its license here when a project uses another one.
"""
import hashlib
import json
import os
import re
import sys
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

W, H = 1280, 400
MOTION_END = 4.95  # WCAG 2.2.2: motion that starts on its own stops within 5 s
COLORS = dict(bg="#07090d", panel="#0d1117", line="#1b2330", fg="#e6edf3",
              dim="#7d8896", accent="#38f5b0", accent2="#5b8cff", accent3="#c084fc")


COLOR = re.compile(r"^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$")
BAD_CHARS = re.compile("[\x00-\x08\x0b\x0c\x0e-\x1f]")


def die(msg):
    sys.exit(f"banner: {msg}")


class Font:
    def __init__(self, path):
        if not os.path.exists(path):
            die(f"no font at {path}: set fonts in the spec, or FONT_DIR")
        self.f = TTFont(path)
        self.gs = self.f.getGlyphSet()
        self.cmap = self.f.getBestCmap()
        self.upm = self.f["head"].unitsPerEm
        self.adv = self.f["hmtx"]["M"][0]  # monospace: one advance for all
        self.name = os.path.basename(path)

    def path(self, text, x, y, size):
        """The outline of text with its baseline at (x, y), size in px."""
        missing = sorted({c for c in text if c != " " and ord(c) not in self.cmap})
        if missing:
            die(f"{self.name} has no glyph for {''.join(missing)!r} in {text!r}: "
                "use a font that covers it, or change the text")
        s = size / self.upm
        pen = SVGPathPen(self.gs, ntos=lambda v: f"{v:.1f}".rstrip("0").rstrip("."))
        cx = x
        for ch in text:
            if ch != " ":
                self.gs[self.cmap[ord(ch)]].draw(TransformPen(pen, (s, 0, 0, -s, cx, y)))
            cx += self.adv * s
        return pen.getCommands()

    def width(self, text, size):
        return len(text) * self.adv * size / self.upm


def main(spec_path, out_path):
    spec = json.load(open(spec_path, encoding="utf-8"))
    motion = spec.get("motion", True)
    for key in ("title", "tagline", "label") + (("transcript",) if motion else ()):
        if not spec.get(key):
            die(f"the spec has no {key}")
    C = {**COLORS, **spec.get("colors", {})}
    for k, v in C.items():
        if not isinstance(v, str) or not COLOR.match(v):
            die(f"colors.{k} is {v!r}: use #rgb or #rrggbb")
    if BAD_CHARS.search(spec["label"]):
        die("the label has a control character")
    fdir = os.environ.get("FONT_DIR", "/usr/share/fonts/truetype/dejavu")
    fonts = spec.get("fonts", {})
    reg = Font(fonts.get("regular", os.path.join(fdir, "DejaVuSansMono.ttf")))
    bold = Font(fonts.get("bold", os.path.join(fdir, "DejaVuSansMono-Bold.ttf")))
    styles = [(re.compile(s["match"]), C[s["color"]]) for s in spec.get("styles", [])]
    lines, digest = [], ""
    if spec.get("transcript"):
        base = os.path.dirname(os.path.abspath(spec_path))
        tpath = os.path.abspath(os.path.join(base, spec["transcript"]))
        # A spec from somebody else must not make the banner show a file from elsewhere on the machine.
        if os.path.commonpath([base, tpath]) != base:
            die("the transcript must lie in the directory of the spec, or below it")
        raw = open(tpath, "rb").read()
        digest = hashlib.sha256(raw).hexdigest()
        lines = raw.decode("utf-8").rstrip("\n").split("\n")

    out = []
    add = out.append
    esc = lambda s: s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")
    if digest:
        # A drift check can compare this with the transcript, so CI fails when
        # the transcript changed and the SVG was not regenerated.
        add(f"<!-- transcript sha256:{digest} -->")
    add(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="{esc(spec["label"])}">')
    style_at = len(out)
    add(f"""<defs>
<linearGradient id="word" x1="0" x2="1"><stop offset="0" stop-color="{C['accent']}"/><stop offset=".5" stop-color="{C['accent2']}"/><stop offset="1" stop-color="{C['accent3']}"/></linearGradient>
<linearGradient id="shine" x1="0" x2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff" stop-opacity=".55"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
<radialGradient id="g1" cx=".12" cy=".1" r=".6"><stop offset="0" stop-color="{C['accent']}" stop-opacity=".22"/><stop offset="1" stop-color="{C['accent']}" stop-opacity="0"/></radialGradient>
<radialGradient id="g2" cx=".95" cy="1" r=".7"><stop offset="0" stop-color="{C['accent3']}" stop-opacity=".22"/><stop offset="1" stop-color="{C['accent3']}" stop-opacity="0"/></radialGradient>
<pattern id="grid" width="32" height="32" patternUnits="userSpaceOnUse"><path d="M32 0H0V32" fill="none" stroke="{C['line']}" opacity=".55"/></pattern>
<clipPath id="card"><rect width="{W}" height="{H}" rx="22"/></clipPath>
<filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="18"/></filter>
</defs>""")
    add('<g clip-path="url(#card)">')
    add(f'<rect width="{W}" height="{H}" fill="{C["bg"]}"/>')
    add(f'<rect width="{W}" height="{H}" fill="url(#grid)"/>')
    add(f'<rect class="glow" width="{W}" height="{H}" fill="url(#g1)"/>')
    add(f'<rect class="glow" width="{W}" height="{H}" fill="url(#g2)" style="animation-delay:.8s"/>')

    # Wordmark: the prompt, then the title in the gradient, sized to fit the left half.
    wx, wy = 64, 190
    head = (spec.get("prompt", "") + " " if spec.get("prompt") else "") + spec["title"]
    ws = min(92, 520 / max(1, len(head)) / (bold.adv / bold.upm))
    if spec.get("prompt"):
        add(f'<path d="{bold.path(spec["prompt"], wx, wy, ws)}" fill="{C["accent"]}"/>')
    word = bold.path(spec["title"], wx + bold.width(head[: len(head) - len(spec["title"])], ws), wy, ws)
    add(f'<path d="{word}" fill="url(#word)"/>')
    add(f'<defs><clipPath id="wordclip"><path d="{word}"/></clipPath></defs>')
    add(f'<g clip-path="url(#wordclip)"><rect class="sheen" x="{wx}" y="{wy - ws:.0f}" width="160" height="{ws * 1.3:.0f}" fill="url(#shine)" opacity=".5"/></g>')
    if reg.width(spec["tagline"], 22) > 540:
        die(f"the tagline is {len(spec['tagline'])} characters: keep it under {int(540 / reg.width('M', 22))}")
    add(f'<path d="{reg.path(spec["tagline"], wx + 4, wy + 52, 22)}" fill="{C["dim"]}"/>')
    add(f'<rect x="{wx + 4}" y="{wy + 76}" width="64" height="3" rx="1.5" fill="url(#word)"/>')

    t = 0.0
    if lines:
        # Terminal window: as tall as its content, centred, at most 332.
        size, lh = 13.5, 19.5

        def advance(text):
            if not text.strip():
                return lh * 0.55
            return lh * 0.6 if text.strip().strip("─") == "" else lh

        body = sum(advance(l) for l in lines) + lh  # and the closing prompt
        tx, tw = 640, 590
        th = max(160, min(332, round(56 + body - lh + 16)))
        ty = (H - th) // 2
        if 56 + body - lh + 8 > 332:
            die("the transcript is taller than the terminal: abridge it")
        add(f'<rect x="{tx - 6}" y="{ty - 2}" width="{tw + 12}" height="{th + 12}" rx="18" fill="{C["accent"]}" opacity=".07" filter="url(#soft)"/>')
        add(f'<rect x="{tx}" y="{ty}" width="{tw}" height="{th}" rx="12" fill="{C["panel"]}" stroke="{C["line"]}"/>')
        add(f'<path d="M{tx} {ty + 32}h{tw}" stroke="{C["line"]}"/>')
        for i, c in enumerate(["#ff5f57", "#febc2e", "#28c840"]):
            add(f'<circle cx="{tx + 18 + i * 18}" cy="{ty + 16}" r="5.5" fill="{c}"/>')
        win = spec.get("window", spec["title"])
        add(f'<path d="{reg.path(win, tx + tw / 2 - reg.width(win, 12) / 2, ty + 20, 12)}" fill="{C["dim"]}"/>')

        x0, y, t = tx + 20, ty + 56, 0.4
        delay = lambda: f' style="animation-delay:{t:.2f}s"'
        for text in lines:
            if not text.strip():
                y += lh * 0.55
                continue
            if reg.width(text, size) > tw - 40:
                die(f"{text!r} is wider than the terminal: abridge it to {int((tw - 40) / reg.width('M', size))} characters")
            if text.strip().strip("─") == "":
                add(f'<path class="t" d="M{x0 + reg.width(text[: len(text) - len(text.lstrip())], size):.1f} {y - size * 0.35:.1f}H{tx + tw - 20}" stroke="{C["line"]}" stroke-width="1.5"{delay()}/>')
                t += 0.08
                y += lh * 0.6
                continue
            if text.startswith("$ "):
                add(f'<path class="t" d="{reg.path("$ ", x0, y, size)}" fill="{C["accent"]}"{delay()}/>')
                cx, t = x0 + reg.width("$ ", size), t + 0.15
                # 0.06 s a character, faster for a long command: at most 1.5 s.
                step = min(0.06, 1.5 / max(1, len(text) - 2))
                for ch in text[2:]:
                    if ch != " ":
                        add(f'<path class="t" d="{reg.path(ch, cx, y, size)}" fill="{C["fg"]}"{delay()}/>')
                    cx += reg.width(ch, size)
                    t += step
                t += 0.25
            else:
                color = next((c for rx, c in styles if rx.search(text)), C["fg"])
                add(f'<path class="t" d="{reg.path(text, x0, y, size)}" fill="{color}"{delay()}/>')
                t += 0.08
            y += lh
        if y > ty + th - 8:
            die("the transcript is taller than the terminal: abridge it")

        # The prompt and the cursor after the last line.
        add(f'<path class="t" d="{reg.path("$ ", x0, y, size)}" fill="{C["accent"]}"{delay()}/>')
        add(f'<g class="t"{delay()}><rect class="cur"{delay()} x="{x0 + reg.width("$ ", size):.1f}" y="{y - size + 2:.1f}" width="8" height="{size + 2}" fill="{C["accent"]}"/></g>')
    add("</g>")
    add(f'<rect x=".5" y=".5" width="{W - 1}" height="{H - 1}" rx="22" fill="none" stroke="{C["line"]}"/>')
    add("</svg>")

    if motion and t > MOTION_END - 1:
        die(f"the terminal finishes at {t:.1f}s, so motion cannot stop by {MOTION_END}s: abridge the transcript")
    blinks = max(0, int(MOTION_END - t)) if lines else 0
    ends = max(t + blinks, 0.3 + 2.2, 0.8 + 3.6)
    anim = f"""@media (prefers-reduced-motion:no-preference){{
.t{{animation:wait .01s linear backwards}}
.cur{{animation:blink 1s steps(1) {blinks}}}
.sheen{{animation:sheen 2.2s ease-in-out .3s 1 backwards}}
.glow{{animation:pulse 3.6s ease-in-out}}
}}
@keyframes wait{{from,to{{opacity:0}}}}
@keyframes blink{{50%{{opacity:0}}}}
@keyframes sheen{{from{{transform:translateX(-520px)}}to{{transform:translateX(520px)}}}}
@keyframes pulse{{50%{{opacity:.9}}}}
""" if motion else ""
    out.insert(style_at, f"<style>\n.sheen{{transform:translateX(-520px)}}\n.glow{{opacity:.55}}\n{anim}</style>")

    svg = "\n".join(out) + "\n"
    open(out_path, "w", encoding="utf-8").write(svg)
    kib = len(svg.encode()) / 1024
    print(f"{out_path}: {kib:.0f} KiB; "
          + (f"terminal done at {t:.1f}s; " if lines else "no terminal; ")
          + (f"all motion stops at {ends:.1f}s" if motion else "static"))
    if lines:
        print(f"terminal text at a 360 px wide image: {13.5 * 360 / W:.1f} px; at 900 px: {13.5 * 900 / W:.1f} px")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        die("usage: banner.py <spec.json> <out.svg>")
    main(sys.argv[1], sys.argv[2])

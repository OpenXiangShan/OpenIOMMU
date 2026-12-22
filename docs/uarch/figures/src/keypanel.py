"""Key panel (OpenIOMMU uArch): the meaning of a figure's numbered red call-outs, drawn inside the figure frame.

One helper for every structural figure whose call-outs used to be explained by a numbered list under the
figure. It adds, from the same call, the SVG used by the document and editable cells of the .drawio source.

  * KeyMixin ............ mixed into a figure's Diagram class (class D(KeyMixin, DiagramV2)). It knows the
                          real printed scale of the figure (set by build()) and
                            - keeps every text of the figure at MIN_PT printed points or more, and
                            - draws the key panel: key_panel(entries, side="bottom" | "right", ...).
  * build(fn, path, ...)  draws a figure, reads the size of the saved SVG, computes the scale at which the
                          document prints it (pdfwidth=100 %, page height limit) and draws it again at that
                          scale until the scale no longer changes. The panel text is therefore sized in
                          printed points, whatever the canvas size.

The panel is a nested region (white box, black 1.25 px outline) with the house label chip "Key". It sits
under the drawing (side="bottom", entries in 1 to 3 columns, numbered down each column) or to its right
(side="right", one column, for figures limited by the page height; the narrowest column whose entries,
packed from the top, fit the height of the drawing). Each entry is the red call-out number,
in the style of the call-outs on the wires, then the short name in bold and a one-line or two-line
description, wrapped by measuring the text with the Carlito font (the font of the document).
"""
import os
import re
import subprocess
import tempfile
from xml.sax.saxutils import escape

from PIL import ImageFont

import svgdiag
from wirealign import AlignMixin   # aligned labels of parallel wires: with d.align(): ...
from svgdiag import Diagram, CALLOUT, FONT, LINE, CHIP_SIZE

HERE = os.path.dirname(os.path.abspath(__file__))
FONT_DIR = os.path.normpath(os.path.join(HERE, "..", "..", "fonts"))
PY = os.path.expanduser("~/.local/opt/pwc-doc-toolchain/env/bin/python")

MIN_PT = 7.0          # smallest printed text size anywhere in a figure built with build()
_MARGIN = 1.006       # texts are sized for MIN_PT x this, so that the last small change of the scale in build()
                      # cannot take them under MIN_PT
TEXT_PT = 8.0         # printed size of the panel text (name and description)
GAP_PT = 10.0         # printed gap between the drawing and the panel border
PAD_PT = 6.0          # printed inner padding of the panel
# Printed area of a figure (A4, 18 mm margins): text width, and the height under the caption.
PAGE = {False: (523.0, 700.0), True: (770.0, 448.0)}

NAME_GAP = 0.08        # extra space (in em) after the bold name: one plain space and a hair (not a double space)
NBSP = "\u00a0"         # keeps two words on one line of the panel; printed as a plain space
_state = {"scale": None, "active": False}   # real printed scale of the figure being drawn by build()
_fonts = {}


def _font(bold):
    if bold not in _fonts:
        _fonts[bold] = ImageFont.truetype(os.path.join(FONT_DIR, "Carlito-Bold.ttf" if bold else
                                                       "Carlito-Regular.ttf"), 1000)
    return _fonts[bold]


def text_width(s, size, bold=False):
    """Width of s set in Carlito at font size `size` (same units as the result)."""
    return _font(bold).getlength(s) * size / 1000.0


def wrap(name, desc, width, size):
    """Greedy wrap of the bold name (with a colon) followed by the normal description into lines of at most `width`.
    Only plain spaces break a line: write a no-break space (\u00a0) to keep words together.
    Returns a list of lines; each line is a list of (text, bold) runs."""
    words = [(w, True) for w in (name + ":").split(" ") if w] + [(w, False) for w in desc.split(" ") if w]
    lines, cur, curw = [], [], 0.0
    for w, b in words:
        add = text_width(w, size, b) + (text_width(" ", size, b) if cur else 0.0)
        if cur and not b and cur[-1][1]:
            add += NAME_GAP * size                # wider space after the bold name
        if cur and curw + add > width:
            lines.append(cur)
            cur, curw = [], 0.0
            add = text_width(w, size, b)
        cur.append((w, b))
        curw += add
    if cur:
        lines.append(cur)
    out = []
    for ln in lines:                              # join words of the same weight into runs
        runs = []
        for i, (w, b) in enumerate(ln):
            if runs and runs[-1][1] == b:
                runs[-1] = (runs[-1][0] + " " + w, b)
            else:
                runs.append(((" " if i else "") + w, b))
        out.append(runs)
    return out


def svg_bbox(svg_text):
    """Bounding box (x, y, w, h) of everything drawn in an SVG text, measured in a browser (svgbbox.py)."""
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False) as t:
        t.write(svg_text)
    try:
        out = subprocess.run([PY, os.path.join(HERE, "svgbbox.py"), t.name], capture_output=True, text=True,
                             check=True).stdout.split()
    finally:
        os.unlink(t.name)
    return tuple(float(v) for v in out)


class KeyMixin(AlignMixin):
    """Mix into a Diagram subclass: class D(KeyMixin, DiagramV2)."""

    # Optional (off by default, so figures that do not ask for it are unchanged): the printed size of the
    # wire names at the real printed scale. When set, the kit text factor Diagram.FS is recomputed from the
    # real scale, so that every size estimate of the figure script (label patches, call-out offsets, width
    # positions) grows with the text, instead of only the text being enlarged afterwards.
    WIRE_PT = None

    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.real_scale = _state["scale"] or Diagram.print_scale(self.w, self.h)
        self.keyed = _state["active"]             # only figures drawn by build() are changed
        if self.keyed and self.WIRE_PT:
            Diagram.FS = max(1.0, self.WIRE_PT * _MARGIN / (svgdiag.WIRE_LABEL * self.real_scale))
            self.fs = Diagram.FS

    # Optional (off by default): a wider gap between a call-out number on a wire and the wire name. The kit
    # estimates the name width at 0.52 x size per character, which is short for names with many wide letters
    # (m, w, _); the number then touches the name. A no-break space after the number widens the gap.
    CALLOUT_GAP = False

    def wire(self, pts, name=None, width=None, num=None, *a, **k):
        if self.CALLOUT_GAP and num is not None and name:
            num = f"{num}{NBSP}"
        return super().wire(pts, name, width, num, *a, **k)

    def _edge(self, pts, arrow, color, sw, dash, labels=(), *a, **k):
        # the draw.io label of a wire keeps its plain space after the number: drop the no-break space there
        if self.CALLOUT_GAP and labels:
            labels = [(l[0], l[1].replace(NBSP, ""), *l[2:]) if l else l for l in labels]
        return super()._edge(pts, arrow, color, sw, dash, labels, *a, **k)

    def text_k(self, size):
        """Factor by which a text of kit size `size` is enlarged to print at MIN_PT (1 if it already does);
        figure scripts multiply their label-length estimates by it."""
        if not self.keyed:
            return 1.0
        return max(1.0, MIN_PT * _MARGIN / (size * Diagram.FS * self.real_scale))

    # every text of a figure drawn by build() prints at MIN_PT or more
    def _t(self, x, y, s, size=9, *a, **k):
        if self.keyed:
            size = max(size, MIN_PT * _MARGIN / (Diagram.FS * self.real_scale))
        if isinstance(s, str) and NBSP in s:
            # a no-break space at either end widens a gap (CALLOUT_GAP: "n<space>"). The PDF font subsets have
            # no glyph for it (it prints as a box), so it is not printed: the text is moved to where it stood
            # inside the centred string instead.
            lead, trail = len(s) - len(s.lstrip(NBSP)), len(s) - len(s.rstrip(NBSP))
            s = s.strip(NBSP).replace(NBSP, " ")
            sp = text_width(" ", size * Diagram.FS, k.get("weight") == "bold")
            anchor = k.get("anchor", "middle")
            f = 0.5 if anchor == "middle" else 1.0
            shift = (lead * (f if anchor != "end" else 0.0)) - (trail * (f if anchor != "start" else 0.0))
            shift *= sp
            if k.get("rotate") == -90:
                y -= shift
            else:
                x += shift
        return super()._t(x, y, s, size, *a, **k)

    def key_panel(self, entries, side="bottom", cols=2, width_pt=150.0, pt=TEXT_PT, num_size=8,
                  max_lines=2, gap_pt=GAP_PT, chip_at="left", min_width_pt=110.0, balance="count"):
        """Draw the key. entries: list of (number, name, description). side="bottom": a band under the
        drawing spanning its width, entries in `cols` columns (numbered down each column); side="right":
        one column to the right of the drawing, at most width_pt printed points wide. On the right the
        panel takes the smallest width (not under min_width_pt) at which its entries fit the height of
        the drawing; it then spans that height. Entries are always packed from the top with the uniform
        spacing of the bottom bands (no spreading). balance="count": the same number of entries in each
        column (the first columns take one more); balance="lines": the split with the least tallest column.
        num_size is the font size of the call-outs on the wires (8 for wire() call-outs, 9 for callout())."""
        self.align_flush()                             # wires of open alignment groups are drawn first
        s, F = self.real_scale, Diagram.FS
        bx, by, bw, bh = svg_bbox(self.svg())
        cs = pt / s                                    # canvas font size of the panel text
        ns = num_size * F                              # canvas font size of the numbers (as on the wires)
        if self.keyed:                                 # never under MIN_PT printed
            ns = max(ns, MIN_PT * _MARGIN / s)
        lh = cs * 1.22
        pad, gap = PAD_PT / s, gap_pt / s
        chip_h = CHIP_SIZE * F * 1.55
        numw = max(text_width(str(n), ns, True) for n, _, _ in entries) + 0.55 * cs
        egap = 0.45 * cs                               # extra space between two entries
        cgap = 1.6 * cs
        top = chip_h + pad
        W0 = bw                                        # width of a bottom band

        def layout(W, ncols):
            colw = (W - 2 * pad - (ncols - 1) * cgap) / ncols
            tw = colw - numw
            laid = [(n, nm, ds, wrap(nm, ds, tw, cs)) for n, nm, ds in entries]
            q, r = divmod(len(laid), ncols)            # entries per column, as even as possible
            cuts = [0]
            for i in range(ncols):
                cuts.append(cuts[-1] + q + (1 if i < r else 0))
            if cuts_fixed and ncols == cols:
                cuts = list(cuts_fixed)
            columns = [laid[cuts[i]:cuts[i + 1]] for i in range(ncols)]
            body = max(sum(len(e[3]) * lh for e in c) + egap * (len(c) - 1) for c in columns)
            return colw, tw, laid, columns, top + body + pad

        if balance == "lines" and side != "right":     # contiguous columns with the least tallest column
            colw0 = (W0 - 2 * pad - (cols - 1) * cgap) / cols
            hs = [len(wrap(nm, ds, colw0 - numw, cs)) * lh + egap for _, nm, ds in entries]
            best = None
            import itertools
            for cut in itertools.combinations(range(1, len(entries)), cols - 1):
                b_ = (0,) + cut + (len(entries),)
                c_ = [sum(hs[b_[i]:b_[i + 1]]) for i in range(cols)]
                key = (round(max(c_), 3), round(sum(v * v for v in c_), 3))   # tallest column, then evenness
                if best is None or key < best[0]:
                    best = (key, b_)
            cuts_fixed = best[1]
        else:
            cuts_fixed = None
        if side == "right":
            cols = 1
            X, Y = bx + bw + gap, by
            lo, hi = min_width_pt / s, width_pt / s
            if layout(lo, 1)[4] <= bh:
                W = lo
            elif layout(hi, 1)[4] > bh:
                W = hi
            else:                                       # smallest width whose entries fit the drawing height
                for _ in range(30):
                    mid = (lo + hi) / 2
                    if layout(mid, 1)[4] <= bh:
                        hi = mid
                    else:
                        lo = mid
                W = hi
        else:
            X, Y, W = bx, by + bh + gap, bw
        colw, tw, laid, columns, H = layout(W, cols)
        for n, nm, ds, ls in laid:
            if len(ls) > max_lines:
                print(f"  KEY: entry {n} takes {len(ls)} lines (max {max_lines})")
        if side == "right":
            print(f"  KEY: right panel {W * s:.0f} pt wide, entries {H * s:.0f} pt of drawing height {bh * s:.0f} pt")
            H = max(H, bh)                             # span the drawing height; entries stay packed at the top
        self.region(X, Y, W, H, "Key", at=chip_at)
        for c, col in enumerate(columns):
            x0 = X + pad + c * (colw + cgap)
            y = Y + top
            for n, nm, ds, ls in col:
                base = y + cs * 0.9                    # first baseline
                # draw.io: the number and the text as two editable cells
                self._cell(x0, y - 0.1 * cs, numw, lh, f"<b>{n}</b>",
                           f"text;html=1;strokeColor=none;fillColor=none;align=left;verticalAlign=top;"
                           f"fontSize={ns:.1f};fontColor={CALLOUT};spacing=0;", scaled=True)
                self._cell(x0 + numw, y - 0.1 * cs, tw, len(ls) * lh,
                           f"<b>{escape(nm)}:</b> {escape(ds.replace(NBSP, ' '))}",
                           f"text;html=1;whiteSpace=wrap;strokeColor=none;fillColor=none;align=left;"
                           f"verticalAlign=top;fontSize={cs:.1f};fontColor=#000000;spacing=0;", scaled=True)
                self.items.append(f'<text x="{x0:.1f}" y="{base + (cs - ns) * 0.0:.1f}" font-family="{FONT}" '
                                  f'font-size="{ns:.2f}" font-weight="bold" fill="{CALLOUT}">{n}</text>')
                for i, runs in enumerate(ls):
                    xx = x0 + numw
                    yy = base + i * lh
                    prev_bold = False
                    for txt, b in runs:
                        lead = len(txt) - len(txt.lstrip(" "))
                        if lead:
                            xx += text_width(" ", cs, b) + (NAME_GAP * cs if prev_bold and not b else 0.0)
                            txt = txt.lstrip(" ")
                        prev_bold = b
                        self.items.append(f'<text x="{xx:.2f}" y="{yy:.1f}" font-family="{FONT}" '
                                          f'font-size="{cs:.2f}" font-weight="{"bold" if b else "normal"}" '
                                          f'fill="#000">{escape(txt.replace(NBSP, " "))}</text>')
                        xx += text_width(txt, cs, b)
                y += len(ls) * lh + egap
        self.w = max(self.w, X + W + 1)
        self.h = max(self.h, Y + H + 1)
        return svgdiag.Box(X, Y, W, H)


def _viewbox(path):
    with open(path) as f:
        m = re.search(r'viewBox="([-0-9.]+) ([-0-9.]+) ([0-9.]+) ([0-9.]+)"', f.read(400))
    return float(m.group(3)), float(m.group(4))


def build(fn, path, *a, landscape=False, pdfwidth=1.0, **k):
    """Draw fn(path, *a, **k) until the printed scale of the saved SVG is stable; returns that scale.
    pdfwidth: the fraction of the text width the document gives the image (pdfwidth=99% -> 0.99)."""
    pw, ph = PAGE[landscape]
    pw *= pdfwidth
    s = None
    for _ in range(5):
        _state.update(scale=s, active=True)
        try:
            fn(path, *a, **k)
        finally:
            _state.update(scale=None, active=False)
        vw, vh = _viewbox(path)
        sn = min(pw / vw, ph / vh, 1.0)
        if s is not None and abs(sn - s) / s < 0.002:
            break
        s = sn
    print(f"  {os.path.basename(path)}: printed scale {s:.4f} ({vw * s:.0f} x {vh * s:.0f} pt)")
    return s

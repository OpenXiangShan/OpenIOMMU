"""Local additions to keypanel.KeyMixin for the figures of chapters 10 to 17 (ch10.py, ch12.py, ch14.py,
p2_integration.py, p3_interrupt_logic.py). keypanel.py itself is not changed.

KeyFit is mixed in before KeyMixin: class DK(KeyFit, KeyMixin, D).
  * wire(): the kit places a wire name from an estimate of its length made with the size it is given.
    KeyMixin enlarges small text only when it is drawn (to print at 7 pt), so the estimate would be too
    short and the name would run into its call-out number. KeyFit hands wire() the enlarged size, so the
    label box, the call-out and the free part of the wire are computed for the text as it prints.
  * key(): key_panel() with the call-out numbers of the panel printed at 7 pt or more, like the call-outs
    on the wires (which KeyMixin enlarges when they are drawn).
  * k(size): the factor by which text of kit size `size` is enlarged (KeyMixin.text_k), for the label-length
    estimates of the figure scripts.
"""
from svgdiag import Diagram, WIRE_LABEL, CALLOUT
import keypanel


NUM_GAP = 2.0


class KeyFit:
    _numbered = False

    def wire(self, pts, name=None, width=None, *a, **k):
        if getattr(self, "keyed", False) and name:
            sz = k.get("size", WIRE_LABEL)
            k["size"] = sz * self.text_k(sz)
        self._numbered = bool(getattr(self, "keyed", False) and name and k.get("num") is not None)
        try:
            return super().wire(pts, name, width, *a, **k)
        finally:
            self._numbered = False

    def _t(self, x, y, s, size=9, *a, **k):
        if self._numbered and k.get("color", "#000") != CALLOUT and self._mute:
            if k.get("rotate") == -90:
                y -= NUM_GAP
            elif k.get("rotate") is None:
                x += NUM_GAP
        return super()._t(x, y, s, size, *a, **k)

    def k(self, size=WIRE_LABEL):
        return self.text_k(size)

    def key(self, entries, **kw):
        kw.setdefault("num_size", max(8.0, (keypanel.MIN_PT + 0.02) / (Diagram.FS * self.real_scale)))
        return self.key_panel(entries, **kw)

    def mark(self):
        """Indices of what has been drawn so far, for shift()."""
        return len(self.items), len(self.cells), len(self._frames), len(self._fills)

    def shift(self, m, dy):
        """Move everything drawn since mark() m down by dy (SVG group, draw.io geometry, region outlines).
        Used where a figure grows taller to make room for text enlarged to 7 pt."""
        ki, kc, kf, kl = m
        self.items[ki:] = [f'<g transform="translate(0,{dy})">'] + self.items[ki:] + ["</g>"]
        for n in range(kc, len(self.cells)):
            c = self.cells[n]
            if c[0] == "v":
                self.cells[n] = c[:2] + (round(c[2] + dy, 1),) + c[3:]
            else:
                self.cells[n] = (c[0], [(x, y + dy) for x, y in c[1]]) + c[2:]
        self._frames[kf:] = [(x, y + dy, w, h, n) for (x, y, w, h, n) in self._frames[kf:]]
        self._fills[kl:] = [(x, y + dy, w, h, f) for (x, y, w, h, f) in self._fills[kl:]]

"""Chapter 7 figures: ACD to ATD link.

Every connection carries its RTL wire name (a bundle as prefix*) and its payload width.
On the ACD side the msg_* wires are named from the Link Interface: msg_*_i carry C2T traffic,
msg_*_o carry T2C traffic.
"""
import os
import svgdiag
from svgdiag import Diagram
from keypanel import KeyMixin, build


class Stretch:
    """Mixin: stretches the drawing along x (and y) by piecewise-linear maps, so that an approved layout gets
    more room where its labels need it without re-routing anything. XMAP / YMAP: lists of (old, new)
    breakpoints (linear in between and beyond). Only the calls of the figure script are mapped: a
    primitive called from inside another one, and the key panel, keep their coordinates."""
    XMAP = None
    YMAP = None

    def __init__(self, w, h, *a, **k):
        self._depth = 0
        super().__init__(self.mx(w), self.my(h), *a, **k)

    @staticmethod
    def _pl(m, v):
        if not m:
            return v
        for (a0, b0), (a1, b1) in zip(m[:-1], m[1:]):
            if v <= a1 or (a1, b1) == m[-1]:
                return b0 + (v - a0) * (b1 - b0) / (a1 - a0)
        return v

    def mx(self, x):
        return self._pl(self.XMAP, x)

    def my(self, y):
        return self._pl(self.YMAP, y)

    def umy(self, y):
        """Inverse of my(): the layout y of a canvas y (e.g. the bottom of a fitted tag)."""
        return self._pl([(b, a) for a, b in self.YMAP], y) if self.YMAP else y

    def mp(self, pts):
        return [(self.mx(x), self.my(y)) for x, y in pts]

    def _call(self, fn, *a, **k):
        self._depth += 1
        try:
            return fn(*a, **k)
        finally:
            self._depth -= 1

    def _box(self, fn, x, y, w, h, *a, **k):
        if self._depth == 0:
            x, w = self.mx(x), self.mx(x + w) - self.mx(x)
            y, h = self.my(y), self.my(y + h) - self.my(y)
        return self._call(fn, x, y, w, h, *a, **k)

    def _pt(self, fn, x, y, *a, **k):
        if self._depth == 0:
            x, y = self.mx(x), self.my(y)
        return self._call(fn, x, y, *a, **k)

    def wire(self, pts, *a, **k):
        return self._call(super().wire, self.mp(pts) if self._depth == 0 else pts, *a, **k)

    def _align_draw(self, *a, **k):
        """An alignment group (wirealign) is recorded with mapped points: it is drawn without mapping again."""
        return self._call(super()._align_draw, *a, **k)

    def line(self, pts, *a, **k):
        return self._call(super().line, self.mp(pts) if self._depth == 0 else pts, *a, **k)

    def tag(self, x, y, w, h, name, size=8.5, grow=None, maxh=None):
        """Neighbour tag; grow= "up", "down", "left", "right" or "centre" sizes it to its text (one line of
        padding: half a line above and below, one em left and right), growing away from its wires."""
        if self._depth == 0:
            x, w = self.mx(x), self.mx(x + w) - self.mx(x)
            y, h = self.my(y), self.my(y + h) - self.my(y)
            if grow:
                x, y, w, h = self.fit(x, y, w, h, name, size, grow)
            if maxh and h > maxh:             # stacked tags: keep a gap to the next one
                y, h = y + (h - maxh) / 2, maxh
        if self._depth == 0:
            for (n2, a) in getattr(self, "_tags", []):
                if x < a[0] + a[2] + 4 and a[0] < x + w + 4 and y < a[1] + a[3] + 4 and a[1] < y + h + 4:
                    print(f"  TAG CLASH {name!r} / {n2!r}")
            self._tags = getattr(self, "_tags", []) + [(name, (x, y, w, h))]
        return self._call(super().tag, x, y, w, h, name, size=size)

    def fit(self, x, y, w, h, lines, size, grow, bold=False, sub=None):
        """Grow the box (x, y, w, h) (canvas units) until its text fits with the house padding."""
        from keypanel import text_width
        k = self.text_k
        fs = size * k(size) * Diagram.FS
        rows = [(l, fs, bold) for l in lines.split("\n")] + [(l, (size - 0.5) * k(size - 0.5) * Diagram.FS, False)
                                                             for l in (sub.split("\n") if sub else [])]
        nw = max(text_width(t, f, b) for t, f, b in rows) + 1.2 * fs
        nh = (len(rows) + self.PAD_V) * 1.2 * fs
        g = grow.split()
        if nw > w:
            x -= nw - w if "left" in g else 0 if "right" in g else (nw - w) / 2
            w = nw
        if nh > h:
            y -= nh - h if "up" in g else 0 if "down" in g else (nh - h) / 2
            h = nh
        return x, y, w, h

    PAD_V = 0.7                         # vertical padding of a fitted box, in lines (half above, half below)
    STACK_PT = 1.8                      # printed offset of the stacked copies of a store (n > 1)

    def store(self, x, y, w, h, name, depth=None, sub=None, size=8.5, n=1):
        if self._depth == 0:
            x, w = self.mx(x), self.mx(x + w) - self.mx(x)
            y, h = self.my(y), self.my(y + h) - self.my(y)
        off = self.STACK_PT / getattr(self, "real_scale", 1.0)
        for i in range(n - 1, 0, -1):
            self._call(super().rect, x + i * off, y - i * off, w, h, fill=svgdiag.STORE_FILL,
                       stroke=svgdiag.STORE_STROKE)
        return self._call(super().store, x, y, w, h, name, depth=depth, sub=sub, size=size, n=1)
    def block(self, x, y, w, h, name, *a, grow=None, **k):
        if self._depth == 0:
            x, w = self.mx(x), self.mx(x + w) - self.mx(x)
            y, h = self.my(y), self.my(y + h) - self.my(y)
            if grow:
                sub = "\n".join(([f"({k['depth']})"] if k.get("depth") is not None else []) +
                                 ([k["sub"]] if k.get("sub") else [])) or None
                x, y, w, h = self.fit(x, y, w, h, name, k.get("size", 9), grow,
                                      bold=k.get("weight", "bold") == "bold", sub=sub)
        return self._call(super().block, x, y, w, h, name, *a, **k)
    def region(self, *a, **k): return self._box(super().region, *a, **k)
    def mux(self, *a, **k): return self._box(super().mux, *a, **k)
    def regcol(self, *a, **k): return self._box(super().regcol, *a, **k)
    def frame(self, *a, **k): return self._box(super().frame, *a, **k)
    def rect(self, *a, **k): return self._box(super().rect, *a, **k)
    def _cell(self, *a, **k): return self._box(super()._cell, *a, **k)
    def label(self, *a, **k): return self._pt(super().label, *a, **k)
    def text(self, *a, **k): return self._pt(super().text, *a, **k)
    def _t(self, *a, **k): return self._pt(super()._t, *a, **k)
    def callout(self, *a, **k): return self._pt(super().callout, *a, **k)
    def flop(self, *a, **k): return self._pt(super().flop, *a, **k)

    def cycle_cut(self, x, y0, y1, *a, vertical=True, **k):
        if self._depth == 0:
            if vertical:
                x, y0, y1 = self.mx(x), self.my(y0), self.my(y1)
            else:
                x, y0, y1 = self.my(x), self.mx(y0), self.mx(y1)
        return self._call(super().cycle_cut, x, y0, y1, *a, vertical=vertical, **k)

    def key_panel(self, *a, **k):
        return self._call(super().key_panel, *a, **k)

    def save(self, path, *a, **k):
        r = self._call(super().save, path, *a, **k)
        # a no-break space (call-out gap) that reached a draw.io label prints as "?" in the PDF font subset
        src = path[:-4] + ".drawio"
        with open(src) as f:
            t = f.read()
        if "\u00a0" in t:
            with open(src, "w") as f:
                f.write(t.replace("\u00a0", " "))
        return r


class DK(Stretch, KeyMixin, Diagram):
    """Diagram with the key panel (the numbered call-outs explained inside the figure)."""
    WIRE_PT = 7.0
    CALLOUT_GAP = True


class DL(DK):
    """Figure 7-1: widened where the labels grew with the key panel (the page height limits the figure)."""
    # (590, 897) and (718, 1113): the link between the two frames is a little longer (its names clear both
    # frame edges), and the C2T receiver and the T2C sender are wider, for room between the 8 wires of
    # connection 8 that run between them
    # (206, 330) and (1106, 1843): room for the aligned names, widths and arrowheads of connections 1, 7 and
    # of the two FIFO write ports (rules 6.9, 6.10)
    XMAP = [(0, 0), (120, 170), (206, 330), (246, 394), (386, 614), (590, 927), (718, 1143), (840, 1343),
            (868, 1393), (942, 1563), (1106, 1843), (1206, 2043), (2000, 2837)]
    # (60, 60) to (340, 446): more room between the parallel wires of connections 3 to 6 and 9 (the page
    # height had room left)
    YMAP = [(0, 0), (60, 60), (140, 180), (340, 446), (490, 656), (670, 876), (1000, 1213), (2000, 2233)]

    def wire(self, *a, **k):
        """A wire outside an alignment group is a group of its own: its name and width are placed clear of
        every line drawn so far, with the descenders of the name clear of the wire (rule 6.9)."""
        if self._depth == 0 and not self.__dict__.get("_align_stack"):
            with self.align():
                return super().wire(*a, **k)
        return super().wire(*a, **k)


OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ch07")


def mux_name(d, x, y, w, h, lines, size=7.5, dx=0):
    """Name of a mux on several lines, written bottom-to-top along its long side."""
    from xml.sax.saxutils import escape
    F = Diagram.FS
    d._cell(x, y, w, h, "<br>".join(escape(l) for l in lines),
            f"text;html=1;strokeColor=none;fillColor=none;align=center;verticalAlign=middle;horizontal=0;"
            f"fontSize={size};spacing=0;")
    d._mute += 1
    lh = size * F * 1.2
    cx, cy = x + w / 2, y + h / 2
    for i, l in enumerate(lines):
        bx = cx - (len(lines) - 1) * lh / 2 + i * lh + size * F * 0.35 + dx
        d._t(bx, cy, l, size=size, rotate=-90)
    d._mute -= 1


def link(path):
    W, H = 1212, 700
    AY = 60                                   # the ACD C2T half sits AY lower (link enters the tall C2T receiver)
    DY = 88                                   # the T2C half sits DY lower: room for the 8 receiver <-> sender wires
    d = DL(W, H)
    GAP = 2.5 / d.real_scale                  # printed gap of 2.5 pt between stacked neighbour tags
    RX, MW = 590, 128                         # ATD C2T receiver / T2C sender left edge and width
    R = RX + MW                               # their right edge
    FX = R + 10                               # receiver output registers to the neighbours (cycle cut)
    LW, SW = 64, 92
    LX = FX + 150                             # ACD-Link Slice
    SX = LX + LW - SW                         # the two FIFOs (right edges aligned with the Link registers)
    TX, TW = 1106, 100                        # neighbour tags on the right
    FR = TX - 8                               # ATD frame right edge

    # ---------------------------------------------------------------- frames
    d.frame(127, 30 + AY, 259, 554 + DY - AY)
    d.label(382, 48 + AY, "ACD: Link\nInterface", size=10, anchor="end", weight="bold")
    d.frame(RX - 30, 38, FR - (RX - 30), 546 + DY)
    d.label(RX - 24, 59, "ATD: ACD Link", size=10, anchor="start", weight="bold")

    # ---------------------------------------------------------------- ACD side
    d.mux(206, 92 + AY, 40, 186, "", out="right")
    mux_name(d, 206, 92 + AY, 40, 186, ["C2T sender", "(n > f > i > p > r > g)"], dx=-4)   # clear of the output wire
    d.mux(206, 410 + DY, 40, 168, "", out="right")
    mux_name(d, 206, 410 + DY, 40, 168, ["T2C receiver", "(by code)"])
    d.regcol(356, 161 + AY, 18, 60, 2)
    d.regcol(356, 456 + DY, 18, 60, 2)
    d.label(351, 168 + AY, "slice", size=7, anchor="end")
    d.label(351, 463 + DY, "slice", size=7, anchor="end")
    d.tag(170, AY - 30, 110, 22, "Tie-offs (A, B)", size=8, grow="up")

    src = [("Interrupt Sender", "msg_n*"), ("Fault FIFO", "msg_f*"),
           ("Invalidation Entries", "msg_i*"), ("Walk Request FIFO", "msg_p*"),
           ("ACD Registers", "msg_r*"), ("Debug Translation", "msg_g*")]
    with d.align(wend="left"):
        for i, (t, w) in enumerate(src):
            y = 106 + AY + i * 30
            d.tag(0, y - 12, 120, 24, t.replace("\n", " "), size=7.5, grow="left", maxh=d.my(y + 30) - d.my(y) - GAP)
            d.wire([(120, y), (206, y)], w, 64, num=1, bus=True, width_at=24, pos=0.4)
    dst = [("Invalidation Entries", "msg_i*"), ("Fault credits", "msg_f*"), ("ACD Registers", "msg_c*"),
           ("Debug Translation", "msg_g*"), ("Walk interface\n(beat collector)", "msg_p*")]
    with d.align():
        for i, (t, w) in enumerate(dst):
            y = 421 + DY + i * 30
            if "\n" in t:                         # the last one: two lines, grown downwards
                wt = d.tag(0, y - 12, 120, 40, t, size=7.5, grow="left down")
            else:
                d.tag(0, y - 12, 120, 24, t, size=7.5, grow="left", maxh=d.my(y + 30) - d.my(y) - GAP)
            d.wire([(206, y), (120, y)], w, 64, num=7, bus=True, width_at=20, pos=0.37)
    # walk results on to the TLB Queue
    d.tag(170, 596 + DY, 110, 22, "Walk-Result Filter", size=7.5, grow="centre")
    d.tag(400, 596 + DY, 80, 22, "TLB Queue", size=7.5, grow="centre")
    # the walk results leave the bottom edge of the Walk interface tag (rule 6.12)
    d.wire([(30, d.umy(wt.y + wt.h)), (30, 607 + DY), (170, 607 + DY)], "ptw_ptw_ack_*", 187, bus=True, seg=1, width_at=30)
    d.wire([(280, 607 + DY), (400, 607 + DY)], "ptw_ack_*", 187, bus=True, width_at=30)
    # tie-offs and connection handshake
    d.wire([(216, -8 + AY), (216, 93 + AY)], "acd_tid_i", 4, pos=0.45, width_at=8)
    d.wire([(234, -8 + AY), (234, 96 + AY)], "acd_tdest_i", 4, pos=0.45, width_at=8)
    # 8: msg_connect_ack_got is a flop in the T2C receiver, tc_if_is_connected a flop in the C2T sender
    top_s = lambda x: 278 + AY - (x - 206) * 8 / 40    # C2T sender bottom edge
    top_r = lambda x: 410 + DY + (x - 206) * 8 / 40     # T2C receiver top edge
    d.line([(218, top_r(218)), (218, top_r(218) - 12)], arrow=None)
    d.wire([(218, top_r(218) - 12), (218, top_s(218))], "msg_connect_ack_got", 1, num=8, pos=0.47)
    d.line([(234, top_s(234)), (234, top_s(234) + 12)], arrow=None)
    d.wire([(234, top_s(234) + 12), (234, top_r(234))], "tc_if_is_connected", 1, pos=0.5)
    # its call-out sits right of the wire near the sender, so that the two "8" are not side by side at the
    # lower end of the two names
    d.callout(240, top_s(234) + 24, 8)
    # both are held status flags (sticky / connection state, iommu_acd_t2c_if.sv:194-200,
    # iommu_acd_c2t_if.sv:258), not one-cycle steps: no flop symbol, no cycle line
    # 2 slices
    d.wire([(246, 191 + AY), (356, 191 + AY)], "c2t_a4s_src*", 90, num=2, bus=True, pos=0.4, width_at=18)
    d.wire([(356, 486 + DY), (246, 486 + DY)], "t2c_a4s_dest*", 90, bus=True, pos=0.42, width_at=18)
    d.callout(316, 459 + DY, 2)

    # ---------------------------------------------------------------- link
    d.wire([(374, 191 + AY), (RX, 191 + AY)], "c2t_t* = tc_c2t_r* = atd_c2t_r*", 90, bus=True, width_at=22, pos=0.47)
    d.label((374 + RX) / 2, 166 + AY, "C2T", size=9, weight="bold")
    d.wire([(RX, 486 + DY), (374, 486 + DY)], "atd_t2c_t* = tc_t2c_t* = t2c_t*", 90, bus=True, pos=0.54,
           width_at=d.mx(RX) - d.mx(374) - 30)     # width mark inside the ATD frame, as on the C2T wire
    d.label((374 + RX) / 2 + 12, 461 + DY, "T2C", size=9, weight="bold")

    # ---------------------------------------------------------------- ATD side
    RY, RH = 64, 270                          # C2T receiver: tall enough for the Link-register wires
    d.mux(RX, RY, MW, RH, "C2T receiver (by code)", out="left")
    TY = 406 + DY                             # T2C sender top
    d.mux(RX, TY, MW, 160, "", out="left")
    mux_name(d, RX, TY, MW, 160, ["T2C sender", "(CQ > PTW > CFG >", "DBG > FQ ack)"])
    d.store(LX, 196, LW, 178, "ACD-Link\nSlice", sub="Register\nForwarder,\ndebug\ntranslation,\nHPM\noverflow", size=8)
    d.store(SX, 446 + DY, SW, 48, "ACD Command FIFO", sub="16 x 128, flops", size=8)
    d.store(SX, 506 + DY, SW, 48, "Walk Result FIFO", sub="16 x 320, flops", size=8)
    d.tag(TX, 60, TW, 50, "Table Walk: CDW\n(Request FIFO 16 x 128)", size=7.5, grow="right", maxh=d.my(60 + 50 + 2) - d.my(60 - 2) - GAP)
    d.tag(TX, 114, TW, 38, "Fault Queue", size=7.5, grow="right", maxh=d.my(114 + 38 + 2) - d.my(114 - 2) - GAP)
    d.tag(TX, 156, TW, 38, "Command Queue", size=7.5, grow="right", maxh=d.my(156 + 38 + 2) - d.my(156 - 2) - GAP)
    d.tag(TX, 200, TW, 38, "APB Front End", size=7.5, grow="right", maxh=d.my(200 + 38 + 2) - d.my(200 - 2) - GAP)
    d.tag(TX, 243, TW, 84, "Table Walk:\nPerformance monitor\nand Walk Slice", size=7.5, grow="right", maxh=d.my(243 + 84 + 2) - d.my(243 - 2) - GAP)
    d.tag(TX, 331, TW, 34, "Software Interface", size=7.5, grow="right", maxh=d.my(331 + 34 + 2) - d.my(331 - 2) - GAP)
    d.tag(TX, 446 + DY, TW, 42, "Command Queue", size=7.5, grow="right", maxh=d.my(446 + DY + 42 + 2) - d.my(446 + DY - 2) - GAP)
    d.tag(TX, 500 + DY, TW, 40, "Table Walk: PTW", size=7.5, grow="right", maxh=d.my(500 + DY + 40 + 2) - d.my(500 + DY - 2) - GAP)
    d.tag(380, 0, 220, 24, "Table Walk: Walk Slice", size=7.5, grow="up")

    # 3, 4, 5 C2T receiver outputs to the neighbours: one-cycle pulses / registered requests (flop at FX)
    T = dict(width_at=44)
    flops = []

    def reg_out(y, dst, name, width, num, **k):
        d.line([(R, y), (FX + 5, y)], arrow=None, sw=1.6 if k.get("bus") else 0.8)
        d.wire([(FX + 5, y), (dst, y)], name, width, num=num, **k)
        flops.append((FX, y))
    reg_out(76, TX, "cdw_rfifo_wdata / _wen", 128, 3, bus=True, **T)
    d.wire([(TX, 98), (R, 98)], "cdw_rfifo_full", 1, num=3, width_at=26)
    reg_out(120, TX, "acd_fq_record / _valid", 256, 4, bus=True, **T)
    d.wire([(TX, 142), (R, 142)], "acd_fq_ready", 1, num=4, width_at=26)
    reg_out(164, TX, "cq_acd_fence_ready", 1, 5, **T)
    reg_out(186, TX, "cq_acd_dvm_ready", 1, 5, **T)
    # 5 to the Link registers: held registers (cfg_ack until cfg_end, rdata / tr_resp until the next
    # answer, iocntovf until the pmip clear, busy until the debug answer; iommu_atd_c2t.sv:362-425):
    # no flop symbol, no cycle line
    with d.align():
        d.wire([(R, 208), (LX, 208)], "atd_c2t_cfg_ack", 1, num=5, width_at=22)
        d.wire([(R, 230), (LX, 230)], "iommu_acd_cfg_rdata", 32, num=5, width_at=22)
        d.wire([(R, 252), (LX, 252)], "iommu_tr_resp", 64, num=5, width_at=22)
        d.wire([(R, 274), (LX, 274)], "iommu_acd_iocntovf", 31, num=5, width_at=22)
        d.wire([(R, 296), (LX, 296)], "iommu_tr_req_busy", 1, num=5, width_at=22)
    d.wire([(LX, 318), (R, 318)], "iommu_tr_req_ctl[0]", 1, num=6, width_at=10, pos=0.44)
    # 9 register path of the ACD-Link Slice
    with d.align():
        d.wire([(TX, 208), (LX + LW, 208)], "\u00a0iommu_apb_*", 46, num=9, width_at=26)
        d.wire([(LX + LW, 230), (TX, 230)], "tc_apb_*", 34, num=9, width_at=44)
        d.wire([(TX, 252), (LX + LW, 252)], "atd_hpm_rvalid", 31, num=9, width_at=26)
        d.wire([(TX, 274), (LX + LW, 274)], "atd_hpmctr", "31x64", num=9, bus=True, width_at=36, pos=0.4)
        d.wire([(TX, 296), (LX + LW, 296)], "atd_hpmevt", "31x64", num=9, bus=True, width_at=36, pos=0.4)
        d.wire([(TX, 318), (LX + LW, 318)], "atd_iocntovf", 32, num=9, width_at=26)
        d.wire([(LX + LW, 340), (TX, 340)], "atd_ipsr_pmip", 1, num=9, width_at=44)
    d.wire([(455, 24), (455, 110), (RX, 110)], "atd_pmip_clr", 1, num=9, seg=1, width_at=12, pos=0.35)

    # 8 receiver <-> sender inside the ATD
    bot_r = lambda x: RY + RH - 8 + (x - RX) * 8 / MW     # C2T receiver bottom edge
    top_t = lambda x: TY + (R - x) * 8 / MW               # T2C sender top edge
    FY = RY + RH + 18
    xs = [RX + 8 + 16 * i for i in range(8)]
    # held flags (connection, token count, configuration / debug acknowledgement; iommu_atd_c2t.sv:120-140,
    # 348-407): no flop. atd_c2t_cq_ack / acd_fq_valid are one-cycle pulses (iommu_atd_c2t.sv:142-148,
    # 300-308): flop. cfg_end / dbg_end are combinational in the T2C sender (iommu_atd_t2c.sv:312-313).
    down = [("atd_c2t_connected", False), ("atd_c2t_inv_tok", False), ("atd_c2t_cfg_ack", False),
            ("atd_c2t_dbg_ack", False), None, None, ("atd_c2t_cq_ack", True), ("acd_fq_valid", True)]
    up = {4: "atd_c2t_cfg_end", 5: "atd_c2t_dbg_end"}
    for i, x in enumerate(xs):
        if i in up:
            d.wire([(x, top_t(x)), (x, bot_r(x))], up[i], 1, num=8, pos=0.42, width_at=36)
            continue
        n, fl = down[i]
        d.line([(x, bot_r(x)), (x, FY + 4)], arrow=None)
        d.wire([(x, FY + 4), (x, top_t(x))], n, 1, num=8)
        if fl:
            flops.append((x, None))
    # 6 T2C sender inputs
    d.wire([(LX, 340), (R + 56, 340), (R + 56, TY + 12), (R, TY + 12)], "iommu_acd_cfg*", 64, num=6, seg=1)
    d.wire([(LX, 362), (R + 81, 362), (R + 81, TY + 30), (R, TY + 30)], "iommu_tr_req_*", 117, num=6, seg=1)
    d.wire([(SX, 470 + DY), (R, 470 + DY)], "cq_wfifo_dout", 128, num=6, bus=True, pos=0.4, width_at=10)
    d.wire([(SX, 530 + DY), (R, 530 + DY)], "ptw_wfifo_dout", 320, num=6, bus=True, pos=0.4, width_at=10)
    with d.align():
        d.wire([(TX, 458 + DY), (SX + SW, 458 + DY)], "cq_acd_fifo_din / _wen", 128, bus=True, width_at=8, pos=0.42)
        d.wire([(SX + SW, 480 + DY), (TX, 480 + DY)], "cq_acd_fifo_full", 1, width_at=36)
    with d.align():
        d.wire([(TX, 516 + DY), (SX + SW, 516 + DY)], "ptw_wfifo_wdata / _wen", 320, bus=True, width_at=8, pos=0.42)
        d.wire([(SX + SW, 534 + DY), (TX, 534 + DY)], "ptw_wfifo_full", 1, width_at=36)

    # ---------------------------------------------------------------- flop boundaries
    for x, y in flops:
        if y is None:
            d.flop(x, FY, w=8, h=12, horizontal_wire=False)
        else:
            d.flop(x, y)
    # receiver output registers to the neighbours (cdw_rfifo, acd_fq, fence / dvm ready)
    d.cycle_cut(FX, 76, 186)
    # receiver -> sender pulses (CQ acknowledge, fault acknowledge)
    d.cycle_cut(FY, xs[6], xs[7], vertical=False, ext=12)
    # register slices (C2T and T2C), one line through both
    d.cycle_cut(365, 161 + AY, 516 + DY)
    # no line through the Link registers or the two FIFOs: the T2C sender state machine reads them over
    # several beats (iommu_atd_t2c.sv:200-201, 234-272), the registers hold a request until it is sent
    d.key_panel(KEY, side=SIDE, cols=COLS, num_size=8)
    d.save(path)


SIDE, COLS = "bottom", 3
KEY = [
    (1, "ACD messages", "The six message sources of the C2T sender."),
    (2, "Register slices", "2 entries on each direction, ACD end only."),
    (3, "Walk requests", "To the CDW Request FIFO of the Table Walk."),
    (4, "Fault reports", "Assembled into one record for the Fault Queue."),
    (5, "Acknowledgements", "To the Command Queue and the ACD-Link Slice."),
    (6, "ATD messages", "The five message sources of the T2C sender."),
    (7, "Distribution in the ACD", "Each T2C message to its consumer."),
    (8, "Link control", "Connection and acknowledgements."),
    (9, "Register path", "Register accesses, counters and overflow."),
]


# ------------------------------------------------------------------ state diagrams of the link ends
# Circle style (as states.py): each state a circle with its italic name only; curved transitions with the
# condition along the curve; the reset state has an entry arrow. Names without the RTL prefixes
# (S_, C2T_, T2C_, TC_APB_), as in the state tables of the chapter.
import math


def _ring(cx, cy, R, a0, a1, n):
    """n points on a circle arc from angle a0 to a1 (degrees, 0 = right, 90 = up)."""
    return [(cx + R * math.cos(math.radians(a0 + (a1 - a0) * i / (n - 1))),
             cy - R * math.sin(math.radians(a0 + (a1 - a0) * i / (n - 1)))) for i in range(n)]


def _via(a, b, k):
    """Control point offset sideways from the middle of a -> b by k (positive = left of travel)."""
    ax, ay = a[0], a[1]
    bx, by = b[0], b[1]
    L = math.hypot(bx - ax, by - ay)
    nx, ny = (by - ay) / L, -(bx - ax) / L
    return ((ax + bx) / 2 + nx * k, (ay + by) / 2 + ny * k)


def acd_c2t_states(path):
    """ACD C2T sender (iommu_acd_c2t_if.sv:111-237). The states sit on a ring round IDLE, 40 degrees apart."""
    d = Diagram(620, 760)
    names = ["INIT", "IDLE", "CONNECT", "WAIT_NLAST", "WAIT_FLAST", "WAIT_ILAST", "WAIT_PLAST",
             "WAIT_RLAST", "WAIT_GLAST"]
    r = d.fsm_radius(names)
    IX, IY, R, RY = 310, 370, 238, 325     # an upright ellipse: the page is taller than wide
    P = lambda a: (IX + R * math.cos(math.radians(a)), IY - RY * math.sin(math.radians(a)))
    S = {"IDLE": d.fsm_state(IX, IY, r, "IDLE"),
         "INIT": d.fsm_state(*P(140), r, "INIT"),
         "CONNECT": d.fsm_state(*P(40), r, "CONNECT")}
    waits = [("WAIT_NLAST", 170, "INTERRUPT,\nnot accepted"), ("WAIT_FLAST", -150, "FAULT_RPT chosen"),
             ("WAIT_ILAST", -110, "INV_ACK or\nFENCE_ACK chosen"), ("WAIT_PLAST", -70, "PTW_REQ chosen"),
             ("WAIT_RLAST", -30, "CFG_ACK chosen"), ("WAIT_GLAST", 10, "DBG response:\nbeat 0 accepted")]
    for n, a, _ in waits:
        S[n] = d.fsm_state(*P(a), r, n)
    d.fsm_start(S["INIT"], ang=90, length=24)
    d.fsm_arc(S["INIT"], S["IDLE"], "16 cycles counted", via=_via(S["INIT"], S["IDLE"], 12), t=0.4)
    d.fsm_arc(S["IDLE"], S["CONNECT"], "not connected:\nCONNECT_REQ accepted", via=_via(S["IDLE"], S["CONNECT"], 14), t=0.6)
    d.fsm_arc(S["CONNECT"], S["IDLE"], "CONNECT_ACK received", via=_via(S["CONNECT"], S["IDLE"], 14), t=0.3)
    d.fsm_loop(S["IDLE"], 90, "one-beat message\naccepted at once", spread=16, reach=1.5)
    t_out = {"WAIT_ILAST": 0.68, "WAIT_GLAST": 0.68}              # the two lowest pairs: labels nearer their wait state,
    t_back = {"WAIT_PLAST": 0.32}             # where the pairs are further apart
    for n, _, cond in waits:
        w = S[n]
        d.fsm_arc(S["IDLE"], w, cond, via=_via(S["IDLE"], w, 13), t=t_out.get(n, 0.6))
        d.fsm_arc(w, S["IDLE"], "last beat accepted", via=_via(w, S["IDLE"], 13), t=t_back.get(n, 0.4))
    d.save(path)


def atd_c2t_states(path):
    """ATD C2T receiver (iommu_atd_c2t.sv, c2t_cs)."""
    d = Diagram(560, 420)
    names = ["IDLE", "WAIT_PLAST", "WAIT_FLAST", "WAIT_DLAST", "END"]
    r = d.fsm_radius(names)
    IX, IY, R, RY = 280, 130, 225, 250
    P = lambda a: (IX + R * math.cos(math.radians(a)), IY - RY * math.sin(math.radians(a)))
    S = {"IDLE": d.fsm_state(IX, IY, r, "IDLE")}
    br = [("WAIT_PLAST", 198, "PTW_REQ beat 0 accepted\n(CDW Request FIFO not full)"),
          ("WAIT_FLAST", 245, "FAULT_RPT\nbeat 0 accepted"),
          ("WAIT_DLAST", 295, "DBG response\nbeat 0 accepted"),
          ("END", 342, "INV_ACK, FENCE_ACK,\nCFG_ACK or INTERRUPT\naccepted")]
    for n, a, _ in br:
        S[n] = d.fsm_state(*P(a), r, n)
    d.fsm_start(S["IDLE"], ang=150, length=24)
    d.fsm_loop(S["IDLE"], 90, "code-0 message, or not connected", spread=16, reach=1.0)
    for n, _, cond in br:
        w = S[n]
        d.fsm_arc(S["IDLE"], w, cond, via=_via(S["IDLE"], w, 16), t=0.66 if n == "WAIT_PLAST" else 0.55)
        d.fsm_arc(w, S["IDLE"], "next cycle" if n == "END" else "last beat accepted",
                  via=_via(w, S["IDLE"], 16), t=0.45)
    d.save(path)


def atd_t2c_states(path):
    """ATD T2C sender (iommu_atd_t2c.sv:225-285). Each message source is a wedge IDLE -> first state ->
    second state -> IDLE on an ellipse round IDLE; the two conditions of IDLE are written inside the wedge."""
    d = Diagram(600, 700)
    names = ["IDLE", "CQ_RD", "CQ_LAST", "PTW_RD", "PTW_LAST", "CFG_RD", "CFG_LAST", "DBG_LAST",
             "DBG_ACK", "FQ_LAST"]
    r = d.fsm_radius(names)
    IX, IY, R, RY = 300, 350, 232, 300
    P = lambda a: (IX + R * math.cos(math.radians(a)), IY - RY * math.sin(math.radians(a)))
    S = {"IDLE": d.fsm_state(IX, IY, r, "IDLE")}
    layout = [("CQ_RD", 152), ("CQ_LAST", 108), ("PTW_RD", 80), ("PTW_LAST", 36), ("CFG_RD", 8),
              ("CFG_LAST", -36), ("DBG_LAST", -64), ("DBG_ACK", -108), ("FQ_LAST", -150)]
    for n, a in layout:
        S[n] = d.fsm_state(*P(a), r, n)
    d.fsm_start(S["IDLE"], ang=180, length=40)
    wedges = [("CQ_RD", "CQ_LAST", "command in ACD\nCommand FIFO, token\nallows, link ready", "next cycle",
               "last beat accepted,\nor disconnected"),
              ("PTW_RD", "PTW_LAST", "walk result\nwaiting, link ready", "next cycle",
               "beat 4 accepted,\nor disconnected"),
              ("CFG_RD", "CFG_LAST", "register access\nwaiting, link ready", "next cycle", "CFG_ACK\nreturned"),
              ("DBG_LAST", "DBG_ACK", "debug request\nwaiting, link ready", "beat 2 accepted,\nor disconnected",
               "debug\nacknowledgement")]
    for a, b, c_out, c_mid, c_back in wedges:
        d.fsm_arc(S["IDLE"], S[a], c_out, via=_via(S["IDLE"], S[a], 8), side=-1, t=0.55)
        d.fsm_arc(S[a], S[b], c_mid, via=_via(S[a], S[b], 14))
        d.fsm_arc(S[b], S["IDLE"], c_back, via=_via(S[b], S["IDLE"], 8), side=-1, t=0.45)
    d.fsm_arc(S["IDLE"], S["FQ_LAST"], "fault\nacknowledgement", via=_via(S["IDLE"], S["FQ_LAST"], 14), t=0.55)
    d.fsm_arc(S["FQ_LAST"], S["IDLE"], "next cycle", via=_via(S["FQ_LAST"], S["IDLE"], 14), t=0.45)
    d.save(path)


def register_forwarder(path):
    """Register Forwarder of the ACD-Link Slice (iommu_tc_apb.sv:126-152)."""
    d = Diagram(560, 330)
    names = ["IDLE", "WR", "RD", "WRDATA", "RDATA", "DELAY"]
    r = d.fsm_radius(names)
    P = {"IDLE": (70, 165), "WR": (215, 60), "RD": (215, 270), "WRDATA": (380, 60), "RDATA": (380, 270),
         "DELAY": (490, 165)}
    S = {n: d.fsm_state(x, y, r, n) for n, (x, y) in P.items()}
    d.fsm_start(S["IDLE"], ang=180, length=24)
    d.fsm_arc(S["IDLE"], S["WR"], "APB write of a\nforwarded register", via=(115, 85))
    d.fsm_arc(S["IDLE"], S["RD"], "APB read of a\nforwarded register", via=(115, 245), side=1)
    d.fsm_arc(S["WR"], S["WRDATA"], "CFG_ACK returned", via=(297, 45))
    d.fsm_arc(S["RD"], S["RDATA"], "CFG_ACK returned", via=(297, 285))
    d.fsm_arc(S["WRDATA"], S["DELAY"], "next cycle", via=(460, 88))
    d.fsm_arc(S["RDATA"], S["DELAY"], "next cycle", via=(460, 242))
    d.fsm_arc(S["DELAY"], S["IDLE"], "next cycle", via=(280, 180))
    d.save(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build(link, os.path.join(OUT, "fig-07-01-link.svg"), landscape=True)
    acd_c2t_states(os.path.join(OUT, "fig-07-03a-acd-c2t-states.svg"))
    atd_c2t_states(os.path.join(OUT, "fig-07-03b-atd-c2t-states.svg"))
    atd_t2c_states(os.path.join(OUT, "fig-07-03c-atd-t2c-states.svg"))
    register_forwarder(os.path.join(OUT, "fig-07-04-register-forwarder.svg"))

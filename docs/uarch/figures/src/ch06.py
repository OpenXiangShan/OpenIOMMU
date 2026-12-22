"""Chapter 6 figures: Translate Unit."""
import os
from xml.sax.saxutils import escape
from svgdiag import Diagram, SHADE_FILL, LINE
import svgdiag
from svgdiag_v2 import DiagramV2
from keypanel import KeyMixin, build

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ch06")
EXT = dict(fill=SHADE_FILL, dash="4,2", size=8.5)


def _lw(name, num=None):
    """Length of a wire label (name plus call-out number), as the kit draws it."""
    F = Diagram.FS
    return len(name or "") * 7 * F * 0.52 + ((len(str(num)) * 5.0 * F + 3) if num is not None else 0) + 3


_WK = [1.0]          # enlargement of the width numbers (size 6) in a keyed figure (KeyMixin.text_k)


def _nw(width):
    """Length of a width number."""
    return len(str(width)) * 6 * Diagram.FS * 0.52 * _WK[0]


class _Keyed(KeyMixin):
    """Key panel (call-outs explained inside the figure); text sized at the real printed scale."""
    WIRE_PT = 7.0
    CALLOUT_GAP = True

    BIG = 7.5            # texts of this kit size and more (block, region and tag names) keep their old canvas
                         # size while it prints at MIN_PT or more, so that they still fit their boxes

    def __init__(self, w, h, *a, ref=None, **k):
        """ref: (w, h) of the approved canvas, whose text factor the big texts keep."""
        fs0 = max(1.0, Diagram.PRINT_WIRE / (svgdiag.WIRE_LABEL * Diagram.print_scale(*(ref or (w, h)))))
        super().__init__(w, h, *a, **k)
        self.fs0 = fs0
        _WK[0] = self.text_k(6)

    def _eff(self, size):
        if not self.keyed or size < self.BIG:
            return size
        # printed size: the approved one, but at least 7 pt, and names above 7.5 a little larger (10 -> 8.5 pt)
        pt = 7.0 + (size - self.BIG) * 0.6
        return max(size * self.fs0 / Diagram.FS, pt * 1.006 / (Diagram.FS * self.real_scale))

    def _t(self, x, y, s, size=9, *a, **k):
        return super()._t(x, y, s, self._eff(size), *a, **k)

    def region(self, *a, **k):
        """Region chips sized for their (kept) text size, not for the enlarged text factor."""
        if not self.keyed:
            return super().region(*a, **k)
        fs = Diagram.FS
        Diagram.FS = max(self.fs0, 8.0 * 1.006 / (svgdiag.CHIP_SIZE * self.real_scale))   # chips print at 8 pt
        try:
            return super().region(*a, **k)
        finally:
            Diagram.FS = fs

    def text(self, x, y, s, **kw):
        size = kw.get("size", 9)
        e = self._eff(size)
        n = str(s).count("\n")
        y += n * (size - e) * Diagram.FS * 1.2 / 2       # keep the centre of a multi-line text
        lines = str(s).split("\n")
        for i, ln in enumerate(lines):
            self._t(x, y + i * e * Diagram.FS * 1.2, ln, **dict(kw, size=size))

    def save(self, path):
        _WK[0] = 1.0
        return super().save(path)


class DK(_Keyed, DiagramV2):
    """DiagramV2 with the key panel."""


class DK1(_Keyed, Diagram):
    """Diagram with the key panel."""


def wire(d, pts, name=None, width=None, num=None, seg=None, at=None, arrow="end", wa=None, **kw):
    """d.wire with the label centred at coordinate `at` of segment `seg` (x of a horizontal
    segment, y of a vertical one), or centred in the part of the segment that the width number
    leaves free. A width number on a wire that ends going right is kept clear of the end."""
    segs = list(zip(pts[:-1], pts[1:]))
    lens = [abs(b[0] - a[0]) + abs(b[1] - a[1]) for a, b in segs]
    (ex0, ey0), (ex1, ey1) = segs[-1]
    wa0, wa = wa, 14
    if width is not None and abs(ey1 - ey0) < 0.5 and ex1 > ex0:
        wa = _nw(width) + 7
    if wa0 is not None:
        wa = wa0
    pos = None
    if name or num is not None:
        k = seg if seg is not None else max(range(len(segs)), key=lambda i: lens[i])
        (ax, ay), (bx, by) = segs[k]
        L = lens[k]
        horiz = abs(by - ay) < 0.5
        if at is not None:
            c = abs(at - (ax if horiz else ay))
        else:
            lo = 8 if (k == 0 and arrow in ("start", "both")) else 3
            hi = L - 3
            if k == len(segs) - 1:
                if width is not None:
                    hi = (L - wa - _nw(width) - 5) if (horiz and bx < ax) else (L - wa - 6 if horiz else L - 9)
                elif arrow in ("end", "both"):
                    hi = L - 9
            c = (lo + hi) / 2
        pos = c / L
        seg = k
    d.wire(pts, name, width, num=num, arrow=arrow, seg=seg, pos=pos, width_at=wa, **kw)


def jwire(d, pts, hops, *args, **kw):
    """wire() with arc jumps at the given crossing points (on this wire's segments)."""
    orig = d.line

    def line(p, arrow="end", color="#000000", sw=0.8, dash=None, jump=True):
        if list(p) == list(pts):
            return d.hop_line(p, hops, sw=sw, arrow=arrow, dash=dash)
        return orig(p, arrow=arrow, color=color, sw=sw, dash=dash, jump=jump)

    d.line = line
    try:
        wire(d, pts, *args, **kw)
    finally:
        d.line = orig


def _pin(d, x, y, text, anchor="start", vertical=False, size=6.5):
    """Port name of a storage box, written inside its edge next to the wire that leaves it (pin
    names inside the box edge, rule D34). vertical=True: bottom edge, text reads bottom-to-top and
    starts at y."""
    F = Diagram.FS
    f = size * F
    w = max(len(text) * f * 0.52, 4)
    if vertical:
        d._cell(x - f * 0.65, y - w, f * 1.3, w, escape(text),
                "text;html=1;strokeColor=none;fillColor=none;align=left;verticalAlign=middle;horizontal=0;"
                f"fontSize={f:.1f};spacing=0;", scaled=True)
        d._mute += 1
        d._t(x + f * 0.35, y, text, size=size, anchor="start", rotate=-90)
        d._mute -= 1
    else:
        d._t(x, y + f * 0.35, text, size=size, anchor=anchor)


def _conn(d, x, y, letter):
    """Connector circle (rule D26, adapted): the wire continues at the circle with the same letter."""
    F = Diagram.FS
    r = 4.4 * F
    d._cell(x - r, y - r, 2 * r, 2 * r, f"<b>{letter}</b>",
            f"ellipse;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor={LINE};strokeWidth=0.8;"
            f"fontSize={6.5 * F:.1f};spacing=0;", scaled=True)
    d._mute += 1
    d.items.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.1f}" fill="#ffffff" stroke="{LINE}" stroke-width="0.8"/>')
    d._t(x, y + 2.4 * F, letter, size=6.5, weight="bold")
    d._mute -= 1
    return r


def _arb(d, x, y, w, h, out, policy, inputs, name_at=None):
    """acd_trans_arb as a green trapezoid: input numbers inside the wide side (0 = first), the policy
    written along it (rotated for left / right arbiters, horizontal in the lower half for down ones).
    name_at: y of the rotated name (left / right) or x of the name (down)."""
    from svgdiag import FONT
    b = d.mux(x, y, w, h, "", out=out, size=7)
    F = Diagram.FS
    for c, t in inputs:
        if out == "right":
            d._t(x + 3, c - 2.5, t, size=6.5, weight="bold", anchor="start")
        elif out == "left":
            d._t(x + w - 3, c - 2.5, t, size=6.5, weight="bold", anchor="end")
        elif out == "down":
            d._t(c + 2.5, y + 3 + 5 * F, t, size=6.5, weight="bold", anchor="start")
        else:
            d._t(c + 2.5, y + h - 3, t, size=6.5, weight="bold", anchor="start")
    if out in ("left", "right"):
        cx = x + w - 9 if out == "right" else x + 9     # name at the narrow side, numbers at the wide side
        cy = y + h / 2 if name_at is None else name_at
        f = 7 * F
        tw = len(policy) * f * 0.52
        d._cell(cx - f * 0.65, cy - tw / 2, f * 1.3, tw, escape(policy),
                "text;html=1;strokeColor=none;fillColor=none;align=center;verticalAlign=middle;horizontal=0;"
                f"fontSize={f:.1f};spacing=0;", scaled=True)
        d.items.append(f'<text x="{cx:.1f}" y="{cy:.1f}" font-family="{FONT}" font-size="{f:.1f}" '
                       f'text-anchor="middle" dominant-baseline="middle" '
                       f'transform="rotate(-90 {cx:.1f} {cy:.1f})">{escape(policy)}</text>')
    else:
        cx = x + w / 2 if name_at is None else name_at
        if out == "down":
            d._t(cx, y + h - 4 - 1.2 * F, policy, size=7)
        else:
            d._t(cx - 10, y + h - 3, policy, size=7, anchor="end") if False else d._t(cx, y + 3 + 6.2 * F, policy, size=7)
    return b


def _wslash(d, x, y, width, vertical):
    """Width mark (45 degree slash and the width) on a wire at (x, y)."""
    d.line([(x - 3, y + 4), (x + 3, y - 4)], arrow=None, sw=0.8, jump=False)
    if vertical:
        d.text(x + 4, y + 6, str(width), size=6, anchor="start")
    else:
        d.text(x + 1, y - 5, str(width), size=6, anchor="start")


def _hop(d, x, y, r=4):
    """Arc jump of a horizontal bus over the vertical wire at x (the draw.io edges jump by themselves)."""
    d._mute += 1
    d.items.append(f'<line x1="{x - r:.1f}" y1="{y:.1f}" x2="{x + r:.1f}" y2="{y:.1f}" stroke="#ffffff" stroke-width="3"/>')
    d.items.append(f'<path d="M{x - r:.1f},{y:.1f} A{r},{r} 0 0 1 {x + r:.1f},{y:.1f}" fill="none" stroke="{LINE}" stroke-width="1.6"/>')
    d._mute -= 1


def translate_unit(path):
    """Figure 7-1. The TLB Queue is drawn with its real arbiters (iommu_acd_tlb_queue.sv), each one
    next to the wire it drives. acd_trans_arb.sv: ARB_TYPE 0 = fixed priority, input 0 first (with
    req_prior_i = 0, sel = ~req_d[left]); ARB_TYPE 1 = round robin (rr_prior = ~gnt_q & req_d). The
    walk-request and lookup arbiters have a second, 2-input stage whose input 0 is the debug entry
    (dbgmux_*[0]). The entry ports that feed the arbiters are named inside the entry stack."""
    XI = ((330, 40), (380, 36), (420, 20), (445, 30), (500, 16), (512, 10), (640, 40), (730, 60), (800, 24), (815, 30), (850, 90), (880, 30), (900, 30), (905, 30), (922, 34), (930, 16), (950, 14),
          (980, 34), (1076, 18), (1100, 16),
          # de-congestion: room between the port names on top of the entries (460), between the wires to
          # Configuration and Control (530 to 585) and between the four Micro TLB / Main TLB wires (1000 to 1040)
          (460, 24), (530, 12), (560, 12), (585, 12), (1000, 14), (1020, 14), (1040, 14))          # room inserted in x (at, units)
    YI = ((96, 24), (139, 56), (190, 86), (300, 80), (470, 52), (560, 54))                              # room inserted in y

    def X(x):
        return x + sum(dx for at, dx in XI if x >= at)

    def Y(y):
        return y + sum(dy for at, dy in YI if y >= at)
    W, H = X(1130), Y(646)
    LS = 130                                       # left shift of the neighbours (room for the left labels)
    XB = 84 - LS                                   # bracket / left end of the left wires
    d = DK(W, H, ref=(1130, 646))
    F = Diagram.FS
    YC = H - 28                                    # top of the Configuration and Control tag
    # ---------------------------------------------------------------- geometry
    QL, QT, QB, QR = X(232), Y(60), Y(478), X(874)             # TLB Queue region
    EX0, EY0, EX1, EY1 = X(350), Y(140), X(728) + 26, Y(228)        # stack of the 8 entries
    R_TREQ, R_TACK, R_CRED = Y(152), Y(186), Y(98)
    R_DREQ, R_DACK = Y(250), Y(274)
    DX0, DY0, DX1, DY1 = X(244), Y(236), X(340), Y(299) + 30        # debug entry
    TL = X(926)                                       # left edge of the TLB regions
    MS0, MS1 = X(968), X(1076)                           # Main TLB store
    MU0 = X(966)                                      # Micro TLB store
    # ---------------------------------------------------------------- neighbours
    d.tag(-48 - LS, (R_TACK + R_CRED) / 2 - 16, 120, 32, "Bus Handler")
    bx, by = d.bracket(XB, R_CRED - 4, R_TACK + 4, opens="right")
    d.line([(bx, by), (72 - LS, by)], arrow=None, sw=1.3)
    d.tag(-48 - LS, (R_DREQ + R_DACK) / 2 - 26, 120, 52, "Debug\nTranslation")
    bx, by = d.bracket(XB, R_DREQ - 4, R_DACK + 4, opens="right")
    d.line([(bx, by), (72 - LS, by)], arrow=None, sw=1.3)
    R_PM = Y(452)
    d.tag(-48 - LS, R_PM - 26, 120, 52, "Performance\nMonitor", size=7.5)
    d.tag(QL + 8, YC, W - QL - 22, 24,
          "Configuration and Control (walk requests and results, faults, invalidations, CSRs)")
    # ---------------------------------------------------------------- frame
    d.frame(88 - LS, 28, W - 88 - 6 + LS, YC - 8 - 28)
    d.label(96 - LS, 50, "Translate Unit", size=10, anchor="start", weight="bold")

    # ================================================================ TLB Queue
    d.region(QL, QT, QR - QL, QB - QT, "TLB Queue", at="left")
    d.store(EX0, EY0, EX1 - EX0, EY1 - EY0, "", n=3)
    ECX = (EX0 + EX1) / 2 - 10
    ECY = (EY0 + EY1) / 2 - 4
    d.text(ECX, ECY, "Entry [i]", size=9, weight="bold")
    d.text(ECX, ECY + 12 * F, "i = 0 ... 7, flops", size=8.5)
    d.store(DX0, DY0, DX1 - DX0, DY1 - DY0, "")
    d.text((DX0 + DX1) / 2, DY0 + 11 * F, "Debug entry", size=9, weight="bold")

    # ---- left side: translation request in, response arbiter, MRIF credit
    LX = 172                                       # centre of the names on the left wires
    # aligned groups (wirealign.py): call-outs, names and widths of parallel wires in common columns; the
    # named groups are drawn at the end (key_panel), so that they keep clear of everything else
    LEFT, CFG, TLB, ROWS, BOT = (d.align("left"), d.align("cfg", wend="bottom"), d.align("tlb"),
                                 d.align("rows"), d.align("bot", wend="bottom", pad=1.2, npad=1.5))
    with LEFT:
        wire(d, [(XB, R_TREQ), (EX0, R_TREQ)], "translate_req_*", 105, num=1, bus=True, at=(XB + QL) / 2)
    TA_X, TA_W, TA_Y, TA_H = 272, 50, R_TACK - 32, 76        # response arbiter (8 to 1, fixed); tall enough for its name
    R_TAI = TA_Y + TA_H - 12
    _arb(d, TA_X, TA_Y, TA_W, TA_H, "left", "fixed", [(R_TAI, "0-7")])
    wire(d, [(EX0, R_TAI), (TA_X + TA_W, R_TAI)], None, None, bus=True)
    _pin(d, EX0 + 4, R_TAI, "translate_ack_*")
    with LEFT:
        wire(d, [(TA_X, R_TACK), (XB, R_TACK)], "translate_ack_*", 119, num=1, bus=True, at=(XB + QL) / 2 + 22)
    # MRIF credit (top left): 1-bit credit counter, round-robin credit arbiter over the stack
    CNX, CNY, CNW, CNH = QL + 128, Y(84) + 4, 132, 90
    d.counter(CNX, CNY, CNW, CNH, "MRIF credit\ncounter", sub="mrif_credit_cnt", size=8)
    with LEFT:
        wire(d, [(XB, R_CRED), (CNX, R_CRED)], "mrif_credit_grant_valid", 1, at=(XB + QL) / 2 - 10,
             wa=CNX - QL + 24)
    CA_C, CA_W, CA_Y, CA_H = X(474) + 66, 128, Y(104), 44
    _arb(d, CA_C - CA_W / 2, CA_Y, CA_W, CA_H, "up", "round robin", [(CA_C, "0-7")])
    R_CNT = CNY + 8
    d.line([(CNX + CNW, R_CNT), (CA_C, R_CNT), (CA_C, CA_Y)])
    wire(d, [(CA_C, EY0), (CA_C, CA_Y + CA_H)], None, None)
    _pin(d, CA_C + 3, EY0 + 9, "mrif_credit_req_o")
    XCG = CNX + CNW + 18
    R_GNT = CA_Y + CA_H / 2
    wire(d, [(CA_C - CA_W / 2 + 4, R_GNT), (XCG, R_GNT), (XCG, EY0)], None, 8, wa=13)
    d.junction(XCG, R_GNT)                         # the grant also decrements the counter
    d.wire([(XCG, R_GNT), (CNX + CNW, R_GNT)], None, None)
    _pin(d, XCG + 3, EY0 + 9, "mrif_credit_ack_i")

    # ---- debug entry
    with LEFT:
        wire(d, [(XB, R_DREQ), (DX0, R_DREQ)], "dbg_translate_req_*", 105, num=2, bus=True, at=(XB + QL) / 2 - 14,
             wa=46)
        wire(d, [(DX0, R_DACK), (XB, R_DACK)], "dbg_translate_ack_*", 119, num=2, bus=True, at=(XB + QL) / 2 + 22)
    XDL = X(322) + 50
    _pin(d, XDL - 3, DY1 - 10, "lookup_req_*", anchor="end")
    d.line([(XDL, DY1), (XDL, DY1 + 8)], arrow=None, sw=1.6)
    _conn(d, XDL, DY1 + 8 + 4.4 * F, "A")

    # ---- walk requests: entry arbiter under the stack, debug stage under the debug entry
    P8X, P8W, P8Y, P8H = X(388), 62, EY1 + 38, 46
    P8C = P8X + P8W / 2
    _arb(d, P8X, P8Y, P8W, P8H, "down", "fixed", [(P8C, "0-7")])
    wire(d, [(P8C, EY1), (P8C, P8Y)], None, "8x105", bus=True, wa=12)
    _pin(d, P8C + 3, EY1 - 8, "ptw_req_*")
    P2X, P2W, P2Y, P2H = X(250), 70, Y(386), 42
    PI0, PI1 = X(268), X(300)
    _arb(d, P2X, P2Y, P2W, P2H, "down", "fixed", [(PI0, "0"), (PI1, "1")])
    R_DMX = Y(372)
    with d.align("one1"):                          # single wire, drawn at the end: label clear of every line
        wire(d, [(P8C, P8Y + P8H), (P8C, R_DMX), (PI1, R_DMX), (PI1, P2Y)], "dbgmux_ptw_req_*[1]", None,
             bus=True, seg=1, at=(P8C + PI1) / 2 - 8)
    _wslash(d, PI1, R_DMX - 12 + 0.01, 105, True) if False else None
    wire(d, [(PI0, DY1), (PI0, P2Y)], None, None, bus=True)
    _pin(d, PI0 - 3, DY1 - 18, "ptw_req_*", anchor="start") if False else _pin(d, DX0 + 4, DY1 - 34, "ptw_req_*")
    PO = P2X + P2W / 2
    # ---- fault reports
    FAX, FAW = X(448), 62
    FAC = FAX + FAW / 2
    _arb(d, FAX, P8Y, FAW, P8H, "down", "fixed", [(FAC, "0-7")])
    wire(d, [(FAC, EY1), (FAC, P8Y)], None, "8x192", bus=True, wa=12)
    _pin(d, FAC + 3, EY1 - 8, "fault_rpt_*")

    # ---- lookup: entry arbiter above the stack, debug stage at the top right
    L8C, L8W, L8Y, L8H = X(600) + 70, 86, Y(104) - 2, 48
    _arb(d, L8C - L8W / 2, L8Y, L8W, L8H, "up", "fixed", [(L8C, "0-7")])  # noqa
    wire(d, [(L8C, EY0), (L8C, L8Y + L8H)], None, "8x102", bus=True, wa=8)
    _pin(d, L8C + 3, EY0 + 13, "lookup_req_*")
    L2X, L2Y, L2W, L2H = X(826), Y(66) + 2, 42, 52
    R_L20, R_L21 = L2Y + 12, L2Y + L2H - 12
    L2O = L2Y + L2H / 2
    _arb(d, L2X, L2Y, L2W, L2H, "right", "fixed", [(R_L20, "0"), (R_L21, "1")])
    with d.align("one2"):                          # single wire, drawn at the end: label clear of every line
        wire(d, [(L8C, L8Y), (L8C, R_L21), (L2X, R_L21)], "dbgmux_lookup_req_*[1]", 102, bus=True, seg=1, wa=64)
    _conn(d, L2X - 12 - 4.4 * F, R_L20, "A")
    d.line([(L2X - 12, R_L20), (L2X, R_L20)], sw=1.6)

    # ---- update and internal invalidation arbiters (to the Main TLB), lanes under the stack
    XI_AK, XI_RQ, XU_AK, XU_RQ = X(646), X(670) + 12, X(694) + 12, X(718) + 22
    MT = Y(344)                                       # top of the Main TLB store
    R_UO, R_UAK, R_IO, R_IAK = MT + 34, MT + 62, MT + 114, MT + 162
    UA_X, UA_W = X(742), 58
    _arb(d, UA_X, R_UO - 24, UA_W, 48, "right", "fixed", [(R_UO + 12, "0-7")])
    wire(d, [(XU_RQ, EY1), (XU_RQ, R_UO + 12), (UA_X, R_UO + 12)], None, "8x281", bus=True, wa=66)
    _pin(d, XU_RQ, EY1 - 4, "update_req_*", vertical=True)
    _arb(d, UA_X, R_IO - 24, UA_W, 48, "right", "fixed", [(R_IO + 12, "0-7")])
    wire(d, [(XI_RQ, EY1), (XI_RQ, R_IO + 12), (UA_X, R_IO + 12)], None, "8x106", bus=True, wa=66)
    _pin(d, XI_RQ, EY1 - 4, "invalid_req_*", vertical=True)

    # ================================================================ TLBs and result multiplexer
    MB = 134                                        # bottom of the Micro TLB store
    d.region(TL, 38, W - 16 - TL, MB + 22 - 38, "Micro TLB", at="center")
    d.store(MU0, 78, MS1 - MU0, MB - 78, "32 entries", sub="flops", size=8.5)
    MSB = QB - 20
    d.region(TL, MT - 44, W - 16 - TL, MSB + 8 - MT + 44, "Main TLB", at="left")
    d.store(MS0, MT, MS1 - MS0, MSB - MT, "536 entries", sub="cabins and\nbanked RAMs", size=8.5)
    RMX, RMY, RMH = X(884), Y(184) + 50, 108
    R_FA, R_LA, R_MA = RMY + 26, RMY + RMH / 2, RMY + RMH - 26     # Micro TLB on top, Main TLB below
    RMW = 32
    d.mux(RMX, RMY, RMW, RMH, "result mux", out="left", size=7)
    d._t(RMX + RMW - 3, R_FA - 2.5, "2", size=6.5, weight="bold", anchor="end")
    d._t(RMX + RMW - 3, R_MA - 2.5, "1", size=6.5, weight="bold", anchor="end")   # Main TLB first
    # internal / ATD invalidation arbiter (U_entry_invalid_req_arb: 2 to 1, fixed, input 0 first)
    IVX, IVW = X(934), 36
    R_IV1 = R_IO + 24
    _arb(d, IVX, R_IO - 14, IVW, 52, "right", "fixed", [(R_IO, "0"), (R_IV1, "1")])
    R_IVO = R_IO + 12

    # ================================================================ wires to and from the TLBs
    # 3 lookups and results, 4 Main TLB results
    with d.align("one3"):                          # single wire, drawn at the end: label clear of every line
        wire(d, [(L2X + L2W, L2O), (MU0, L2O)], "lookup_req_*", 102, num=3, bus=True, at=(L2X + L2W + TL) / 2)
    XF = MU0 + 12
    with d.align("one4"):                          # single wire, drawn at the end: label clear of every line
        wire(d, [(XF, MB), (XF, R_FA), (RMX + RMW, R_FA)], "ftlb_lookup_ack_*", None, num=3, bus=True, seg=0,
             at=(MB + 14 + R_FA) / 2 - 4)
    _wslash(d, (RMX + RMW + XF) / 2 - 10, R_FA, 184, False)
    d.flop(XF, MB + 8, horizontal_wire=False)     # lookup result registered in the Micro TLB entries
    d.cycle_cut(MB + 8, XF, XF, vertical=False, ext=5)
    XM = X(920)
    R_MO = MT + 16
    with d.align("one5"):                          # single wire, drawn at the end: label clear of every line
        wire(d, [(MS0, R_MO), (XM, R_MO), (XM, R_MA), (RMX + RMW, R_MA)], "mtlb_lookup_ack_*", None, num=4,
             bus=True, seg=1, at=(R_MA + R_MO) / 2 - 4)
    _wslash(d, (XM + MS0) / 2 - 6, R_MO, 281, False)
    # select: the valid of the Main TLB result (mtlb_lookup_ack_valid_demux[0]), Main TLB first
    R_SEL = R_MO - 6
    XSL = RMX + 12
    d.junction(XM, R_SEL)
    d.wire([(XM, R_SEL), (XSL, R_SEL), (XSL, RMY + RMH - 6)], None, None, sel=True)
    with d.align("one6"):                          # single wire, drawn at the end: label clear of every line
        wire(d, [(RMX, R_LA), (EX1, R_LA)], "lookup_ack_*", 184, num=3, bus=True)
    # Micro TLB <-> Main TLB
    BY = (MB + MT) / 2 + 6
    TLB.__enter__()
    wire(d, [(X(994), MB), (X(994), MT)], "mtlb_lookup_req_*", 102, num=3, bus=True, at=BY, wa=66)
    wire(d, [(X(1014) + 6, MT), (X(1014) + 6, MB)], "ftlb_mtlb_update_req_*", 281, num=4, bus=True, at=BY)
    wire(d, [(X(1034) + 12, MB), (X(1034) + 12, MT)], "ftlb_mtlb_refill_req_*", 281, num=6, bus=True, at=BY, wa=66)
    wire(d, [(X(1054) + 18, MT), (X(1054) + 18, MB)], "mtlb_invalid_req_*", 106, num=9, bus=True, at=BY)
    TLB.__exit__(None, None, None)
    # 5 updates, 10 internal invalidations
    LXR = (UA_X + UA_W + QR) / 2                    # names left of the TLB Queue region edge
    ROWS.__enter__()
    wire(d, [(UA_X + UA_W, R_UO), (MS0, R_UO)], "update_req_*", 281, num=5, bus=True, wa=MS0 - XM + 60,
         at=LXR)
    wire(d, [(MS0, R_UAK), (XU_AK, R_UAK), (XU_AK, EY1)], "update_ack_*", 281, num=5, bus=True, seg=0,
         at=LXR, wseg=0)
    wire(d, [(UA_X + UA_W, R_IO), (IVX, R_IO)], "tlbq_invalid_req_*", 106, num=10, bus=True, wa=60,
         at=LXR)
    ROWS.__exit__(None, None, None)
    wire(d, [(IVX + IVW, R_IVO), (MS0, R_IVO)], None, None, bus=True)
    with ROWS:
        wire(d, [(MS0, R_IAK), (XI_AK, R_IAK), (XI_AK, EY1)], "tlbq_invalid_ack_*", 106, num=10, bus=True,
             seg=0, at=LXR, wseg=0)

    # ================================================================ to and from Configuration and Control
    BM = (QB + YC - 8) / 2
    BI = (EY1 + QB) / 2 + 24                       # names of the wires that run through the TLB Queue region
    with d.align("one7"):                          # single wire, drawn at the end: label clear of every line
        wire(d, [(PO, P2Y + P2H), (PO, YC)], "ptw_req_*", 105, num=7, bus=True, at=BM, wa=24)
    CFG.__enter__()
    X_PA, X_CM, X_Q2, X_PI = X(520), X(546) + 12, X(572) + 20, X(598) + 28
    X_CG = X_PI + 46                               # equal pitch (46) with the wires on its left: room for "840"
    wire(d, [(X_PA, YC), (X_PA, EY1)], "ptw_ack_*", 187, num=7, bus=True, at=BI)
    wire(d, [(FAC, P8Y + P8H), (FAC, YC)], "fault_rpt_*", 192, num=8, bus=True, at=BI, wa=24)
    wire(d, [(X_Q2, EY1), (X_Q2, YC)], "qinfo2_inv", 16, at=BI, wa=24)
    wire(d, [(X_PI, EY1), (X_PI, YC)], "ptwreqinfo2_ptw", 840, bus=True, at=BI, wa=24)
    wire(d, [(X_CM, YC), (X_CM, EY1)], "csr_ddtp_iommu_mode", 4, at=BI)
    wire(d, [(X_CG, YC), (X_CG, EY1)], "csr_fctl_gxl", 1, at=BI)
    CFG.__exit__(None, None, None)
    # invalidations and status between the TLBs and Configuration and Control
    BT = (MSB + YC - 8) / 2 - 6
    BOT.__enter__()
    for x, n, wd, up, num, bus in ((X(1010), "trans_unit_ecc_err_o", 2, False, None, False),
                                   (X(1040), "inv_tlbcache_ack_*", 106, False, 9, True)):
        pts = [(x, YC), (x, MSB)] if up else [(x, MSB), (x, YC)]
        wire(d, pts, n, wd, num=num, bus=bus, at=BT, wa=18)
    # inv_tlbcache_req_* goes into input 1 of the invalidation arbiter
    XIV = X(912)
    jwire(d, [(XIV, YC), (XIV, R_IV1), (IVX, R_IV1)], [(XIV, R_IAK)], "inv_tlbcache_req_*", 106, num=9,
          bus=True, seg=0, at=BT, wseg=0)
    # multi_hit_check and csr_fctl_gxl also go to the Micro TLB (the Main TLB copies are drawn as one wire each)
    XGX, XMC = X(1088), X(1110) - 3                # 3 units left: room for its width "1" before the frame
    R_GXU, R_MCU = 92, 76
    wire(d, [(XGX, YC), (XGX, R_GXU), (MS1, R_GXU)], "csr_fctl_gxl", 1, seg=0, at=BT, wseg=0)
    wire(d, [(XMC, YC), (XMC, R_MCU), (MS1, R_MCU)], "multi_hit_check", 1, seg=0, at=BT, wseg=0)
    BOT.__exit__(None, None, None)
    R_GXM = MT + 50
    d.junction(XGX, R_GXM)
    d.wire([(XGX, R_GXM), (MS1, R_GXM)], None, None)
    # event register of the TLB Queue (riscv_hpmevt_intf_o, U_riscv_hpm): samples each walk result
    HPX, HPY, HPW, HPH = X(372) - 8, Y(438) - 11, 60, 50
    d.block(HPX, HPY, HPW, HPH, "HPM\nevent", size=7, fill="#f5f5f5", stroke="#666666")
    R_HE = HPY + HPH / 2
    d.junction(X_PA, R_HE)
    d.hop_line([(X_PA, R_HE), (HPX + HPW, R_HE)], [(FAC, R_HE)], sw=1.6, arrow="end")
    jwire(d, [(HPX, R_HE), (XB, R_HE)], [(PO, R_HE)], "riscv_hpmevt_intf[1]", 99, at=(XB + PO) / 2 - 6)
    # the Performance Monitor neighbour: brace and stub like the other neighbours, so the tag is connected
    bx, by = d.bracket(XB, R_HE - 8, R_HE + 8, opens="right")
    d.line([(bx, by), (72 - LS, by)], arrow=None, sw=1.3)
    d.flop(HPX - 20, R_HE)
    d.cycle_cut(HPX - 20, R_HE, R_HE, ext=10)
    # Micro TLB entries: the lookup result is registered in the entry
    d.key_panel([
        (1, "Translation requests", "From the Bus Handler, and their responses."),
        (2, "Debug translations", "Run in the debug entry of the TLB Queue."),
        (3, "Lookups", "Micro TLB first, then Main TLB on a miss; Micro TLB hits back."),
        (4, "Main TLB results", "To the TLB Queue; a hit also fills the Micro TLB."),
        (5, "Updates", "Cacheable walk results, written into the Main TLB."),
        (6, "Victim write-backs", "Entries evicted from the Micro TLB, into the Main TLB."),
        (7, "Walks", "Walk requests of the misses to the ATD, and the walk results."),
        (8, "Fault reports", "Faults found here, for the Fault Queue of the ATD."),
        (9, "Invalidations", "From the ATD to the Main TLB, then to the Micro TLB."),
        (10, "Internal invalidations", "Of a page, before a walk that sets a D bit."),
    ], side="bottom", cols=5, pt=7.5, num_size=8)
    d.save(path)


def tlb_queue_entry(path):
    d = Diagram(600, 410)
    A, B, C = 90, 300, 500
    F = "#dbeef4"
    for n, x, y in [("IDLE", A, 30), ("LOOKUP", A, 130), ("WAIT_DEPEND", B, 130), ("RELOOK", C, 130),
                    ("TRANSLATE", A, 220), ("MRIF", B, 220), ("UPDATE", A, 310), ("UPACK", B, 310),
                    ("OUTPUT", C, 310), ("FAULT_RPT", C, 390)]:
        d.terminal(x, y, 110, 30, n, fill=F, size=8.5)
    sz = 7.5
    # IDLE
    d.line([(A, 45), (A, 115)]); d.label(A + 6, 64, "request accepted", size=sz, anchor="start")
    d.line([(145, 30), (580, 30), (580, 310), (555, 310)])
    d.label(360, 24, "Off or Bare mode, or device ID wider than the DDT mode allows", size=sz)
    # LOOKUP (RELOOK leaves the same way when its result comes back in the same cycle)
    d.line([(145, 130), (245, 130)]); d.label(195, 112, "miss, older\nidentical request", size=sz)
    d.line([(355, 130), (445, 130)]); d.label(400, 124, "older one done", size=sz)
    d.line([(C, 115), (C, 80), (120, 80), (120, 115)])
    d.label(310, 74, "next cycle (lookup re-issued)", size=sz)
    d.line([(A, 145), (A, 205)])
    d.label(A - 4, 158, "miss, no\ndependency; or\nhit needing a\nD-bit update", size=7, anchor="end")
    d.line([(125, 145), (125, 170), (520, 170), (520, 295)]); d.label(330, 164, "hit", size=sz)
    # TRANSLATE
    d.line([(145, 220), (245, 220)]); d.label(195, 214, "MRIF write", size=sz)
    d.line([(355, 220), (480, 220), (480, 295)]); d.label(418, 214, "credit granted", size=sz)
    d.line([(125, 235), (125, 265), (460, 265), (460, 295)])
    d.label(300, 259, "walk failed, do-not-cache, or MRIF read", size=sz)
    d.line([(A, 235), (A, 295)]); d.label(A + 6, 278, "other result", size=sz, anchor="start")
    d.line([(35, 226), (20, 226), (20, 214), (35, 214)])
    d.label(13, 247, "stays: walk result\nwhile own D-bit\ninvalidation pends", size=7, anchor="start")
    # UPDATE / UPACK
    d.line([(145, 310), (245, 310)]); d.label(195, 304, "accepted", size=sz)
    d.line([(355, 310), (445, 310)]); d.label(400, 304, "acknowledged", size=sz)
    # OUTPUT / FAULT_RPT
    d.line([(C, 325), (C, 375)]); d.label(C + 6, 346, "accepted,\nfault found", size=sz, anchor="start")
    d.line([(445, 390), (8, 390), (8, 30), (35, 30)])
    d.label(240, 384, "report accepted, or DTF set", size=sz)
    d.line([(470, 325), (470, 350), (8, 350)], arrow=None)
    d.label(240, 344, "accepted, no fault", size=sz)
    d.save(path)


def main_tlb(path):
    DX = 26                                  # room added before the steering bar (key-panel text size)
    SA, SB, SC = 60, 16, 16                  # room: before the cabins, cabins to steering bar, bar to banks
    DV = DX + SA + SB                        # shift of the steering bar and the wires under it
    DB = DV + SC                             # shift of the banks and their RAM ports
    W, H = 960 + DB, 518
    d = DK1(W, H, ref=(960, 496))
    # ---------------------------------------------------------------- neighbours
    d.tag(2, 154, 70, 60, "TLB Queue,\nMicro TLB,\ninvalidation\narbiter", size=8)
    bx, by = d.bracket(84, 78, 290, opens="right")
    d.line([(bx, by), (72, by)], arrow=None, sw=1.3)
    YT = 486                                 # top of the tags under the figure
    d.tag(594 + DV, YT, 148, 24, "Configuration and Control")
    d.tag(780 + DB, YT, 118, 24, "Main TLB RAMs")

    # ---------------------------------------------------------------- Main TLB outline
    d.frame(88, 30, 864 + DB, 308)
    d.label(96, 47, "Main TLB", size=10, anchor="start", weight="bold")

    # update input arbiter and cabins
    CX = 320 + SA
    AX = 204                                 # update input arbiter
    _arb(d, AX, 128, 32, 56, "right", "fixed", [(140, "0"), (172, "1")])   # U_upd_cabin_in_arb, refill first
    d.store(CX, 70, 116, 52, "Lookup cabin [c]", sub="c = 0 ... 3", n=4, size=8.5)
    d.store(CX, 138, 116, 62, "Update cabin [c]", sub="c = 0 ... 3", n=4, size=8.5)
    d.store(CX, 220, 116, 76, "Invalidation\ncabin [c]", sub="c = 0 ... 3", n=4, size=8.5)

    # bank groups (replicated: 4KB, 2MB, 1GB, 512GB)
    GL, GT, GW, GH = 456 + SA, 48, 476 + DX + SB + SC, 276
    for k in (3, 2, 1):
        d.rect(GL + 4 * k, GT - 4 * k, GW, GH, fill="#ffffff", stroke=svgdiag.NESTED_STROKE, sw=svgdiag.NESTED_SW)
    d.region(GL, GT, GW, GH, "Bank group [g]", at="left")
    VX, BX = 602 + DV, 738 + DB
    d.vbar(VX, 68, 20, 236, "STEER / MERGE BY BANK INDEX", size=7.5)
    BW = 176
    d.store(BX, 74, BW, 222, "", n=4)
    d.text(BX + BW / 2, 96, "Bank [b]", size=9, weight="bold")
    d.text(BX + BW / 2, 114, "cabin arbiters, stages:", size=8.5)
    # bank pipeline: one register per stage. Cycle lines only where the step is exactly one cycle:
    # rd0 -> match1 (RAM read latency + tag match). wr2 takes 2 cycles when it reads or writes a RAM
    # (do_ram_write_cnt / do_ram_read_cnt, iommu_acd_mtlb_bank_wr2.sv:176-189), so no line at the
    # wr2 or ack3 registers (match1 -> wr2 -> ack3 are not one cycle apart).
    for k, st in enumerate(("rd0", "match1", "wr2", "ack3")):
        cx = BX + 28 + 40 * k
        d.text(cx, 138, st, size=8)
        d.flop(cx, 211, w=14, h=102)
        if k < 2:
            d.cycle_cut(cx, 160, 262)
    d.label(GL + 6, GT + GH - 8, "g = 0 4KB, 1 2MB, 2 1GB, 3 512GB", size=7.5, anchor="start")

    # ================================================================ wires
    # 1 requests in, results out
    with d.align(widths="consumer"):
        wire(d, [(84, 82), (CX, 82)], "lookup_req_*", 102, num=1, bus=True)
        wire(d, [(CX, 108), (84, 108)], "lookup_ack_*", 281, num=3, bus=True)
        wire(d, [(AX + 32, 156), (CX, 156)], "upd_update_req_*", 281, bus=True, at=AX + 32 + 56)
        wire(d, [(CX, 192), (84, 192)], "update_ack_*", 281, num=3, bus=True, at=272)
        wire(d, [(84, 232), (CX, 232)], "invalid_req_*", 106, num=1, bus=True)
        wire(d, [(CX, 258), (84, 258)], "invalid_ack_*", 106, num=3, bus=True)
        wire(d, [(CX, 284), (84, 284)], "invalid_req_*_o", 106, num=4, bus=True)
    with d.align(wend="left"):                # short wires into the arbiter: widths at the bracket end
        wire(d, [(84, 140), (AX, 140)], "refill_req_*", 281, num=1, bus=True)
        wire(d, [(84, 172), (AX, 172)], "update_req_*", 281, num=1, bus=True)
    # 2 cabins <-> bank groups
    CR = CX + 116
    # no line through the cabins: each cabin is a state machine that holds its request until all
    # bank answers are collected (iommu_acd_mtlb_lkp_cabin.sv:107-168)
    with d.align(widths="consumer"):
        wire(d, [(CR, 82), (VX, 82)], "lkp_lkp2bank_req_*[g]", "4x108", num=2, bus=True, at=(GL + VX) / 2 - 8)
        wire(d, [(VX, 108), (CR, 108)], "lkp_bank2lkp_ack_*[g]", "4x282", num=2, bus=True, wa=26)
        wire(d, [(CR, 156), (VX, 156)], "upd_upd2bank_req_*[g]", "4x287", num=2, bus=True, at=(GL + VX) / 2 - 8)
        wire(d, [(VX, 184), (CR, 184)], "upd_bank2upd_ack_*[g]", "4x281", num=2, bus=True, wa=26)
        wire(d, [(CR, 242), (VX, 242)], "inv_inv2bank_req_*[g]", "4x113", num=2, bus=True, at=(GL + VX) / 2 - 8)
        wire(d, [(VX, 270), (CR, 270)], "inv_bank2inv_ack_*[g]", "4x106", num=2, bus=True, wa=26)
    # steering to the banks
    with d.align(widths="consumer"):
        wire(d, [(VX + 20, 82), (BX, 82)], "bank_lkp_req_*[b]", "4x108", bus=True)
        wire(d, [(BX, 108), (VX + 20, 108)], "bank_lkp_ack_*[b]", 282, bus=True)
        wire(d, [(VX + 20, 156), (BX, 156)], "bank_upd_req_*[b]", "4x287", bus=True)
        wire(d, [(BX, 184), (VX + 20, 184)], "bank_upd_ack_*[b]", 281, bus=True)
        wire(d, [(VX + 20, 242), (BX, 242)], "bank_inv_req_*[b]", "4x113", bus=True)
        wire(d, [(BX, 270), (VX + 20, 270)], "bank_inv_ack_*[b]", 106, bus=True)
    # 5 RAM ports (4KB group shown; b01_*, b10_*, b11_* for the others)
    with d.align():
        for x, n, wd in ((790 + DB, "b00_tram_*", 121), (816 + DB, "b00_iram_*", 95), (842 + DB, "b00_dram_*", 87),
                         (868 + DB, "b00_uram_*", 7)):
            wire(d, [(x, 296), (x, YT)], n, wd, num=5, bus=True, arrow="both", at=(338 + YT) / 2 + 4)
    # 6 status and controls
    with d.align(widths="consumer"):
        wire(d, [(626 + DV, YT), (626 + DV, GT + GH)], "csr_fctl_gxl_i", 1, num=6)
        wire(d, [(652 + DV, YT), (652 + DV, GT + GH)], "multi_hit_check_i", 1, num=6)
        wire(d, [(678 + DV, GT + GH), (678 + DV, YT)], "ecc_err_o", 2, num=6)
    # the multi-hit outputs of the banks are left open in the TLB wrapper
    wire(d, [(704 + DV, GT + GH), (704 + DV, YT - 34)], "multi_hit_fault_o", 4, num=6, arrow=None,
         at=(338 + YT - 34 - 20) / 2)
    d.text(696 + DV, YT - 24, "not connected", size=6.5, anchor="start")
    # per-configuration values
    d.param_table(12, 352, [34, 150, 40, 46, 184], [
        ["S.No.", "Parameter", "LITE", "Default", "Description"],
        ["1", "Cabins of each kind (c)", "4", "2", "Lookup, update, invalidation"],
        ["2", "Banks in the 4KB group (b)", "4", "8", "Selected by the bank index"],
        ["3", "Ways per 4KB bank", "8", "16", "Tag, itag, data RAM per way"],
        ["4", "Banks / ways, other groups", "2 / 2", "2 / 2", "2MB, 1GB and 512GB groups"],
    ])
    d.key_panel([
        (1, "Requests", "Lookups, updates (Micro TLB refills first) and invalidations into their cabins."),
        (2, "Bank requests and responses", "From each cabin to every page-size group, and the answers."),
        (3, "Results", "Lookup results and fills, and the update and invalidation acknowledgements."),
        (4, "Micro TLB invalidation", "From an invalidation cabin once the groups have acknowledged."),
        (5, "RAM ports", "Tag, invalidation-tag, data and PLRU RAMs of each bank, outside the Main TLB."),
        (6, "Controls and errors", "GXL and multi-hit check in; ECC errors out."),
    ], side="bottom", cols=3, num_size=8)
    d.save(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build(translate_unit, os.path.join(OUT, "fig-06-01-translate-unit.svg"), landscape=True)
    # fig-05-02 / fig-06-02 / fig-12-02 (state diagrams) are drawn by states.py
    build(main_tlb, os.path.join(OUT, "fig-06-03-main-tlb.svg"), landscape=True)

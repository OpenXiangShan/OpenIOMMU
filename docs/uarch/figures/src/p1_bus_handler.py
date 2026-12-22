"""Figure Bus Handler Internal Structure (fig-05-01), profile H1 (block detail + data-path kinds).

Every wire name, width and arrow direction is taken from rtl_acd/bus_handler (LITE configuration).
Widths count every payload bit of a bundle (fields, bus token, fault and MRIF markers), not valid/ready.
Changes after the RTL review (review/rtl_g2.md, fig-05-01):
  * Master Interface: mst_w2m_* and mst_r2m_* go straight into the master register slices; each order
    queue is pushed from a branch (AW queue on the last W beat, AR queue on the AR handshake) and is a
    side record (iommu_acd_bus_handler_mst_intf.sv:283, 419);
  * R and B response multiplexers (memory vs Error Responder), each selected by the fault bit of the
    order-queue entry of the response ID (mst_intf.sv:542-552), dashed selects from the queues;
  * Error Responder fed by err_ar* (AR queue) and err_aw* / err_w* (AW queue); its R and B outputs are
    registered (slv_err.sv);
  * Transaction Queue: the two 8:1 fixed arbiters (translation U_ptw_req_arb, issue U_bus_acc_arb,
    trans_queue.sv:329, 355); the issue output branches to the Issue FIFO (writes) and the MRIF Agent
    (reads);
  * HPM event register (U_riscv_hpm, bus_handler_top.sv:480) taps the translation request handshake;
  * token release: r2s (last R beat) and b2s handshakes with their tokens clear the Token pool
    (slv_intf.sv:396-402);
  * flop on w2m_w* (RAM-type W Data RAM read register, w_buf.sv:200-210);
  * widths: s2q_* 183, mrif_* 73, r2m / w2m bundles 137 (+297), responses with their token.
Every remaining crossing carries an arc jump.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from svgdiag_v2 import DiagramV2, Diagram   # noqa: E402
import ch05                                  # noqa: E402  (kit helpers: wire, slice_bar)
from ch05 import wire, slice_bar             # noqa: E402
from ch06 import _arb, _wslash                        # noqa: E402  (arbiter with input range and policy)
from keypanel import KeyMixin, build         # noqa: E402
import svgdiag                               # noqa: E402


class DK(KeyMixin, DiagramV2):
    """DiagramV2 with the key panel (the numbered call-outs explained inside the figure).

    The key makes the printed scale smaller. Texts keep their canvas size where they still print at 7 pt
    or more (KeyMixin enlarges the smaller ones to 7 pt). The wires are drawn with the kit text factor
    that prints their names at 7 pt (self.fsw), so that the kit's label-length estimates match the
    enlarged names; everything else keeps the factor of the figure without the key (self.fs0)."""
    CALLOUT_GAP = True

    def __init__(self, w, h, *a, **k):
        super().__init__(w, h, *a, **k)
        self.fs0 = Diagram.FS
        self.fsw = max(self.fs0, 7.0 * 1.006 / (svgdiag.WIRE_LABEL * self.real_scale)) if self.keyed else self.fs0

    def wire(self, *a, **k):
        prev, Diagram.FS = Diagram.FS, self.fsw
        try:
            return super().wire(*a, **k)
        finally:
            Diagram.FS = prev

    def mux(self, *a, **k):                       # the rotated mux name is written at size * FS
        prev, Diagram.FS = Diagram.FS, self.fsw
        try:
            return super().mux(*a, **k)
        finally:
            Diagram.FS = prev

    def key_panel(self, *a, **k):                 # the key numbers: as the call-outs on the wires
        Diagram.FS = self.fsw
        try:
            return super().key_panel(*a, **k)
        finally:
            Diagram.FS = self.fs0

    def drawio(self, *a, **k):
        Diagram.FS = self.fsw                     # edge labels of the draw.io source: the wire-name size
        try:
            return super().drawio(*a, **k)
        finally:
            Diagram.FS = self.fs0

    def widen(self, cuts, ycuts=()):
        """Open extra room after the drawing is made: every x right of a cut moves right by its dx (cuts:
        list of (x, dx)), every y under a y-cut moves down by its dy (ycuts: list of (y, dy)). Lines,
        regions and frames that span a cut get longer; texts, marks and blocks move with their anchor.
        Applied to the SVG items and to the draw.io cells alike, so the editable source keeps the same
        drawing."""
        def f(x):
            return x + sum(dx for c, dx in cuts if x > c)

        def g(y):
            return y + sum(dy for c, dy in ycuts if y > c)

        num = r"-?[0-9]+(?:\.[0-9]+)?"

        def path(d):
            out, toks = [], re.findall(r"[A-Za-z]|" + num, d)
            cmd, k = None, 0
            for t in toks:
                if t.isalpha():
                    cmd, k = t, 0
                    out.append(t)
                    continue
                if (cmd in "MLQTC" and k % 2 == 0) or cmd == "H" or (cmd == "A" and k % 7 == 5):
                    t = f"{f(float(t)):.1f}"
                elif (cmd in "MLQTC" and k % 2 == 1) or cmd == "V" or (cmd == "A" and k % 7 == 6):
                    t = f"{g(float(t)):.1f}"
                k += 1                                   # arc radii and flags stay as they are
                out.append(t)
            res = ""
            for t in out:
                res += t if t.isalpha() else (("" if not res or res[-1].isalpha() else " ") + t)
            return res

        def attr(it, name, fn):
            return re.sub(r'(\s' + name + r')="(' + num + r')"', lambda m: f'{m.group(1)}="{fn(float(m.group(2))):.1f}"', it)

        def item(it):
            if re.match(r"<rect\b", it) and ' width="' in it:
                x = float(re.search(r'\sx="(' + num + ')"', it).group(1))
                y = float(re.search(r'\sy="(' + num + ')"', it).group(1))
                w = float(re.search(r'\swidth="(' + num + ')"', it).group(1))
                h = float(re.search(r'\sheight="(' + num + ')"', it).group(1))
                it = re.sub(r'\swidth="' + num + '"', f' width="{f(x + w) - f(x):.1f}"', it, count=1)
                it = re.sub(r'\sheight="' + num + '"', f' height="{g(y + h) - g(y):.1f}"', it, count=1)
                return attr(attr(it, "x", f), "y", g)
            for n in ("x", "x1", "x2", "cx"):
                it = attr(it, n, f)
            for n in ("y", "y1", "y2", "cy"):
                it = attr(it, n, g)
            it = re.sub(r'\sd="([^"]*)"', lambda m: f' d="{path(m.group(1))}"', it)
            if it.startswith("<polygon") and len(re.search(r'\spoints="([^"]*)"', it).group(1).split()) == 3:
                # an arrowhead moves with its tip (it never stretches across a cut)
                pts_ = [tuple(map(float, p_.split(","))) for p_ in re.search(r'\spoints="([^"]*)"', it).group(1).split()]
                ddx, ddy = f(pts_[0][0]) - pts_[0][0], g(pts_[0][1]) - pts_[0][1]
                return re.sub(r'\spoints="([^"]*)"', ' points="' + " ".join(
                    f"{a + ddx:.1f},{b + ddy:.1f}" for a, b in pts_) + '"', it)
            it = re.sub(r'\spoints="([^"]*)"', lambda m: ' points="' + " ".join(
                f"{f(float(a)):.1f},{g(float(b)):.1f}" for a, b in (p_.split(",") for p_ in m.group(1).split())) + '"', it)
            it = re.sub(r"rotate\((" + num + r") (" + num + r") (" + num + r")\)",
                        lambda m: f"rotate({m.group(1)} {f(float(m.group(2))):.1f} {g(float(m.group(3))):.1f})", it)
            return it

        # a red call-out number and the wire name after it move together, by the move of the name
        items, i = [], 0
        while i < len(self.items):
            it = self.items[i]
            nxt = self.items[i + 1] if i + 1 < len(self.items) else ""
            if it.startswith("<text") and 'fill="#e00000"' in it and nxt.startswith("<text"):
                def xy(t):
                    return (float(re.search(r'\sx="(' + num + ')"', t).group(1)),
                            float(re.search(r'\sy="(' + num + ')"', t).group(1)))
                (cx, cy), (nx, ny) = xy(it), xy(nxt)
                # vertical wire: the number stands upright (rule 6.13) beside the start of the rotated name
                if ("rotate" in nxt and "rotate" not in it and -1 < nx - cx < 26) or \
                        ("rotate" not in it and "rotate" not in nxt and abs(cy - ny) < 0.6):
                    dx, dy = f(nx) - nx, g(ny) - ny
                    for n_, dv in (("x", dx), ("y", dy)):
                        it = re.sub(r'(\s' + n_ + r')="(' + num + r')"', lambda m: f'{m.group(1)}="{float(m.group(2)) + dv:.1f}"', it)
                    it = re.sub(r"rotate\((" + num + r") (" + num + r") (" + num + r")\)",
                                lambda m: f"rotate({m.group(1)} {float(m.group(2)) + dx:.1f} {float(m.group(3)) + dy:.1f})", it)
                    items += [it, item(nxt)]
                    i += 2
                    continue
            items.append(item(it))
            i += 1
        self.items = items
        cells = []
        for c in self.cells:
            if c[0] == "v":
                _, x, y, w, h, val, st = c
                cells.append(("v", round(f(x), 1), round(g(y), 1), round(f(x + w) - f(x), 1),
                              round(g(y + h) - g(y), 1), val, st))
                continue
            _, pts, st, labels, size = c
            new = [(round(f(x), 1), round(g(y), 1)) for x, y in pts]
            L0 = [abs(b[0] - a[0]) + abs(b[1] - a[1]) for a, b in zip(pts, pts[1:])]
            L1 = [abs(b[0] - a[0]) + abs(b[1] - a[1]) for a, b in zip(new, new[1:])]
            lab = []
            for rel, val, vert, bg in labels:          # keep each label at the same point of its wire
                t, acc = (rel + 1) / 2 * sum(L0), 0.0
                for i, l in enumerate(L0):
                    if acc + l >= t or i == len(L0) - 1:
                        (ax, ay), (bx, by) = pts[i], pts[i + 1]
                        q = (t - acc) / l if l else 0
                        px, py = f(ax + (bx - ax) * q), g(ay + (by - ay) * q)
                        (nax, nay) = new[i]
                        tt = sum(L1[:i]) + abs(px - nax) + abs(py - nay)
                        rel = tt / max(sum(L1), 1) * 2 - 1
                        break
                    acc += l
                lab.append((rel, val, vert, bg))
            cells.append(("e", new, st, lab, size))
        self.cells = cells
        self._frames = [(f(x), g(y), f(x + w) - f(x), g(y + h) - g(y), n) for x, y, w, h, n in self._frames]
        self._fills = [(f(x), g(y), f(x + w) - f(x), g(y + h) - g(y), fl) for x, y, w, h, fl in self._fills]
        self.w, self.h = f(self.w), g(self.h)
        self.fx, self.fy = f, g


WIDEN = [(8, 40), (185, 16), (206, 16), (345, 15), (345.5, 15), (551, 110), (744, 46), (780, 80), (793, 14), (847.5, 14),
         (883, 12), (901, 12), (1122, 40)]   # extra room for the wire names (DK.widen)
WIDEN_Y = [(140, 16), (169.1, 8), (300, 12), (375, 44), (558.5, 30)]

KEY = [
    (1, "Read and write requests", "AR and AW, from the device port through the slave register slices."),
    (2, "Admitted requests", "With their bus tokens, into the Transaction Queue."),
    (3, "Write data", "W beats from the device port, into the W Data Buffer."),
    (4, "Translations", "Requests to the Translate Unit, one at a time, and its responses."),
    (5, "Issued requests", "Translated writes to the Issue FIFO, translated reads to the MRIF Agent."),
    (6, "Requests to memory", "Requests and write data, through the MRIF Agent."),
    (7, "Responses", "R and B responses from the memory port to the device port."),
    (8, "Local responses", "Error Responder answers to requests not sent to memory."),
]

OUT = os.path.join(HERE, "..")
REG_FILL, REG_STROKE = "#f5f5f5", "#666666"


def jwire(d, pts, hops, *args, **kw):
    """ch05.wire with arc jumps at the given crossing points (on this wire's segments)."""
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


def wb(d, x, y, width, left=False):
    """Width mark under a horizontal wire (slash at x, the width below the wire, right of the slash), for the
    short device-side and memory-side stubs whose name leaves no room for the width above the wire."""
    d.line([(x - 3, y + 4), (x + 3, y - 4)], arrow=None, sw=0.8, jump=False)
    if left:
        d.text(x - 3, y + 4 + 7.05 / d.real_scale * 0.75, str(width), size=6, anchor="end")
    else:
        d.text(x + 3, y + 4 + 7.05 / d.real_scale * 0.75, str(width), size=6, anchor="start")


def wl(d, x, y, width):
    """Width mark on a vertical wire with the width written left of the slash."""
    d.line([(x - 3, y + 4), (x + 3, y - 4)], arrow=None, sw=0.8, jump=False)
    d.text(x - 4, y + 6, str(width), size=6, anchor="end")


def arb(d, *a, **k):
    """ch06._arb drawn with the wire text factor (its policy name is written at 7 * FS)."""
    Diagram.FS = d.fsw
    try:
        return _arb(d, *a, **k)
    finally:
        Diagram.FS = d.fs0


def bus_handler(path):
    orig_nw = ch05._nw
    try:
        _bus_handler(path)
    finally:
        ch05._nw = orig_nw


def _bus_handler(path):
    W, H = 1224, 716
    d = DK(W, H)
    if d.keyed:   # width numbers print at 7 pt: estimate their length at that size
        ch05._nw = lambda width: len(str(width)) * 0.52 * 7.05 / d.real_scale
    # ---------------------------------------------------------------- row positions
    YARQ, YAWQ = 150, 186                    # device AR / AW rows
    YS = 500                                 # W data row
    YB2S, YR = 618, 651                      # B and R response rows to the device
    OT, OB, OR = 86, YR + 40, 1072           # frame
    # ---------------------------------------------------------------- neighbours
    d.tag(4, 4, 104, 54, "Configuration\nand Control")
    YD0, YD1 = YARQ, YR
    bx, by = d.bracket(62, YD0, YD1, opens="right", stub=10)
    XM = 1160                                # memory bracket
    YMB, YMR = 598, 664                      # memory B and R rows
    YM0, YM1 = 160, YMR
    mx, my = d.bracket(XM, YM0, YM1, opens="left", stub=10)

    # ---------------------------------------------------------------- Bus Handler outline
    d.frame(70, OT, OR - 70, OB - OT)
    d.label(78, OT + 17, "Bus Handler", size=10, anchor="start", weight="bold")
    slice_bar(d, 154, 130, 30, YR + 10 - 130, "SLAVE REGISTER SLICES (2 entries per channel)", 163)

    # ---------------------------------------------------------------- Request Arbiter
    d.region(186, 96, 210, 166, "Request Arbiter", at="left")
    TPX, TPY, TPW, TPH = 214, 204, 120, 44
    d.store(TPX, TPY, TPW, TPH, "Token pool", sub="256 + 256 bits", size=8)
    d.mux(356, 132, 36, 92, "arbiter, 1 first*", out="right", size=7, name_dx=5,
          inputs=[(YARQ, "1"), (YAWQ, "2")])

    # ---------------------------------------------------------------- Transaction Queue
    TX, TXR, TY, TB = 576, 662, 124, 278      # entry store (narrow: room for the 8x105 bundle to the arbiter)
    YACK, YTR, YCR = 172, 218, 274            # right side rows: ack in, request out, credit out
    d.region(552, 96, 188, 232, "Transaction Queue", at="left")
    d.store(TX, TY, TXR - TX, TB - TY, "Entries", sub="8 entries:\nrequest,\nstate,\ndependency", size=8.5)
    TAX, TAW, TAY, TAH = 712, 26, 184, 66     # translation arbiter (8 to 1, fixed, entry 0 first)
    arb(d, TAX, TAY, TAW, TAH, "right", "fixed", [(YTR + 14, "0-7")], name_at=TAY + 18)
    IAX, IAW, IAY, IAH = 596, 56, 290, 38     # issue arbiter (8 to 1, fixed, entry 0 first)
    XIA = IAX + IAW / 2
    arb(d, IAX, IAY, IAW, IAH, "down", "fixed", [(XIA - 12, "0-7")])

    # ---------------------------------------------------------------- HPM event register
    HPX, HPY, HPW, HPH = 802, 100, 44, 42
    d.block(HPX, HPY, HPW, HPH, "HPM\nevent", size=7, fill=REG_FILL, stroke=REG_STROKE)

    # ---------------------------------------------------------------- W Data Buffer
    WT = 390
    BT = WT + 22                             # top of the boxes (room for the width numbers above)
    d.region(214, WT - 12, 386, 144, "W Data Buffer", at="right")
    d.store(218, BT, 98, 70, "Enqueue\ntoken FIFO", sub="256 x 8, flops", size=8, cells=5)
    d.store(320, BT, 108, 66, "W Data RAM", sub="32 x 297\ntwo-port RAM", size=8.5)
    d.store(434, BT, 108, 74, "Issue FIFO", sub="16 x 137, flops\n(writes only)", size=8.5, cells=5)

    # ---------------------------------------------------------------- MRIF Agent
    RB = 556
    d.region(622, WT - 8, 216, RB - WT + 8, "MRIF Agent", at="right")
    CLX, CLW, CLH = 632, 90, 86
    d.cloud(CLX, BT, CLW, CLH, "MRIF\nwrite\nlogic")      # check, locate, notice, B steer
    ccx, ccy = CLX + CLW / 2, BT + CLH / 2
    erx, ery = CLW / 2 / 1.12 * 1.1, CLH / 2 / 1.14 * 1.1      # outline of the cloud (wire ends)

    # wire ends on the drawn outline of the cloud (rule 6.12), not on an ellipse around it
    _cb = svgdiag.Box(CLX, BT, CLW, CLH)

    def c_top(x):
        return svgdiag.cloud_edge(_cb, x, "top")

    def c_bot(x):
        return svgdiag.cloud_edge(_cb, x, "bottom")

    def c_left(y):
        return svgdiag.cloud_edge(_cb, y, "left")

    def c_right(y):
        return svgdiag.cloud_edge(_cb, y, "right")

    MXL, MXW = 812, 22                       # AW / W source mux (3 to 1), input numbers = priority
    YI1, YI2, YI3 = BT + 18, BT + 42, BT + 66      # input 1 low enough to leave the cloud clear of mrif_done
    MXY, MXH = BT, 84
    d.mux(MXL, MXY, MXW, MXH, "", out="right", inputs=[(YI1, "1"), (YI2, "2"), (YI3, "3")])

    # ---------------------------------------------------------------- Master Interface
    YAW, YAR = 170, 192                      # request rows into the master register slices
    SLX = 1030                               # master register slices
    QX, QW = 926, 86                         # order queues
    YAQ, YWQ, QH = 208, 292, 66
    d.region(858, 96, 206, YMR + 18 - 96, "Master Interface", at="left")
    d.store(QX, YAQ, QW, QH, "AR order\nqueue", sub="256 entries", size=8, cells=5)
    d.store(QX, YWQ, QW, QH, "AW order\nqueue", sub="256 entries", size=8, cells=5)
    ew, eh = Diagram.cloud_size("Error\nResponder")
    ercx = QX + QW / 2
    ERX, ERY = ercx - ew / 2, 444
    d.cloud(ERX, ERY, None, None, "Error\nResponder")
    ercy = ERY + eh / 2
    erx2, ery2 = ew / 2 / 1.12 * 1.1, eh / 2 / 1.14 * 1.1

    _eb = svgdiag.Box(ERX, ERY, ew, eh)

    def e_bot(x):
        return svgdiag.cloud_edge(_eb, x, "bottom")

    def e_top(x):
        return svgdiag.cloud_edge(_eb, x, "top")

    def e_left(y):
        return svgdiag.cloud_edge(_eb, y, "left")

    BMX, MW = 932, 18                        # response multiplexers (out left), 1 = Error Responder
    BMY, RMY, MH = 568, 626, 50
    BMH = 44                                 # B multiplexer (shorter: clear of the R multiplexer)
    YBE, YBM = BMY + 12, BMY + BMH - 12       # B mux inputs: 1 err_b, 2 mst_b (memory)
    YRE, YRM = RMY + 12, RMY + MH - 12
    YBO, YRO = BMY + BMH / 2, RMY + MH / 2
    d.mux(BMX, BMY, MW, BMH, "", out="left", inputs=[(YBE, "1"), (YBM, "2")])
    d.mux(BMX, RMY, MW, MH, "", out="left", inputs=[(YRE, "1"), (YRM, "2")])
    slice_bar(d, SLX, 150, 30, YMR + 10 - 150, "MASTER REGISTER SLICES (2 entries per channel)", 1039)

    # ================================================================ wires
    # 1 device AR / AW in, slices to arbiter
    wire(d, [(62, YARQ), (154, YARQ)], "slv_ar*", None, num=1, bus=True, at=104)
    wire(d, [(62, YAWQ), (154, YAWQ)], "slv_aw*", None, num=1, bus=True, at=104)
    wb(d, 144, YARQ, 173, left=True)
    wb(d, 144, YAWQ, 173, left=True)
    wire(d, [(184, YARQ), (356, YARQ)], "slv_ar_regslice_out*", 173, bus=True, at=246, wa=18)
    wire(d, [(184, YAWQ), (356, YAWQ)], "slv_aw_regslice_out*", 173, bus=True, at=246, wa=18)
    # 2 admitted request (with its token) to the Transaction Queue, hint back, token to the W Data Buffer
    wire(d, [(392, 156), (TX, 156)], "s2q_*", 183, num=2, bus=True, at=470, wa=46)
    wire(d, [(TX, 192), (392, 192)], "s2q_w_can_enqueue_hint", None, at=492)
    _wslash(d, 568, 192, 1, False)
    XTK = 240
    wire(d, [(XTK, TPY + TPH), (XTK, BT)], "s2q_token", 8, num=2, at=312)
    # token lists to Configuration and Control (two 256-bit lists)
    # the lists leave the pool on its right side and rise between the arbiter-input widths and the arrowheads
    # (the widening cut at x = 345 is split so that x = 345.2 lands in the opened room)
    XTL = 345.2
    jwire(d, [(TPX + TPW, TPY + 8), (XTL, TPY + 8), (XTL, 31), (108, 31)], [(XTL, YARQ), (XTL, YAWQ)],
          "bh2inv_outstanding_*", "2x256", seg=2, bus=True)
    # token release: branches of r2s_* (last R beat) and b2s_* (B handshake) with their tokens
    XRR, XRB = 192, 202
    YRL, YBL = 216, 234
    d.junction(XRR, YR)
    d.junction(XRB, YB2S)
    d.hop_line([(XRR, YR), (XRR, YRL), (TPX, YRL)], [(XRR, YB2S), (XRR, YS)], sw=1.6, arrow="end")
    d.hop_line([(XRB, YB2S), (XRB, YBL), (TPX, YBL)], [(XRB, YS)], sw=1.6, arrow="end")
    # 4 translation request / response through the translation arbiter; MRIF credit grant; HPM tap
    XTA, XTQ, XCR = 748, 772, 788
    wire(d, [(TXR, YTR + 14), (TAX, YTR + 14)], None, "8x105", bus=True, wa=44)
    wire(d, [(TAX + TAW, YTR), (XTQ, YTR), (XTQ, 30)], "translate_req_*", 105, num=4, bus=True, seg=1,
         at=(YTR + 86) / 2 - 6)
    wire(d, [(XTA, 30), (XTA, YACK), (TXR, YACK)], "translate_ack_*", 119, num=4, bus=True, seg=0,
         at=(YACK + 86) / 2 - 6)
    wire(d, [(TXR, YCR), (XCR, YCR), (XCR, 30)], "mrif_credit_grant_valid", 1, seg=1, at=185,
         wa=10)
    YHT = HPY + 8
    d.junction(XTQ, YHT)
    d.hop_line([(XTQ, YHT), (HPX, YHT)], [(XCR, YHT)], sw=1.6, arrow="end")
    XHP = 849
    wire(d, [(HPX + HPW, HPY + 12), (XHP, HPY + 12), (XHP, 60), (1028, 60)], "riscv_hpmevt_intf[0]", 99,
         seg=2)
    # 3 W data in
    wire(d, [(62, YS), (154, YS)], "slv_w*", None, num=3, bus=True, at=104)
    wb(d, 144, YS, 297, left=True)
    jwire(d, [(184, YS), (330, YS), (330, BT + 66)], [(XRR, YS), (XRB, YS)], "s2w_*", 297, num=3, bus=True,
          seg=0, at=268)
    # W buffer status back to the Transaction Queue
    XWE, XWR = 444, 400
    jwire(d, [(XWR, BT), (XWR, 352), (588, 352), (588, TB)], [(XWE, 352)], "wdata_ready", None, seg=1, at=510)
    wl(d, 588, 300, 256)
    wire(d, [(XWE, BT), (XWE, 228), (TX, 228)], "wbuf_dequeue_fifo_empty", None, seg=1, at=528)
    _wslash(d, XWE, 390, 1, True)
    # 5 issue: arbiter output to the Issue FIFO (writes) and the MRIF Agent (reads)
    wire(d, [(XIA, TB), (XIA, IAY)], None, None, bus=True)
    _wslash(d, XIA, TB + 7, "8x137", True)
    YJ = 336
    d.line([(XIA, IAY + IAH), (XIA, YJ)], arrow=None, sw=1.6)
    d.junction(XIA, YJ)
    XQO, XR2M, XMRIF, XDONE = 608, 642, 674, 696
    wire(d, [(XIA, YJ), (XQO, YJ), (XQO, BT + 6), (542, BT + 6)], "qout_*", 137, num=5, bus=True, seg=1,
         at=382)
    wire(d, [(XIA, YJ), (XR2M, YJ), (XR2M, c_top(XR2M))], "r2m_ar*", None, num=5, bus=True, seg=1,
         at=381)
    d.line([(XR2M - 3, c_top(XR2M) - 16), (XR2M + 3, c_top(XR2M) - 24)], arrow=None, sw=0.8, jump=False)   # clear of the head
    d.text(XR2M - 4, c_top(XR2M) - 14, "137", size=6, anchor="end")
    wire(d, [(XMRIF, TB), (XMRIF, c_top(XMRIF))], "mrif_*", None, at=364)
    wl(d, XMRIF, c_top(XMRIF) - 20, 73)                 # clear of the head
    wire(d, [(XDONE, c_top(XDONE)), (XDONE, TB)], "mrif_done", 1, at=364, wa=12)
    # 6 to the MRIF Agent, through the source mux, and on to memory
    wire(d, [(542, BT + 30), (c_left(BT + 30), BT + 30)], "w2m_aw*", None, num=6, bus=True, at=556)
    wb(d, 548, BT + 30, 137)
    XWW = 380
    XWU = 614
    wire(d, [(XWW, BT + 66), (XWW, YS), (XWU, YS), (XWU, ccy), (c_left(ccy), ccy)], "w2m_w*", None,
         num=6, bus=True, seg=1, at=500)
    wl(d, XWU, ccy + 20, 297)
    for yy, nm in ((YI1, "nmsi_w2m_*"), (YI2, "mrif_w2m_*"), (YI3, "bypp_w2m_*")):
        # the name above the wire, the width under it near the mux (the widening at x = 785 opens the room)
        wire(d, [(c_right(yy), yy), (MXL, yy)], nm, None, bus=True, at=768)
        wb(d, 797, yy, "137+297", left=True)
    # select of the source mux (dashed): from the agent's arbitration, into the bottom of the mux
    XSEL = 702                               # under the cloud, clear of the bypp_w2m_* start
    xs_in = MXL + MXW / 2
    YSEL = MXY + MXH + 26                    # under the width of mux input 3
    wire(d, [(XSEL, c_bot(XSEL)), (XSEL, YSEL), (xs_in, YSEL), (xs_in, MXY + MXH - (xs_in - MXL) / MXW * 8)],
         "w2m_mux_sel", 2, seg=1, sel=True)
    XW2M, XR2MV = 846, 852
    XAWP = 1021                                # AW queue push branch
    wire(d, [(MXL + MXW, YI2), (XW2M, YI2), (XW2M, YAW), (SLX, YAW)], "mst_w2m_*", "137+297", num=6,
         bus=True, seg=2, at=888, wa=64)
    XAR = 690
    YARH = YSEL + 18
    wire(d, [(XAR, c_bot(XAR)), (XAR, YARH), (XR2MV, YARH), (XR2MV, YAR), (SLX, YAR)], "mst_r2m_*", 137,
         num=6, bus=True, seg=1, at=786)
    # order-queue pushes (side records)
    XARP = QX + QW / 2
    d.junction(XARP, YAR)
    d.wire([(XARP, YAR), (XARP, YAQ)], None, None, bus=True)
    d.junction(XAWP, YAW)
    d.hop_line([(XAWP, YAW), (XAWP, YWQ + 34), (QX + QW, YWQ + 34)], [(XAWP, YAR)], sw=1.6, arrow="end")
    wire(d, [(SLX + 30, 160), (XM, 160)], "mst_aw*", 127, num=6, bus=True, at=1103)
    wire(d, [(SLX + 30, 180), (XM, 180)], "mst_w*", 297, num=6, bus=True, at=1103)
    wire(d, [(SLX + 30, 202), (XM, 202)], "mst_ar*", 127, num=6, bus=True, at=1103)
    # 8 faulted requests to the Error Responder (AR queue: err_ar*; AW queue: err_aw*);
    # dashed selects of the response multiplexers from the order queues
    XRS, XEA, XBS = 874, 892, 910              # columns left of the queues
    jwire(d, [(QX, YAQ + 14), (XRS, YAQ + 14), (XRS, RMY - 8), (BMX + MW / 2, RMY - 8), (BMX + MW / 2, RMY + 4)],
          [(XRS, YBO)], "ar_token_fifo_out_fault", None, seg=1, sel=True, at=(YAQ + 14 + YBO) / 2)
    jwire(d, [(QX, YAQ + 48), (XEA, YAQ + 48), (XEA, ercy + 4), (e_left(ercy + 4), ercy + 4)],
          [(XBS, ercy + 4)], "err_ar*", None, num=8, bus=True, seg=1, at=(YAQ + 48 + ercy) / 2 - 10)
    _wslash(d, XEA, YWQ - 8, 137, True)
    wire(d, [(QX, YWQ + 16), (XBS, YWQ + 16), (XBS, BMY - 10), (BMX + MW / 2, BMY - 10), (BMX + MW / 2, BMY + 4)],
         "aw_token_fifo_out_fault", None, seg=1, sel=True, at=(YWQ + 16 + ercy) / 2 - 16)
    XEW = ercx + 14
    wire(d, [(XEW, YWQ + QH), (XEW, e_top(XEW))], "err_aw*", 135, num=8, bus=True, wa=9)
    # 7 responses from memory, through the response multiplexers; 8 Error Responder responses
    XEB, XER = ercx + 4, ercx + 32
    yf = max(e_bot(XEB), e_bot(XER)) + 7
    wire(d, [(XEB, e_bot(XEB)), (XEB, YBE), (BMX + MW, YBE)], "err_b*", None, num=8, bus=True, seg=0,
         at=YBE - 35, wa=2)
    _wslash(d, XEB, YBE - 8, 30, True)
    jwire(d, [(XER, e_bot(XER)), (XER, YRE), (BMX + MW, YRE)], [(XER, YBM)], "err_r*", None, num=8,
          bus=True, seg=0, at=YBE - 35, wa=2)
    wl(d, XER, YRE - 10, 287)
    wire(d, [(XM, YMR), (SLX + 30, YMR)], "mst_r*", None, num=7, bus=True, at=1108)
    wb(d, 1072, YMR, 279)
    wire(d, [(XM, YMB), (SLX + 30, YMB)], "mst_b*", None, num=7, bus=True, at=1108)
    wb(d, 1072, YMB, 22)
    wire(d, [(SLX, YBM), (BMX + MW, YBM)], None, None, bus=True)
    wire(d, [(SLX, YRM), (BMX + MW, YRM)], None, None, bus=True)
    wire(d, [(BMX, YRO), (184, YRO)], "m2r_* / r2s_*", 287, num=7, bus=True, at=500)
    XB = 666
    wire(d, [(BMX, YBO), (XB, YBO), (XB, c_bot(XB))], "mst_m2b_*", 31, num=7, bus=True, seg=0, at=792, wa=30)
    XBO = 644
    wire(d, [(XBO, c_bot(XBO)), (XBO, YB2S), (184, YB2S)], "m2b_* / b2s_*", 30, num=7, bus=True, seg=1,
         at=420, wa=30)
    wire(d, [(154, YB2S), (62, YB2S)], "slv_b*", None, num=7, bus=True, at=110)
    wire(d, [(154, YR), (62, YR)], "slv_r*", None, num=7, bus=True, at=110)
    wb(d, 140, YB2S, 22, left=True)
    wb(d, 140, YR, 279, left=True)
    # ================================================================ flop boundaries (RTL-checked)
    d.cycle_cut(175, 130, YR + 10)                    # slave register slices
    d.cycle_cut(SLX + 21, 150, YMR + 4)              # master register slices
    # mrif_credit_grant_valid (TQ register) and the HPM event register output: one line each
    XCF = 762
    d.flop(XCF, YCR)
    d.cycle_cut(XCF, YCR, YCR, ext=10)
    d.flop(XHP, 103, horizontal_wire=False)
    d.cycle_cut(103, XHP, XHP, vertical=False, ext=5)
    # mrif_* (TQ register) and mrif_done (MRIF Agent register): one row, one line
    d.flop(XMRIF, 304, horizontal_wire=False)
    d.cycle_cut(304, XMRIF, XMRIF, vertical=False, ext=8)
    d.flop(XDONE, 393, horizontal_wire=False)
    d.cycle_cut(393, XDONE, XDONE, vertical=False, ext=8)
    # w2m_w*: the W Data RAM read is registered
    d.flop(XWW, BT + 76, horizontal_wire=False)
    d.cycle_cut(BT + 76, XWW, XWW, vertical=False, ext=10)
    # err_r* / err_b*: registered in the Error Responder
    for cx in (XEB, XER):
        d.flop(cx, yf, horizontal_wire=False)
    d.cycle_cut(yf, XEB, XER, vertical=False, ext=10)
    # footnote of the Request Arbiter: key under the frame
    d.legend(196, OB + 16, ["NOTE: * Input 2 first when every shared and read-only Transaction Queue entry "
                           "is full and a write-only entry is free."], size=7.5, style="italic")
    d.widen(WIDEN, WIDEN_Y)
    # the Translate Unit tag is drawn after the widening, so that its name stays centred on it
    tx0, tx1 = d.fx(XTA) - 40, d.fx(XCR) + 40
    d.tag(tx0, 4, tx1 - tx0, 26, "Translate Unit")
    TW, TH = 72, 30                                       # Device and Memory tags, at the brace stubs
    bx_, by_ = d.fx(bx), d.fy(by)
    d.tag(bx_ - TW, by_ - TH / 2, TW, TH, "Device")
    d.tag(d.fx(1028), d.fy(47), 170, 26, "Performance Monitor")
    mx_, my_ = d.fx(mx), d.fy(my)
    d.tag(mx_, my_ - TH / 2, TW, TH, "Memory")
    d.key_panel(KEY, side="bottom", cols=4, pt=7.5, num_size=8, balance="lines")
    d.save(path)


if __name__ == "__main__":
    # optional argument: output .svg path (the .drawio is written next to it), e.g.
    # docs/uarch/figures/chNN/fig-NN-MM-name.svg; default: the pilot folder
    _out = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(OUT, "P1_bus_handler.svg")
    os.makedirs(os.path.dirname(_out), exist_ok=True)
    build(bus_handler, _out, landscape=True)

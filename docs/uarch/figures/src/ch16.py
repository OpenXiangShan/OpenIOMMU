"""ACD control-side figures: Configuration and Control (block C), the performance monitor across the two
halves, and the debug translation path.

  fig-07-02a-config-walk     Configuration and Control, part 1: Walk Interface, filter, invalidation entries
  fig-07-02b-config-regs     Configuration and Control, part 2: registers, interrupt sender, fault FIFO
  fig-16-01-hpm              Performance monitor in the ACD and the ATD (chapter ch16-hpm-debug)
  fig-16-02-debug-translation Debug translation across the two halves (chapter ch16-hpm-debug)

Signal-level figures name every connection with the RTL wire name and its width (LITE configuration); red
numbers are the call-outs explained in the Key panel inside each figure (rule 6.7). Facts are read from
rtl_acd/cfg_ctrl_wrap/*.sv, rtl_acd/hpm_ctl/*.sv, rtl_acd/dbg_trace/iommu_acd_dbg.sv, rtl_atd/atd_tw/iommu_atd_hpm.sv,
rtl_atd/atd_tw/iommu_tw_apb.sv, rtl_atd/atd_tc/*.sv and the parent modules iommu_acd.sv and iommu_atd.sv.
"""
import os

from svgdiag import Diagram, TAG_FILL, TAG_STROKE, CHIP_SIZE
from svgdiag_v2 import DiagramV2
import keypanel
from keypanel import KeyMixin, build
from keyfit import KeyFit

HERE = os.path.dirname(os.path.abspath(__file__))
FIG = os.path.join(HERE, "..")


class D(DiagramV2):
    """Buses (more than one bit) are drawn 2 px, control wires 1 px. hops: crossing points (x, y) where a
    horizontal segment jumps over a vertical wire (arc jump, rule 3.7)."""
    hops = ()

    def wire(self, pts, name=None, width=None, *a, **k):
        if "bus" not in k:
            k["bus"] = width is not None and str(width) not in ("1", "2", "4")
        return super().wire(pts, name, width, *a, **k)

    def line(self, pts, arrow="end", color="#000000", sw=0.8, dash=None, jump=True):
        on_h = lambda a, b, h: (abs(a[1] - h[1]) < 0.1 and abs(b[1] - h[1]) < 0.1 and
                                min(a[0], b[0]) < h[0] < max(a[0], b[0]))
        hs = [h for h in self.hops if any(on_h(a, b, h) for a, b in zip(pts[:-1], pts[1:]))]
        if not hs:
            return super().line(pts, arrow, color, sw, dash, jump)
        if not self._mute:
            self._edge(pts, arrow, color, sw, dash, jump=jump)
        out = f"M{pts[0][0]:.1f},{pts[0][1]:.1f}"
        for a, b in zip(pts[:-1], pts[1:]):
            on = sorted([h for h in hs if on_h(a, b, h)], key=lambda h: h[0], reverse=b[0] < a[0])
            for h in on:
                sg = 1 if b[0] > a[0] else -1
                out += f" L{h[0] - sg * 4:.1f},{h[1]:.1f} A4,4 0 0 {1 if sg > 0 else 0} {h[0] + sg * 4:.1f},{h[1]:.1f}"
            out += f" L{b[0]:.1f},{b[1]:.1f}"
        ds = f' stroke-dasharray="{dash}"' if dash else ""
        self.items.append(f'<path d="{out}" fill="none" stroke="{color}" stroke-width="{sw}"{ds}/>')
        if arrow in ("end", "both"):
            self._head(pts[-2], pts[-1], color)
        if arrow in ("start", "both"):
            self._head(pts[1], pts[0], color)


class DK(KeyFit, KeyMixin, D):
    """D with the key panel inside the figure (rule 6.7) and every text printed at 7 pt or more."""


def _side(d, XL, XB, TL, TR, TW):
    """Neighbour tags on the left (wire ends at XL) and on the right (wire ends at XB)."""
    def ltag(y0, y1, t):
        h = max(y1 - y0, 30)
        ym = (y0 + y1) / 2
        d.tag(TL, ym - h / 2, TW, h, t, size=8)
        d.bracket(XL, y0 - 4, y1 + 4, opens="right", stub=14)

    def rtag(y0, y1, t):
        h = max(y1 - y0, 30)
        ym = (y0 + y1) / 2
        d.tag(TR, ym - h / 2, TW, h, t, size=8)
        d.bracket(XB, y0 - 4, y1 + 4, opens="left", stub=14)
    return ltag, rtag


def _metrics(d):
    """Text-derived sizes of a figure: F (kit text factor), tw(text, size, bold) the canvas width of a text
    as it prints, S the pitch of parallel labelled wires (about twice a wire-name height), CH the height of a
    region label chip."""
    F = Diagram.FS

    def tw(s, size=7, bold=False):
        k = 1.0
        return max(keypanel.text_width(l, size * F * k, bold) for l in str(s).split("\n"))
    S = round(2.2 * 7 * F * 1.2)              # pitch: a width number clears the slash of the wire above
    CH = CHIP_SIZE * F * 1.55
    return F, tw, S, CH








def _hbrace(d, x0, x1, y, opens="down", stub=14, gap=4):
    """Horizontal curly brace over wire ends at y between x0 and x1 (the kit brace is vertical only):
    opens="down" for wires below the brace and the tag above; returns the end of the stub."""
    s = 1 if opens == "down" else -1
    bw = max(5.0, stub - gap)
    yt = y - s * gap                         # tips, next to the wire ends
    yc = yt - s * bw                         # middle point, towards the tag
    ym = (yt + yc) / 2
    xm = (x0 + x1) / 2
    r = min(bw / 2, (x1 - x0) / 4)
    p = (f"M{x0:.1f},{yt:.1f} Q{x0:.1f},{ym:.1f} {x0 + r:.1f},{ym:.1f} L{xm - r:.1f},{ym:.1f} "
         f"Q{xm:.1f},{ym:.1f} {xm:.1f},{yc:.1f} Q{xm:.1f},{ym:.1f} {xm + r:.1f},{ym:.1f} "
         f"L{x1 - r:.1f},{ym:.1f} Q{x1:.1f},{ym:.1f} {x1:.1f},{yt:.1f}")
    d.items.append(f'<path d="{p}" fill="none" stroke="#000000" stroke-width="1.3"/>')
    d._cell(x0, min(yt, yc), x1 - x0, bw, "",
            "shape=curlyBracket;whiteSpace=wrap;html=1;rounded=1;size=0.5;fillColor=none;strokeColor=#000000;"
            "strokeWidth=1.3;" + ("direction=south;" if s == 1 else "direction=north;"))
    tip = y - s * max(stub, gap + bw)
    if abs(tip - yc) > 0.5:
        d.line([(xm, yc), (xm, tip)], arrow=None, sw=1.3)
    return (xm, tip)


def _to_front(d, m):
    """Move what was drawn since mark m (items, cells) to the back of the drawing order, so that a region
    drawn last (its size known only then) lies under everything else."""
    ki, kc = m
    d.items[:] = d.items[ki:] + d.items[:ki]
    # draw.io: cells 0 and 1 are added at save(); the region cells go first among the drawing cells
    d.cells[:] = d.cells[kc:] + d.cells[:kc]


# ============================================================================ MF-1: Configuration and Control
class _RowFig:
    """A structure overview drawn as rows of sub-block regions inside one block (the kind of the ACD block
    figure): neighbours on the left and on the right as braces and tags, wires ending on the region edges,
    the parts of each sub-block inside its region. Used by the two Configuration and Control figures."""
    PART = 7.5

    def __init__(self, d, left_label, right_label, left_tags, right_tags):
        self.d = d
        self.F, self.tw, self.S, self.CH = _metrics(d)
        F, tw, S = self.F, self.tw, self.S
        self.G = 14
        self.LH = 7 * F * 1.2
        self.GR = 1.9 * self.LH
        self.TWL = max(tw(t, 8) for t in left_tags) + 18
        self.TWR = max(tw(t, 8) for t in right_tags) + 18
        self.TL = 4
        self.XL = self.TL + self.TWL + 18
        self.OX = self.XL + tw(left_label) + 3.6 * S      # room: name, width and arrowhead (rule 6.10)
        self.RX = self.OX + self.G
        self.right_label = right_label

    def pe(self):
        """Part text size as it prints (the kit enlarges small text to 7 pt when it draws it). The boxes are drawn
        with it, so that the line pitch inside a box suits the printed text (no overlapping lines)."""
        d, P = self.d, self.PART
        return P * (max(d.text_k(P), d.text_k(P - 0.5)) if hasattr(d, "text_k") else 1.0)

    def part_size(self, kind, name, sub, drawn=False):
        """Width and height of a part. The widths (which set the width of the figure) are those of the first
        layout; drawn=True gives a cloud the size its printed text needs, where the row leaves room."""
        d, F, tw, S, P = self.d, self.F, self.tw, self.S, self.PART
        Pe = self.pe()
        if kind == "cloud":
            return Diagram.cloud_size(name, Pe if drawn else P)
        if kind == "mux":
            n = len(name.split("\n"))
            return (max(tw(name, P), 1.4 * S) + 0.4 * S, 1.2 * S + 0.2 * S + n * Pe * F * 1.2)
        n = len(name.split("\n")) + (len(sub.split("\n")) if sub else 0)
        k = max(d.text_k(P), d.text_k(P - 0.5)) if hasattr(d, "text_k") else 1.0   # text as it prints
        w = k * max(tw(name, P, True), tw(sub or "", P - 0.5)) + 1.6 * P * F
        # height from the printed size; a counter keeps its state-line marks (top and bottom centre) clear of
        # its text: more padding
        return (w, n * Pe * F * 1.2 + (2.0 if kind == "counter" else 1.0) * Pe * F)

    def need(self, parts):
        return sum(self.part_size(k, n, s)[0] for k, n, s in parts) + (len(parts) + 1) * 0.6 * self.S

    def finish_x(self, CW, xg_lane=False):
        S, tw = self.S, self.tw
        self.CW = CW
        self.RE = self.RX + CW
        self.XG = self.RE + 0.9 * S
        self.OXE = (self.XG + 0.9 * S) if xg_lane else self.RE + self.G
        self.XB = self.OXE + tw(self.right_label) + 3.6 * S
        self.TR = self.XB + 16
        self.ltag, self.rtag = _side(self.d, self.XL, self.XB, self.TL, self.TR, self.TWL)
        d = self.d

        def rtag(y0, y1, t):
            h = y1 - y0
            ym = (y0 + y1) / 2
            nl = len(t.split("\n"))
            ts = 8 * d.text_k(8)                 # printed size: line pitch of the tag text
            h = max(h, nl * ts * self.F * 1.2 + 10)
            d.tag(self.TR, ym - h / 2, self.TWR, h, t, size=ts)
            d.bracket(self.XB, y0 - 4, y1 + 4, opens="left", stub=14)

        def ltag(y0, y1, t):
            h = y1 - y0
            ym = (y0 + y1) / 2
            nl = len(t.split("\n"))
            ts = 8 * d.text_k(8)
            h = max(h, nl * ts * self.F * 1.2 + 10)
            d.tag(self.TL, ym - h / 2, self.TWL, h, t, size=ts)
            d.bracket(self.XL, y0 - 4, y1 + 4, opens="right", stub=14)
        self.ltag, self.rtag = ltag, rtag

    def lanes(self, top, n, pad_top=0.7, pad_bot=0.7, min_h=0):
        S, CH = self.S, self.CH
        first = top + CH + pad_top * S
        ys = [first + k * S for k in range(n)]
        bot = max(ys[-1] + pad_bot * S, top + min_h)
        return ys, bot

    def parts(self, y0, y1, x0, x1, parts):
        """Parts spread evenly between x0 and x1, centred between y0 and y1 (y0: under the label chip)."""
        d, F, S = self.d, self.F, self.S
        P = self.pe()
        sizes = [self.part_size(k, n, s, drawn=True) for k, n, s in parts]
        gap = (x1 - x0 - sum(w for w, _ in sizes)) / (len(parts) + 1)
        if gap < 0.12 * S:                   # no room for the larger clouds in this row: keep the first sizes
            sizes = [self.part_size(k, n, s) for k, n, s in parts]
            gap = (x1 - x0 - sum(w for w, _ in sizes)) / (len(parts) + 1)
        x, out = x0 + gap, []
        yc = (y0 + y1) / 2
        for (kind, name, sub), (w, h) in zip(parts, sizes):
            if kind == "cloud":
                out.append(d.cloud(x, yc - h / 2, w, h, name, size=P))
            elif kind == "counter":
                out.append(d.counter(x, yc - h / 2, w, h, name, sub=sub, size=P))
            elif kind == "fsm":
                out.append(d.block(x, yc - h / 2, w, h, name, sub=sub, size=P, weight="normal"))
            elif kind == "mux":
                mh = 1.2 * S
                lines = name.split("\n")
                y_ = yc - h / 2
                out.append(d.mux(x + (w - 1.4 * S) / 2, y_, 1.4 * S, mh, "", out=sub or "right"))
                for i, l in enumerate(lines):
                    d.label(x + w / 2, y_ + mh + 0.2 * S + P * F * (0.9 + 1.2 * i), l, size=P)
            elif kind == "stack":
                out.append(d.store(x, yc - h / 2, w, h, name, sub=sub, size=P, n=2))
            else:
                out.append(d.store(x, yc - h / 2, w, h, name, sub=sub, size=P))
            x += w + gap
        return out

    def aligned(self):
        """Every left and every right neighbour wire of the figure in one alignment group per side (rule 6.9):
        the names of a side start on one line, the widths stand in one column next to the block edge."""
        self.LG = self.d.align("left", wend="right")
        self.RG = self.d.align("right", wend="left")

    def lw(self, y, name, width, num=None, out=False, x_edge=None):
        if getattr(self, "LG", None) is not None:
            with self.LG:
                return self._lw(y, name, width, num, out, x_edge)
        return self._lw(y, name, width, num, out, x_edge)

    def rw(self, y, name, width, num=None, out=True, x_edge=None):
        if getattr(self, "RG", None) is not None:
            with self.RG:
                return self._rw(y, name, width, num, out, x_edge)
        return self._rw(y, name, width, num, out, x_edge)

    def _lw(self, y, name, width, num=None, out=False, x_edge=None):
        """Left neighbour wire; an input ends on the sub-region edge, its width slash outside the block."""
        x_edge = self.RX if x_edge is None else x_edge
        wa = 14 if out else (x_edge - self.OX) + self.tw(str(width), 6) + 10
        L = self.tw(name) + (self.tw(str(num), 8, True) + 4 if num is not None else 0)
        span = x_edge - self.XL
        pos = ((x_edge - (self.OX - 8 - L / 2)) / span) if out else ((8 + L / 2) / span)
        self.d.wire([(x_edge, y), (self.XL, y)] if out else [(self.XL, y), (x_edge, y)], name, width, num=num,
                    width_at=wa, pos=pos)

    def _rw(self, y, name, width, num=None, out=True, x_edge=None):
        x_edge = self.RE if x_edge is None else x_edge
        wa = max(14.0, self.tw(str(width), 6) + 10) if out else (self.OXE - x_edge) + 6
        L = self.tw(name) + (self.tw(str(num), 8, True) + 4 if num is not None else 0)
        span = self.XB - x_edge
        pos = ((self.OXE + 8 + L / 2 - x_edge) / span) if out else ((8 + L / 2) / span)
        self.d.wire([(x_edge, y), (self.XB, y)] if out else [(self.XB, y), (x_edge, y)], name, width, num=num,
                    width_at=wa, pos=pos)

    def short(self, x, y0, y1, name, width, side="left"):
        """Wire between two rows: its name beside it in the gap, its width slash and width on the other side
        (the gap is too short for a name along the wire)."""
        d, F = self.d, self.F
        d.wire([(x, y0), (x, y1)], None, None)
        ym = (y0 + y1) / 2
        d.line([(x - 3, ym + 4), (x + 3, ym - 4)], arrow=None, sw=0.8, jump=False)
        tb = ym + 0.35 * 7 * F
        if side == "left":
            d.label(x - 7, tb, name, size=7, anchor="end")
            d.label(x + 6, tb, str(width), size=6, anchor="start")
        else:
            d.label(x + 7, tb, name, size=7, anchor="start")
            d.label(x - 6, tb, str(width), size=6, anchor="end")

    def block(self, bottom, name="Configuration and Control (C)"):
        d = self.d
        m = (len(d.items), len(d.cells))
        d.region(self.OX, 14, self.OXE - self.OX, bottom + self.G - 14, name, at="left", outer=True)
        _to_front(d, m)


P_WI = [("store", "Walk Request\nFIFO", "1 \u00d7 105\n(flops)"), ("cloud", "Beat\nsender", None),
        ("counter", "Walk\ncredits", "(16)"), ("cloud", "Beat\ncollector", None), ("mux", "Request\nselect", "down")]
P_FL = [("cloud", "Invalidation match\n(one per entry)", None), ("store", "Output\nregister", "1 \u00d7 187\n(flops)")]
P_INV = [("mux", "Request\narbiter", "left"), ("store", "Arrival\norder", "2 entries\n(flops)"),
         ("stack", "Entries", "(2, Flop\nBased)"), ("cloud", "Decode,\nfree-entry\ntokens", None),
         ("mux", "Acknowledge-\nment arbiter", "right")]
P_INT = [("store", "Pending bits", "31 + 2\n(flops)"), ("fsm", "Send FSM", "(2 states)")]
P_REG = [("store", "ACD Registers", "fctl, ddtp,\nACD_FAULT_CTRL,\nACD_INT_EN,\nACD_INT_ST,\niocountinh,\n"
          "iohpmevt, iohpmctr,\niocountovf\n(flops)")]
P_FT = [("store", "Fault FIFO", "32 \u00d7 192\n(flops)"), ("cloud", "Beat\nsender", None),
        ("counter", "Fault\ncredits", "(32)")]


def config_walk(path, W=741, H=422):
    """Configuration and Control (block C, iommu_acd_cfg_ctrl_wrap), figure 1 of 2: U_ptw (Walk Interface:
    Walk Request FIFO acd_sync_fifo DEPTH 1, beat sender, walk credits token = PTW_INFLY_NUM = 16, PTW_ACK beat
    collector, request select ptw_req_o), U_paf (Walk-Result Filter: one iommu_paf_tag_hit per entry,
    registered output) and U_inv (Invalidation Entries: decode and free-entry tokens, INV_INFLY_NUM = 2 entries
    in LITE, arrival order acd_fifo_id_queue, request and acknowledgement arbiters acd_trans_arb).
    A structure overview (the kind of the ACD block figure): wires end on the region edges. Neighbour wire names
    are those of iommu_acd.sv (msg_*_i: C2T, from block C; msg_*_o: T2C, to block C); the wires between the
    sub-blocks carry the names of iommu_acd_cfg_ctrl_wrap.sv. No cycle lines (overview, rule 8a.8)."""
    d = DK(W, H)
    R = _RowFig(d, "4 bh2inv_outstanding_* 2\u00d7256", "5 int_inv_buf_overflow 1", ["Translate\nUnit", "Bus Handler"],
                ["Link\nInterface (D)", "ACD Registers\n(next figure)"])
    S, CH, G, GR = R.S, R.CH, R.G, R.GR
    CW = max(R.need(P_WI), R.need(P_FL), R.need(P_INV))
    R.finish_x(CW)
    R.aligned()
    RX, RE = R.RX, R.RE
    # rows
    t1 = 14 + CH + G
    (y1, y2), b1 = R.lanes(t1, 2, min_h=CH + R.part_size(*P_WI[0])[1] + 1.0 * S)
    y1, y2 = (t1 + CH + b1) / 2 - 0.5 * S, (t1 + CH + b1) / 2 + 0.5 * S
    t2 = b1 + GR
    (yf,), b2 = R.lanes(t2, 1, min_h=CH + R.part_size(*P_FL[1])[1] + 0.8 * S)
    yf = (t2 + CH + b2) / 2
    t3 = b2 + GR
    (m1, m2, m3, m4), b3 = R.lanes(t3, 4, min_h=CH + R.part_size(*P_INV[3])[1] + 1.0 * S)
    # Walk Interface
    d.region(RX, t1, RE - RX, b1 - t1, "Walk Interface", at="right")
    R.parts(t1 + CH, b1, RX, RE, P_WI)
    R.lw(y1, "ptw_req_*", 105, num=1)
    R.lw(y2, "ptwreqinfo2_ptw", 840, num=2)
    R.rw(y1, "msg_p*_i", 64, num=1)
    R.rw(y2, "msg_p*_o", 64, num=2, out=False)
    R.ltag(y1, y2, "Translate\nUnit")
    R.rtag(y1, y2, "Link\nInterface (D)")
    # Walk-Result Filter
    R.short(RX + 0.30 * CW, b1, t2, "ptw_ptw_req", 105)
    R.short(RX + 0.70 * CW, b1, t2, "ptw_ptw_ack_*", 187)
    d.region(RX, t2, RE - RX, b2 - t2, "Walk-Result Filter", at="left")
    R.parts(t2 + CH, b2, RX + 0.12 * CW, RE - 0.12 * CW, P_FL)
    R.lw(yf, "ptw_ack_*", 187, num=2, out=True)
    R.ltag(yf, yf, "Translate\nUnit")
    R.rw(yf, "csr_fctl_gxl", 1, num=5, out=False)
    # Invalidation Entries
    R.short(RX + 0.5 * CW, t3, b2, "inv_ptwackfilter_req_*", "2\u00d7106", side="right")
    d.region(RX, t3, RE - RX, b3 - t3, "Invalidation Entries", at="right")
    R.parts(t3 + CH, b3, RX, RE, P_INV)
    R.lw(m1, "inv_tlbcache_req_*", 106, num=3, out=True)
    R.lw(m2, "inv_tlbcache_ack_*", 106, num=3)
    R.lw(m3, "qinfo2_inv", 16)
    R.lw(m4, "bh2inv_outstanding_*", "2\u00d7256", num=4)
    R.ltag(m1, m3, "Translate\nUnit")
    R.ltag(m4, m4, "Bus Handler")
    R.rw(m1, "msg_i*_i", 64, num=3)
    R.rw(m2, "msg_i*_o", 64, num=3, out=False)
    R.rtag(m1, m2, "Link\nInterface (D)")
    R.rw(m4, "int_inv_buf_overflow", 1, num=5)
    R.rtag(yf, yf, "ACD Registers\n(next figure)")
    R.rtag(m4, m4, "ACD Registers\n(next figure)")
    R.block(b3)
    d.key([
        (1, "Walk requests", "Sent as PTW_REQ while a walk credit is left."),
        (2, "Walk results", "PTW_ACK beats collected and filtered, returned to the TLB Queue."),
        (3, "Invalidations", "INV_REQ, FENCE_REQ to the TLBs; INV_ACK, FENCE_ACK back."),
        (4, "Outstanding lists", "Bus tokens in flight, from the Bus Handler, for the fences."),
        (5, "Register status", "GXL bit for the filter; invalidation overflow into ACD_INT_ST."),
    ], side="bottom", cols=3, balance="lines")
    d.save(path)


def config_regs(path, W=701, H=444):
    """Configuration and Control (block C), figure 2 of 2: U_interrupt (Interrupt Sender: 31 + 2 pending bits,
    send FSM S_IDLE / S_SEND, iommu_acd_int.sv), U_cfg (ACD Registers, iommu_acd_cfg.sv) and U_fault (Fault FIFO
    acd_sync_fifo 32 x 192, beat sender, fault credits token = FAULT_INFLY_NUM = 32, iommu_acd_fault.sv).
    Same conventions as config_walk."""
    d = DK(W, H)
    R = _RowFig(d, "2 csr_ddtp_iommu_mode 4 4", "4 iohpmevt_*/iocountinh 31\u00d764", ["Translate\nUnit", "Invalidation\nEntries"],
                ["Link Interface (D)", "Performance\nMonitor (F)", "Walk-Result Filter"])
    S, CH, G, GR = R.S, R.CH, R.G, R.GR
    CW = max(R.need(P_INT) + 1.5 * S, R.need(P_REG) + 2 * S, R.need(P_FT))
    R.finish_x(CW)
    R.aligned()
    RX, RE = R.RX, R.RE
    INTW = R.need(P_INT)
    XI = RE - INTW
    t1 = 14 + CH + G
    (n1,), b1 = R.lanes(t1, 1, min_h=CH + R.part_size(*P_INT[0])[1] + 0.8 * S)
    n1 = (t1 + CH + b1) / 2
    t2 = b1 + GR
    ys, b2 = R.lanes(t2, 8)
    t3 = b2 + GR
    (u1, u2), b3 = R.lanes(t3, 2, min_h=CH + R.part_size(*P_FT[0])[1] + 0.8 * S)
    u1, u2 = (t3 + CH + b3) / 2 - 0.5 * S, (t3 + CH + b3) / 2 + 0.5 * S
    # Interrupt Sender (top right)
    d.region(XI, t1, RE - XI, b1 - t1, "Interrupt Sender", at="right")
    R.parts(t1 + CH, b1, XI, RE, P_INT)
    R.rw(n1, "msg_n*_i", 64, num=3)
    R.rtag(n1, n1, "Link Interface (D)")
    # ACD Registers
    R.short(XI + 0.3 * INTW, t2, b1, "iocountovf_pos", 31)
    R.short(XI + 0.7 * INTW, t2, b1, "cfg_ecc_err_o", 2, side="right")
    d.region(RX, t2, RE - RX, b2 - t2, "ACD Registers", at="left")
    R.parts(t2 + CH, b2, RX, RE, P_REG)
    L = ys
    for yy, n, w, out, num in [(L[0], "csr_ddtp_iommu_mode", 4, True, 2), (L[1], "csr_fctl_gxl", 1, True, None),
                               (L[2], "multi_hit_check", 1, True, None), (L[3], "multi_hit_fault", 1, False, None),
                               (L[4], "trans_unit_ecc_err_o", 2, False, None)]:
        R.lw(yy, n, w, num=num, out=out)
    R.ltag(L[0], L[4], "Translate\nUnit")
    R.lw(L[6], "int_inv_buf_overflow", 1)
    R.ltag(L[6], L[6], "Invalidation\nEntries")
    R.rw(L[0], "csr_fctl_gxl", 1)
    R.rtag(L[0], L[0], "Walk-Result Filter")
    R.rw(L[1], "msg_c*_o", 64, num=2, out=False)
    R.rw(L[2], "msg_r*_i", 64, num=2)
    R.rtag(L[1], L[2], "Link Interface (D)")
    R.rw(L[3], "iohpmevt_*/iocountinh", "31\u00d764", num=4)
    R.rw(L[4], "iohpmctr_counter_r", "64\u00d731", num=4)
    R.rw(L[5], "iommu_ipsr_pmip_clr", 1, num=4)
    R.rw(L[6], "iohpmctr_counter", "64\u00d731", num=4, out=False)
    R.rw(L[7], "iohpmevt_of", 31, num=4, out=False)
    R.rtag(L[3], L[7], "Performance\nMonitor (F)")
    # Fault FIFO and credits
    R.short(RX + 0.5 * CW, t3, b2, "int_fault_buf_overflow", 1, side="right")
    d.region(RX, t3, RE - RX, b3 - t3, "Fault FIFO and Credits", at="right")
    R.parts(t3 + CH, b3, RX, RE, P_FT)
    R.lw(u1, "fault_rpt_*", 192, num=1)
    R.ltag(u1, u1, "Translate\nUnit")
    R.rw(u1, "msg_f*_i", 64, num=1)
    R.rw(u2, "msg_f*_o", 64, num=1, out=False)
    R.rtag(u1, u2, "Link Interface (D)")
    R.block(b3)
    d.key([
        (1, "Fault reports", "Sent as FAULT_RPT while a fault credit is left."),
        (2, "Registers", "CFG_ACCESS and CFG_ACK; control and status."),
        (3, "Interrupt", "Overflow and ECC pending bits, sent as INTERRUPT."),
        (4, "Performance monitor", "Events, counters, overflow bits."),
    ], side="bottom", cols=2, balance="lines")
    d.save(path)


# ============================================================================ MF-5: performance monitor
def hpm(path, W=825, H=463):
    """Performance monitor across the two halves, as a structure overview (wires between the blocks, parts
    inside them). ACD: iommu_acd_hpm_top (31 x iommu_acd_riscv_hpm_cnt, two event inputs riscv_hpmevt_intf[0]
    from the Bus Handler and [1] from the TLB Queue, iommu_acd.sv:743, 815), its registers in iommu_acd_cfg.sv
    (iohpmevt, iohpmctr written value, iocountinh, iocountovf), the Interrupt Sender (iommu_acd_int.sv). ATD:
    31 x iommu_atd_hpm in iommu_atd_tw.sv:367-392 (events ddt_walk, pdt_walk from the CDW, ptw_s1_walk,
    ptw_s2_walk from the PTW), the walk slice iommu_tw_apb.sv (iohpmcycles, iohpmevt, iohpmctr written values,
    iocountinh, pmip clear), the ACD-link slice iommu_tc_apb.sv (read select atd_hpm_rvalid[i] ? ATD counter :
    ACD read data, iocountovf = ATD | ACD), the C2T receiver iommu_atd_c2t.sv:415-425 (ACD overflow bits from
    INTERRUPT bits [35:5], cleared by atd_pmip_clr) and atd_ipsr_pmip = |ACD bits | |ATD bits
    (iommu_atd_tc.sv:108). Wire names of iommu_acd.sv and iommu_atd.sv; APB names as in the Software Interface
    figure. No cycle lines (overview)."""
    d = DK(W, H)
    R = _RowFig(d, "1 riscv_hpmevt_intf[0] 99", "", ["Bus Handler", "TLB Queue", "CDW", "PTW"], ["x"])
    R.finish_x(10)                              # defines the left tag helper only
    F, tw, S, CH, G = R.F, R.tw, R.S, R.CH, R.G
    P = R.PART
    TL, XL = R.TL, R.XL
    hops = []
    # ------------------------------------------------------------------ parts and their sizes
    pF = [("stack", "31 counters", "64 bits, event\nand ID match\n(flops)")]
    pC = [("store", "ACD Registers", "iohpmevt, iohpmctr,\niocountinh,\niocountovf\n(flops)"),
          ("store", "Pending bits", "(Interrupt\nSender)")]
    pH = [("stack", "31 counters", "64 bits, event\nand ID match\n(flops)"),
          ("store", "Walk Slice", "iohpmcycles,\niohpmevt, iohpmctr,\niocountinh\n(flops)")]
    pG = [("store", "C2T receiver:\nACD overflow bits", "31 bits (flops)"),
          ("mux", "ACD-Link Slice:\nread select", "right"), ("cloud", "ACD-Link Slice:\npmip OR", None)]
    # ------------------------------------------------------------------ x positions
    xF0 = 14.0                                 # ACD band: F, lane, C, lane, D (events from above)
    chip = lambda t: len(t) * CHIP_SIZE * F * 0.55 + 12 + 0.6 * S
    xF1 = xF0 + max(R.need(pF), chip("ACD: Performance Monitor (F)"))
    xC0 = xF1 + tw("2 iohpmevt_*/iocountinh 31\u00d764") + 2.0 * S
    xC1 = xC0 + max(R.need(pC), chip("ACD: Configuration and Control (C)"))
    xD0 = xC1 + tw("4 msg_c*_o 64") + 1.5 * S
    dw = max(tw("C2T sender,", P) + 1.6 * S, 3.4 * S)
    xD1 = xD0 + dw
    xH0 = XL + tw("1 ptw_s1_walk, ptw_s2_walk 2") + 1.5 * S        # ATD band: lane, H, lane, G, lane, tag
    xH1 = xH0 + max(R.need(pH), chip("ATD: Table Walk (H)"))
    xG0 = xH1 + tw("4 atd_hpm_rvalid 31") + 1.5 * S
    xG1 = xG0 + R.need(pG)
    # D above the right part of G
    shift = max(0.0, (xG1 - 0.4 * S) - xD1)
    xD0, xD1 = xD0 + shift, xD1 + shift
    if xD1 > xG1 - 0.4 * S:
        xG1 = xD1 + 0.4 * S

    # ------------------------------------------------------------------ y positions
    TH = 8 * F * 1.2 + 10
    YT0 = 14 + TH + 16                         # event wire ends, under the braces of the tags above F
    A0 = YT0 + 2.4 * R.LH
    a = [A0 + CH + 0.7 * S + k * S for k in range(5)]      # ACD lanes
    A1 = a[-1] + 0.8 * S                       # bottom of the ACD band
    YLK = 2.4 * R.LH                           # link wires between the bands (names beside them)
    B0 = A1 + YLK
    b = [B0 + CH + 0.7 * S + k * S for k in range(5)]      # ATD lanes
    B1 = b[-1] + 0.8 * S
    YAP = B1 + 2.4 * R.LH                      # APB wire ends (names beside them)
    # ------------------------------------------------------------------ ACD band
    fy0, fy1 = A0, A1
    d.region(xF0, fy0, xF1 - xF0, fy1 - fy0, "ACD: Performance Monitor (F)", at="left", outer=True)
    R.parts(fy0 + CH, fy1, xF0, xF1, pF)
    d.region(xC0, fy0, xC1 - xC0, fy1 - fy0, "ACD: Configuration and Control (C)", at="left", outer=True)
    R.parts(fy0 + CH, fy1, xC0, xC1, pC)
    dbox = d.block(xD0, a[0] - 0.5 * S, dw, A1 - (a[0] - 0.5 * S), "ACD: Link\nInterface (D)", size=P,
                   fill="#f5f5f5", stroke="#666666", sub="C2T sender,\nT2C receiver")

    def hw(y, x0, x1, name, width, num=None, wa=None, near="src"):
        """Horizontal wire x0 -> x1; its name near the source (or the consumer) end. The width slash stands far
        enough from the arrow head that its number (written after the slash) ends before the block edge."""
        if wa is None:
            wa = max(14.0, tw(str(width), 6) + 10) if x1 > x0 else 14.0
        L = tw(name) + (tw(str(num), 8, True) + 4 if num is not None else 0)
        span = abs(x1 - x0)
        pos = (8 + L / 2) / span if near == "src" else 1 - (wa + 14 + L / 2) / span
        pos = min(max(pos, 0.05), 0.95)
        d.wire([(x0, y), (x1, y)], name, width, num=num, pos=pos, width_at=wa)

    for k, (nm, tg) in enumerate((("riscv_hpmevt_intf[0]", "Bus Handler"), ("riscv_hpmevt_intf[1]", "TLB Queue"))):
        xe = xF0 + (0.27 + 0.46 * k) * (xF1 - xF0)
        R.short(xe, YT0, A0, nm, 99, side="right" if k else "left")
        tg_w = tw(tg, 8) + 16
        xm_, tip = _hbrace(d, xe - 6, xe + 6, YT0, opens="down")
        d.tag(xm_ - tg_w / 2, 14, tg_w, TH, tg, size=8)
    d.label(xF0 + 0.27 * (xF1 - xF0) - 7, A0 - 2.4 * R.LH / 2 - 0.9 * 7 * F, "1", size=8, anchor="end",
            color="#e00000", weight="bold")
    d.label(xF0 + 0.73 * (xF1 - xF0) + 7, A0 - 2.4 * R.LH / 2 - 0.9 * 7 * F, "1", size=8, anchor="start",
            color="#e00000", weight="bold")
    with d.align(wend="left"):
        hw(a[0], xC0, xF1, "iohpmevt_*/iocountinh", "31\u00d764", num=2)
        hw(a[1], xC0, xF1, "iohpmctr_counter_r", "64\u00d731", num=2)
        hw(a[2], xC0, xF1, "iommu_ipsr_pmip_clr", 1, num=5)
        hw(a[3], xF1, xC0, "iohpmctr_counter", "64\u00d731", num=4)
        hw(a[4], xF1, xC0, "iohpmevt_of", 31, num=3)
    with d.align(wend="right"):
        hw(a[0], xC1, xD0, "msg_n*_i", 64, num=3)
        hw(a[1], xC1, xD0, "msg_r*_i", 64, num=4)
        hw(a[2], xD0, xC1, "msg_c*_o", 64, num=4)
    # ------------------------------------------------------------------ link
    xl1, xl2 = xD0 + dw / 2 - 1.3 * S, xD0 + dw / 2 + 1.3 * S
    gy0, gy1 = B0, B1
    R.short(xl1, dbox.b, gy0, "c2t_t*", 64)
    R.short(xl2, gy0, dbox.b, "t2c_t*", 64, side="right")
    # ------------------------------------------------------------------ ATD band
    d.region(xH0, gy0, xH1 - xH0, gy1 - gy0, "ATD: Table Walk (H)", at="left", outer=True)
    R.parts(gy0 + CH, gy1, xH0, xH1, pH)
    d.region(xG0, gy0, xG1 - xG0, gy1 - gy0, "ATD: ACD Link (G)", at="left", outer=True)
    R.parts(gy0 + CH, gy1, xG0, xG1, pG)
    with d.align(wend="right"):
        hw(b[0], XL, xH0, "ddt_walk, pdt_walk", 2, num=1)
        hw(b[1], XL, xH0, "cdw_did/pv/pid", 45, num=1)
        hw(b[2], XL, xH0, "ptw_s1_walk, ptw_s2_walk", 2, num=1)
        hw(b[3], XL, xH0, "ptw_gscid/pscid", 36, num=1)
    R.ltag(b[0], b[1], "CDW")
    R.ltag(b[2], b[3], "PTW")
    with d.align(wend="right"):
        hw(b[0], xH1, xG0, "atd_hpmevt", "64\u00d731", num=4)
        hw(b[1], xH1, xG0, "atd_hpmctr", "64\u00d731", num=4)
        hw(b[2], xH1, xG0, "atd_hpm_rvalid", 31, num=4)
        hw(b[3], xH1, xG0, "atd_iocntovf", 32, num=3)
        hw(b[4], xH1, xG0, "atd_pmip_clr", 1, num=5)
    # APB front end under the ATD band
    xa1, xa2 = xH1 - 0.5 * S - tw("tw_apb_*") - 2.4 * S, xH1 - 0.5 * S - tw("tw_apb_*")
    xa3, xa4 = xG0 + tw("iommu_apb_*") + 1.2 * S, xG0 + tw("iommu_apb_*") + 3.8 * S
    R.short(xa1, YAP, gy1, "iommu_apb_*", 32)
    R.short(xa2, gy1, YAP, "tw_apb_*", 32, side="right")
    R.short(xa3, YAP, gy1, "iommu_apb_*", 32)
    R.short(xa4, gy1, YAP, "tc_apb_*", 32, side="right")
    xm_, tip = _hbrace(d, xa1 - 6, xa4 + 6, YAP, opens="up")
    aw = tw("APB Front End", 8) + 24
    d.tag(xm_ - aw / 2, tip, aw, 8 * F * 1.2 + 10, "APB Front End", size=8)
    # pmip to the Software Interface, under the ACD Link
    xpm = xG1 - 1.2 * S
    R.short(xpm, gy1, YAP, "atd_ipsr_pmip", 1)
    xm2, tip2 = _hbrace(d, xpm - 6, xpm + 6, YAP, opens="up")
    sw2 = tw("Software Interface", 8) + 24
    d.tag(xm2 - sw2 / 2, tip2, sw2, 8 * F * 1.2 + 10, "Software Interface", size=8)
    # ------------------------------------------------------------------ the two halves, under everything
    d.key([
        (1, "Events", "Each half counts its own events."),
        (2, "Settings", "Event selections, inhibit bits and written counter values."),
        (3, "Overflow", "OF bits to pmip; ACD bits travel in INTERRUPT."),
        (4, "Read", "Through the ACD-link slice; ACD values by CFG_ACCESS."),
        (5, "Clear", "Writing 1 to ipsr.pmip clears the OF bits."),
    ], side="bottom", cols=3, balance="lines")
    d.save(path)


# ============================================================================ MF-6: debug translation
def debug_translation(path, W=469, H=526):
    """Debug translation across the two halves: a sequence over four lifelines (software; the ACD-link slice,
    iommu_tc_apb.sv and the T2C sender / C2T receiver of iommu_atd_tc.sv; the Debug Translation block,
    iommu_acd_dbg.sv; the debug entry of the TLB Queue), with red step numbers equal to the numbered list of
    the Debug Translation section, and an inset with the states of the Debug Translation block (S_IDLE,
    S_REQ, S_BUSY, S_ACK0, S_ACK1 of iommu_acd_dbg.sv:57-61, drawn without the S_ prefix; transitions at
    iommu_acd_dbg.sv:139-174). DBG request: 3 beats (code, IOVA[63:12], tr_req_ctl), DBG response: 2 beats
    (code, response word). No timing is drawn: the cycle counts are in the chapter table."""
    d = DK(W, H)
    F, tw, S, CH = _metrics(d)
    LH = 7 * F * 1.2
    P = 7.5
    # ------------------------------------------------------------------ lifelines
    heads = ["Software", "ATD:\nACD-Link Slice", "ACD: Debug\nTranslation (E)", "ACD: TLB Queue\n(debug entry)"]
    hw_ = max(tw(h, 8, True) for h in ("ACD: TLB Queue", "ACD-Link Slice")) + 16
    gapx = tw("code, IOVA[63:12], tr_req_ctl") + 1.6 * S
    X = [14 + hw_ / 2 + k * gapx for k in range(4)]
    Y0 = 14
    hh = 2 * 8 * F * 1.2 + 10
    for k, (x, h) in enumerate(zip(X, heads)):
        if k == 0:
            d.tag(x - hw_ / 2, Y0, hw_, hh, h, size=8)
        else:
            d.block(x - hw_ / 2, Y0, hw_, hh, h, size=8, weight="bold")
    yl0 = Y0 + hh
    # rows
    r = {}
    y = yl0 + 2.2 * LH + 0.6 * S
    r[1] = y; y += 1.4 * S                    # software writes
    r["busy"] = y; y += 1.4 * S
    r[2] = y + 1.2 * LH; y = r[2] + 1.2 * S   # DBG request
    r[3] = y + 0.6 * S; y = r[3] + 2.2 * S    # decode box
    r["req"] = y + 1.2 * LH; y = r["req"] + 0.8 * S
    r["tlb"] = y + 0.9 * S; y = r["tlb"] + 2.4 * S
    r["ack"] = y + 1.2 * LH; y = r["ack"] + 1.0 * S
    r[5] = y + 2.2 * LH; y = r[5] + 1.0 * S
    r[6] = y + 0.9 * S; y = r[6] + 2.2 * S
    yl1 = y
    for x in X:
        d.line([(x, yl0), (x, yl1)], arrow=None, color="#666666", sw=0.8)

    def msg(y, k0, k1, l1, l2=None, num=None):
        """Message arrow between lifelines k0 -> k1, its name (and contents) above it."""
        x0, x1 = X[k0], X[k1]
        d.line([(x0, y), (x1, y)], sw=1.0)              # the tip touches the target lifeline (rule 6.12)
        xm = (x0 + x1) / 2
        lines = [l1] + ([l2] if l2 else [])
        for i, t in enumerate(reversed(lines)):
            d.label(xm, y - 4 - i * LH, t, size=7)
        if num is not None:
            d.callout(min(x0, x1) + 12, y + 0.55 * S, num)

    def box(y, k, text, num=None, w=None, fill="#ffffff"):
        lines = text.split("\n")
        bw = w or max(tw(l, P) for l in lines) + 1.4 * P * F
        bh = len(lines) * P * F * 1.2 + 0.9 * P * F
        b = d.block(X[k] - bw / 2, y - bh / 2, bw, bh, text, size=P, weight="normal", fill=fill)
        if num is not None:
            d.callout(b.x - 9, b.y + 6, num)
        return b

    msg(r[1], 0, 1, "writes tr_req_iova, then the low", "and the upper word of tr_req_ctl", num=1)
    box(r["busy"], 1, "busy bit set")
    msg(r[2], 1, 2, "DBG request (T2C, 3 beats):", "code, IOVA[63:12], tr_req_ctl", num=2)
    box(r[3], 2, "takes device ID, PV, process ID,\nNW, execute and privilege", num=3)
    msg(r["req"], 2, 3, "dbg_translate_req", num=4)
    box(r["tlb"], 3, "lookup; walk on a miss;\nresult not cached,\nfault not reported")
    msg(r["ack"], 3, 2, "dbg_translate_ack")
    msg(r[5], 2, 1, "DBG response (C2T, 2 beats):", "code, tr_response word", num=5)
    box(r[6], 1, "stores tr_response;\nclears the busy bit\nand tr_req_ctl", num=6)
    # states of the Debug Translation block along its lifeline
    xs = X[2] + 6
    for t, yy in (("IDLE", (r[1] + r[2]) / 2 - 0.3 * S), ("REQ", (r[3] + r["req"]) / 2 + 0.45 * S),
                  ("BUSY", (r["req"] + r["ack"]) / 2), ("ACK0, ACK1", (r["ack"] + r[5]) / 2),
                  ("IDLE", r[6])):
        d.label(xs, yy, t, size=7, anchor="start", style="italic")
    # ------------------------------------------------------------------ state inset
    names = ["IDLE", "REQ", "BUSY", "ACK0", "ACK1"]
    rr = d.fsm_radius(names)
    sy = yl1 + 2.6 * S + rr
    xs0 = X[0] + 0.2 * S
    step = (X[3] - xs0) / 4
    St = {n: d.fsm_state(xs0 + k * step, sy, rr, n) for k, n in enumerate(names)}
    d.fsm_start(St["IDLE"], ang=180, length=0.9 * S)
    d.fsm_arc(St["IDLE"], St["REQ"], "third beat of\nthe request", bend=0.16, t=0.5)
    d.fsm_arc(St["REQ"], St["BUSY"], "request\naccepted", bend=0.16)
    d.fsm_arc(St["BUSY"], St["ACK0"], "result\nreturned", bend=0.16)
    d.fsm_arc(St["ACK0"], St["ACK1"], "beat\naccepted", bend=0.16)
    d.fsm_arc(St["ACK1"], St["IDLE"], "last beat accepted", via=((St["ACK1"][0] + St["IDLE"][0]) / 2, sy + rr + 1.6 * S),
              side=-1)
    d.label(X[0] - hw_ / 2, sy - rr - 1.6 * S, "States of the Debug Translation block", size=8, anchor="start",
            weight="bold")
    d.save(path)


if __name__ == "__main__":
    build(config_walk, os.path.join(FIG, "ch07", "fig-07-02a-config-walk.svg"))   # portrait (rule 6.8)
    build(config_regs, os.path.join(FIG, "ch07", "fig-07-02b-config-regs.svg"))
    os.makedirs(os.path.join(FIG, "ch16"), exist_ok=True)
    build(hpm, os.path.join(FIG, "ch16", "fig-16-01-hpm.svg"), landscape=True)
    build(debug_translation, os.path.join(FIG, "ch16", "fig-16-02-debug-translation.svg"))

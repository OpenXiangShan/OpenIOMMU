"""Chapter 12 and 13 figures: Software Interface, Command Queue engine and MSI engine.

Signal-level figures name every connection with the RTL wire name (as joined in the parent module) and
its width; red numbers are the call-outs explained in the Key panel inside each figure. The Software
Interface is split into two figures: the register side with the FQ and PQ engines (si_registers) and the
CQ and MSI engines (si_engines); the wires between them end on tags that name the other figure.
"""
import os
from svgdiag import Diagram
from svgdiag_v2 import DiagramV2
import keypanel
from keypanel import KeyMixin, build
from keyfit import KeyFit

HERE = os.path.dirname(os.path.abspath(__file__))
OK = "#e6f2e5"      # light accents (were #d5e8d4, #ffe6cc)
ERR = "#fff3e6"
STATE = "#dae8fc"


class D(DiagramV2):
    """Buses (more than one bit) are drawn 2 px, control wires 1 px. hops: crossing points (x, y) where a
    horizontal segment jumps over a vertical wire (arc jump, rule 3.7); a local helper, the kit is not changed."""
    hops = ()

    def wire(self, pts, name=None, width=None, *a, **k):
        k.setdefault("bus", width is not None and (isinstance(width, str) or width > 1))
        return super().wire(pts, name, width, *a, **k)

    def _t(self, x, y, s, *a, rotate=None, **k):
        # names on vertical wires: move the rotated text 2.5 px further from the wire so that the
        # underscores do not touch a 2 px bus line (local, the kit is not changed)
        return super()._t(x - 2.5 if rotate == -90 and self._mute else x, y, s, *a, rotate=rotate, **k)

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

    def shift(self, k_items, k_cells, dy):
        """Move everything drawn since (k_items, k_cells) down by dy (SVG group and draw.io geometry)."""
        self.items[k_items:] = [f'<g transform="translate(0,{dy})">'] + self.items[k_items:] + ["</g>"]
        for n in range(k_cells, len(self.cells)):
            c = self.cells[n]
            if c[0] == "v":
                self.cells[n] = c[:2] + (round(c[2] + dy, 1),) + c[3:]
            else:
                self.cells[n] = (c[0], [(x, y + dy) for x, y in c[1]]) + c[2:]


class DK(KeyFit, KeyMixin, D):
    """D with the key panel inside the figure (rule 6.7) and every text printed at 7 pt or more."""

    def key_at(self, x, y, w, entries, **kw):
        """Key panel with its top-left corner at (x, y) and width w (canvas units), sized to its entries:
        key_panel() places a bottom panel under the bounding box it measures, so it is handed (x, y - gap, w, 0)."""
        gap = kw.get("gap_pt", keypanel.GAP_PT) / self.real_scale
        real = keypanel.svg_bbox
        keypanel.svg_bbox = lambda _svg: (x, y - gap, w, 0.0)
        try:
            return self.key(entries, side="bottom", **kw)
        finally:
            keypanel.svg_bbox = real


def _helpers(d, XL, XB, TL, TR, TW=76):
    """Wire-label placement and neighbour tags shared by the two Software Interface figures."""
    def tw(name, num):
        return (len(name or "") * 7 * d.k() * Diagram.FS * 0.52 +
                ((len(str(num)) * 5.0 * Diagram.FS + 3) if num else 0) + 3)

    def hw(p, name, w, num, x0, seg=0, **k):
        (ax, _), (bx, _) = p[seg], p[seg + 1]
        d.wire(p, name, w, num=num, seg=seg, pos=(x0 + tw(name, num) / 2 - ax) / (bx - ax), **k)

    def ltag(y0, y1, t):
        d.tag(TL, y0, TW, y1 - y0, t, size=7.5)
        d.bracket(XL, y0 + 3, y1 - 3, opens="right", stub=14)

    def rtag(y0, y1, t):
        d.tag(TR, y0, TW, y1 - y0, t, size=7.5)
        d.bracket(XB, y0 + 3, y1 - 3, opens="left", stub=14)
    return hw, ltag, rtag


def si_registers(path):
    """Figure 13-1: APB front end, queue slice, FQ engine and PQ engine. The CQ and MSI engines are the
    neighbours drawn in Figure 13-2 (tags on the right)."""
    DY = 18                                   # the lower part is drawn in its own coordinates, then moved down
    d = DK(900, 610 + DY)
    # Key panel: in the space right of the Software Interface, under the APB rows and above the CQ engine
    # rows, sized to its entries; the right-hand tags sit beyond it.
    KX, KY, KW = 704, 150, 206.0 / d.real_scale
    XL, XB = 80, KX + KW + 16                 # left and right brackets (wire ends)
    TL, TR = 4, XB + 14                       # left and right tags
    S = 22                                    # spacing of parallel wires
    FI, FIW, FF, FW = 246, 58, 330, 56        # FQ/PQ FIFO column, FSM column
    R = FF + FW                               # right edge of the FQ and PQ FSMs
    RG, RGW = 584, 84                         # queue registers
    XR = 712                                  # labels of the right-hand wires start here
    hw, ltag, rtag = _helpers(d, XL, XB, TL, TR, TW=62)
    rtag2 = rtag
    XB2 = XB
    kb = d.key_at(KX, KY, KW, [
        (1, "APB port", "APB access from the wrapper and its response."),
        (2, "Captured access", "Write enable, offset, write data and read enable."),
        (3, "Slice responses", "Read data, ready and claim of each slice."),
        (4, "Register values", "Queue registers, ipsr clear bits, icvec, MSI table."),
        (5, "Engine status", "Hardware heads and tails, status bits and ipsr bits."),
        (6, "Fault records", "256-bit records of the PTW, CDW and ACD Link."),
        (7, "Page requests", "128-bit page requests of the CDW."),
        (8, "Table-walk port writes", "Record writes of the FQ and PQ engines."),
        (9, "Interrupt causes", "fip and pip, to the MSI engine."),
    ], cols=1, pt=7.5)
    YCQ = 420                                 # CQ engine rows (under the key panel)
    if kb.y + kb.h > YCQ + DY - 14:
        print(f"  KEY: panel bottom {kb.y + kb.h:.0f} runs into the CQ rows at {YCQ + DY - 14}")

    m = d.mark()
    # ---------------------------------------------------------------- crossings with arc jumps (lower part)
    d.hops = [(410, 424), (410, 446)]
    # ---------------------------------------------------------------- Software Interface
    d.region(218, 150, 470, 432, "Software Interface", at="right", outer=True)
    d.region(RG - 8, 180, RGW + 16, 276, "Queue Slice", at="right")
    d.store(RG, 210, RGW, 242, "Queue\nregisters\nand MSI table",
            sub="cqb, cqt, cqcsr,\nfqb, fqh, fqcsr,\npqb, pqh, pqcsr,\nipsr, icvec;\nMSI table\n16 \u00d7 89\n(flops)",
            size=7.5)
    # FQ engine: three input FIFOs and the FSM
    d.region(226, 158, R + 4 - 226, 222, "FQ Engine", at="left")
    FQL = d.align("fql", widths="consumer")                        # aligned group: every wire between the left tags and the FQ engine
    for y, n, t in [(198, "ptw", "PTW\n(Table Walk)"), (246, "cdw", "CDW\n(Table Walk)"), (294, "acd", "ACD Link")]:
        d.store(FI, y - 10, FIW, 42, "FIFO", sub="16 \u00d7 256\n(flops)", size=7)
        d.wire([(FI + FIW, y + 11), (FF, y + 11)], None, 256, width_at=20)
        ltag(y - 10, y + 32, t)
        with FQL:
            d.wire([(XL, y), (FI, y)], f"{n}_fq_valid/record", 256, num=6, width_at=17)
            d.wire([(FI, y + S), (XL, y + S)], f"{n}_fq_ready", 1, num=6)
    d.block(FF, 188, FW, 186, "FQ FSM\n(9 states)", size=7.5, weight="normal")
    ltag(333, 373, "Table-Walk\nPort Arbiter")
    with FQL:
        d.wire([(FF, 342), (XL, 342)], "fq_aw*, fq_w*", 256, num=8, width_at=9)
        d.wire([(XL, 364), (FF, 364)], "fq_b*", 4, num=8)
    d.align_flush()
    # PQ engine
    d.region(226, 390, R + 4 - 226, 130, "PQ Engine", at="left")
    d.store(FI, 418, FIW, 42, "PQ FIFO", sub="16 \u00d7 128\n(flops)", size=7)
    d.wire([(FI + FIW, 439), (FF, 439)], None, 128, width_at=20)
    d.block(FF, 418, FW, 94, "PQ FSM\n(5 states)", size=7.5, weight="normal")
    ltag(418, 460, "CDW\n(Table Walk)")
    ltag(473, 513, "Table-Walk\nPort Arbiter")
    with d.align(widths="consumer"):
        d.wire([(XL, 428), (FI, 428)], "pq_pri_wen/wdata", 128, num=7, width_at=17)
        d.wire([(FI, 450), (XL, 450)], "pq_pri_full", 1, num=7)
        d.wire([(FF, 482), (XL, 482)], "pq_aw*, pq_w*", 256, num=8, width_at=9)
        d.wire([(XL, 504), (FF, 504)], "pq_b*", 4, num=8)
    # ---------------------------------------------------------------- register values and status (FQ, PQ)
    for rows in ([(258, "iommu_fq*, iommu_ipsr[1]", 44, 4, 0), (280, "iommu_fqt, fqcsr_r", 32, 5, 1)],
                 [(424, "iommu_pq*, iommu_ipsr[3]", 44, 4, 0), (446, "iommu_pqt, pqcsr_r", 32, 5, 1)]):
        with d.align():
            for y, n, w, k, out in rows:
                d.wire([(R, y), (RG, y)] if out else [(RG, y), (R, y)], n, w, num=k)
    # ---------------------------------------------------------------- CQ engine (Figure 13-2)
    rtag2(YCQ - 14, YCQ + 36, "CQ Engine\n(Figure 13-2)")
    # names start at XR, as the MSI engine rows under them (hand alignment: wirealign finds no common place here)
    hw([(RG + RGW, YCQ), (XB2, YCQ)], "iommu_cq*, iommu_ipsr[0]", 44, 4, XR, width_at=24)
    hw([(XB2, YCQ + 22), (RG + RGW, YCQ + 22)], "iommu_cqh, cqcsr_r", 32, 5, XR, width_at=20)
    # ---------------------------------------------------------------- MSI engine (Figure 13-2)
    YH, YI, YF, YP = 474, 496, 540, 562
    rtag2(YH - 4, YP + 10, "MSI Engine\n(Figure 13-2)")
    d.wire([(XB2, YH), (RG + 72, YH), (RG + 72, 452)], "iommu_ipsr_hw2sw", 4, num=5, seg=0, width_at=12,
           pos=0.42)
    d.wire([(RG + 40, 452), (RG + 40, YI), (XB2, YI)], "iommu_icvec, iommu_msi_*", 56, num=4, seg=1, width_at=24,
           pos=0.55)
    hw([(R, 352), (410, 352), (410, YF), (XB2, YF)], "iommu_ipsr_fip", 1, 9, XR, seg=2, width_at=24)
    hw([(380, 512), (380, YP), (XB2, YP)], "iommu_ipsr_pip", 1, 9, XR, seg=1, width_at=24)
    d.flop(398, 352)                          # iommu_ipsr_fip: set/hold CSR bit (iommu_atd_fq.sv:414-424)
    d.flop(380, 540, horizontal_wire=False)   # iommu_ipsr_pip: set/hold CSR bit (iommu_atd_pq.sv:309-319)
    # single-cycle division only: no lines through the FQ / PQ input FIFOs (each read by its engine's state
    # machine when that machine is ready, iommu_atd_fq.sv, iommu_atd_pq.sv), nor through the queue
    # registers / MSI table (CSR storage). No flops on iommu_ipsr_fip / _pip / _hw2sw: interrupt-pending CSR
    # bits held until software clears them (iommu_atd_fq.sv:415-424, iommu_atd_pq.sv:310-319,
    # iommu_atd_msi.sv:866-913).
    d.shift(m, DY)
    # ---------------------------------------------------------------- APB front end (ATD top), final coordinates
    YP_, YB, YTW, YPA, YBA, YTC, YSW, YO = 14, 50, 72, 94, 116, 138, 104, 110
    XPV, XBV, XSV = 476, 464, 452             # verticals: penable, captured access, queue-slice response
    YQB, YQP, YQS = 216 + DY, 227 + DY, 237 + DY   # rows into / out of the queue slice
    d.hops = [(XPV, YB), (XBV, YTW), (XPV, YTW), (XPV, YBA), (XSV, YTC), (XBV, YTC), (XPV, YTC), (XPV, YQB)]
    d.region(98, 24, 345, 134, "APB Front End", at="right", outer=True)
    AR = 196                                  # APB register column: capture and registered response
    d.regcol(AR, YB - 13, 26, 26, 1)          # capture register (iommu_atd.sv:398-410)
    d.label(AR - 6, YB + 24, "capture", size=7, anchor="end")
    d.regcol(AR, YO - 13, 26, 26, 1)          # registered response (iommu_atd.sv:416-438)
    d.mux(236, 62, 24, 90, "", out="left", inputs=[(YTW, "1"), (YSW, "2"), (YTC, "0")])
    d.line([(236, YO), (AR + 26, YO)], sw=1.6)
    d.legend(108, 129, ["priority 0 > 1 > 2,", "select: slice claims;", "none claims: error"], size=6, style="italic")
    ltag(6, 120, "APB port\n(wrapper)")
    hw([(XL, YP_), (XB, YP_)], "iommu_penable_i", 1, 1, 102)
    hw([(XL, YB), (AR, YB)], "iommu_p*_i", 32, 1, 102, width_at=17)
    hw([(AR, YO), (XL, YO)], "iommu_p*_o", 32, 1, 120, width_at=12)
    rtag(4, 82, "Walk Slice\n(Table Walk)")
    rtag(86, 146, "ACD-Link Slice\n(ACD Link)")
    hw([(AR + 26, YB), (XB, YB)], "iommu_apb_wen/addr/wdata/ren", 32, 2, 500, width_at=24)
    d.wire([(XBV, YBA), (XB, YBA)], None, 32, width_at=24)
    d.wire([(XBV, YB), (XBV, YQB), (RG, YQB)], None, 32, width_at=24)
    d.junction(XBV, YB)
    d.junction(XBV, YBA)
    d.wire([(XPV, YPA), (XB, YPA)], None, None)
    d.wire([(XPV, YP_), (XPV, YQP), (RG, YQP)], None, None)
    d.junction(XPV, YP_)
    d.junction(XPV, YPA)
    hw([(XB, YTW), (260, YTW)], "tw_apb_rdata/ready/slverr", 32, 3, 500, width_at=10)
    hw([(XB, YTC), (260, YTC)], "tc_apb_rdata/ready/slverr", 32, 3, 500, width_at=10)
    hw([(RG, YQS), (XSV, YQS), (XSV, YSW), (260, YSW)], "sw_apb_rdata/ready/slverr", 32, 3, 284, seg=2, width_at=10)
    d.cycle_cut(AR + 13, YB, YO)              # APB capture and response registers
    d.save(path)


def si_engines(path):
    """Figure 13-2: CQ engine and MSI engine. The queue slice and the FQ and PQ engines are the neighbours
    drawn in Figure 13-1 (tags on the left)."""
    d = DK(1100, 700)
    XL, XB = 34, 1080                          # left and right brackets (wire ends)
    TL, TR = -56, 1094                          # left and right tags
    S = 22                                    # spacing of parallel wires
    CQ, CQW = 724, 70                         # CQ FSM
    MF, MFW = 260, 80                        # MSI FSM
    XR = 912                                  # labels of the right-hand wires start here
    QF, J1, J2 = 801, 811, 821                # CQ output flops, fan-out verticals
    YC, YIF, YWR = 370, 392, 414              # cip, IOFENCE write, IOFENCE ready
    IFX, IFW = 362, 92                       # IOFENCE FIFO
    ADX, ADW = 380, 74                        # A/D FIFO
    YPM = 580                                 # pmip
    hw, ltag, rtag = _helpers(d, XL, XB, TL, TR)
    d.hops = [(J1, 264), (J1, 314), (J1, 336), (J1, 358), (J2, 292), (J2, 314), (J2, 336), (J2, 358)]
    # ---------------------------------------------------------------- regions
    d.region(218, 150, 680, 536, "Software Interface", at="left", outer=True)
    d.region(486, 158, 394, 400, "CQ Engine", at="left")
    d.region(232, 300, 238, 370, "MSI Engine", at="left")
    # ---------------------------------------------------------------- queue slice -> CQ engine
    ltag(242, 296, "Queue Slice\n(Figure 13-1)")
    with d.align("qsl", start=XL + 34):
        d.wire([(XL, 258), (CQ, 258)], "iommu_cq*, iommu_ipsr[0]", 44, num=1)
        d.wire([(CQ, 280), (XL, 280)], "iommu_cqh, cqcsr_r", 32, num=2)
    # CQ engine
    d.store(488, 300, 76, 42, "DVM FIFO", sub="16 \u00d7 128\n(flops)", size=7)
    hw([(CQ, 310), (564, 310)], "dvm_rfifo_wdata", 128, None, 600, width_at=12)
    hw([(564, 332), (CQ, 332)], "dvm_rfifo_rdata", 128, None, 590, width_at=20)
    d.block(CQ, 188, CQW, 366, "CQ FSM\n(7 states),\ncommand\nchecks,\nDVM decode", size=7.5,
            weight="normal")
    # ---------------------------------------------------------------- right neighbours of the CQ
    # One command register (cq_fifo_wen / cq_fifo_wdata) drives cq_atd_fifo_* and cq_acd_fifo_*, and one
    # fence register (cq_iofence_atd_valid) drives both cq_atd_fence_valid branches (iommu_atd_cq.sv:550-626):
    # one flop each, fanned out after the flop.
    rows = [("Invalidation\nEngine\n(Table Walk)",
             [("i", "cq_atd_fifo_full", 1, 5), ("i", "cq_atd_fence_ready", 1, 5),
              ("f1", "cq_atd_fifo_wen/din", 128, 3), ("f2", "cq_atd_fence_valid", 1, 3)]),
            ("ACD Link",
             [("j1", "cq_acd_fifo_wen/din", 128, 4), ("i", "cq_acd_fifo_full", 1, 5),
              ("i", "cq_acd_fence_ready", 1, 5), ("i", "cq_acd_dvm_ready", 1, 5)]),
            ("ATS Link",
             [("j2", "cq_atd_fence_valid", 1, 3), ("j1", "cq_acd_fifo_wen/din", 128, 4),
              ("i", "cq_ats_fifo_full", 1, 5), ("i", "cq_atc_fence_ready", 1, 5)]),
            ("Table-Walk\nPort Arbiter",
             [("o", "cq_ar*", 56, 9), ("i", "cq_r*", 256, 9), ("i", "cq_ac*", 52, 10), ("h", "cq_cr*", 5, 10)])]
    ys = {}
    y = 198
    RIGHT = d.align("right", start=XR)          # aligned group: names from XR, widths in one column
    for t, ws in rows:
        rtag(y - 8, y + 3 * S + 8, t)
        for kind, n, w, k in ws:
            with RIGHT:
                if kind == "i":
                    d.wire([(XB, y), (CQ + CQW, y)], n, w, num=k)
                else:
                    x0 = {"o": CQ + CQW, "h": CQ + CQW, "f1": CQ + CQW, "f2": CQ + CQW, "j1": J1, "j2": J2}[kind]
                    d.wire([(x0, y), (XB, y)], n, w, num=k)
            ys.setdefault(kind, []).append(y)
            y += S
        y += 6
    yf1, yf2 = ys["f1"][0], ys["f2"][0]
    d.flop(QF, yf1)                           # cq_fifo_wen / cq_fifo_wdata: one-cycle registered write
    d.flop(QF, yf2)                           # cq_iofence_atd_valid: held until fence ready (no cycle line)
    d.flop(QF, ys["h"][0])                    # cq_crvalid: held until crready (no cycle line)
    d.line([(J1, yf1), (J1, ys["j1"][-1])], arrow=None, sw=1.6)
    d.junction(J1, yf1)
    d.junction(J1, ys["j1"][0])
    d.line([(J2, yf2), (J2, ys["j2"][0])], arrow=None)
    d.junction(J2, yf2)
    d.text(CQ + CQW + 48, ys["i"][-3] + 9, "unused", size=6.5, style="italic", anchor="start")
    d.cycle_cut(QF, yf1, yf1, ext=10)         # only the command register is a one-cycle step
    # ---------------------------------------------------------------- MSI engine
    d.block(MF, 330, MFW, 320, "MSI FSM\n(13 states)", size=7.5, weight="normal")
    d.store(IFX, YC + 14, IFW, YWR - YC + 2, "IOFENCE FIFO", sub="8 \u00d7 88\n(flops)", size=7)
    d.store(ADX, 592, ADW, 68, "A/D FIFO", sub="16 \u00d7 61\n(flops)", size=7)
    d.wire([(IFX, (YC + 14 + YWR + 16) / 2), (MF + MFW, (YC + 14 + YWR + 16) / 2)], None, 88, width_at=12)
    d.wire([(ADX, 626), (MF + MFW, 626)], None, 61, width_at=12)
    # CQ engine -> MSI engine: interrupt cause and fence completion write
    hw([(CQ, YC), (MF + MFW, YC)], "iommu_ipsr_cip", 1, 6, 500)
    hw([(CQ, YIF + 4), (IFX + IFW, YIF + 4)], "cq_iofence_wvalid/waddr/wdata", 96, 7, 500, width_at=10)
    hw([(IFX + IFW, YWR + 8), (CQ, YWR + 8)], "cq_iofence_wready", 1, 7, 500)
    d.flop(CQ - 12, YIF + 4)                  # cq_iofence_wvalid register (iommu_atd_cq.sv:697-704)
    d.flop(CQ - 12, YC)                       # iommu_ipsr_cip: set/hold CSR bit (iommu_atd_cq.sv:536-545)
    # left neighbours of the MSI engine
    ltag(338, 392, "Queue Slice\n(Figure 13-1)")
    MSL = d.align("msl", start=XL + 34, wend="right")  # every wire between the left tags and the MSI FSM
    with MSL:
        d.wire([(XL, 350), (MF, 350)], "iommu_icvec, iommu_msi_*", 56, num=1)
        d.wire([(MF, 380), (XL, 380)], "iommu_ipsr_hw2sw", 4, num=2)
    d.flop(MF - 12, 380)                      # iommu_ipsr_hw2sw: set/hold bits (iommu_atd_msi.sv:866-913)
    ltag(458, 512, "FQ and PQ\nEngines\n(Figure 13-1)")
    with MSL:
        d.wire([(XL, 470), (MF, 470)], "iommu_ipsr_fip", 1, num=6)
        d.wire([(XL, 500), (MF, 500)], "iommu_ipsr_pip", 1, num=6)
    ltag(588, 642, "Table-Walk\nPort Arbiter")
    with MSL:
        d.wire([(MF, 600), (XL, 600)], "msi_aw*, msi_w*", 256, num=9)
        d.wire([(XL, 630), (MF, 630)], "msi_b*", 4, num=9)
    # right neighbours of the MSI engine
    rtag(YPM - 12, YPM + 12, "ACD Link")
    rtag(594, 658, "PTW\n(Table Walk)")
    with d.align("msr", start=XR):
        d.wire([(XB, YPM), (MF + MFW, YPM)], "atd_ipsr_pmip", 1, num=6)
        for y, n, w in [(604, "up_ad_wen", 1), (626, "up_ad_waddr", 53), (648, "up_ad_wdata", 8)]:
            d.wire([(XB, y), (ADX + ADW, y)], n, w, num=8)
    # single-cycle division only. No lines through the DVM, IOFENCE and A/D FIFOs (each read by its engine's
    # state machine when that machine is ready, iommu_atd_cq.sv, iommu_atd_msi.sv). No flop on
    # iommu_ipsr_cip: interrupt-pending CSR bit held until software clears it (iommu_atd_cq.sv:535-544). The
    # fence-valid, crvalid and iofence_wvalid registers are set/hold registers (iommu_atd_cq.sv:616-626,
    # 734-743, 697-720): flop symbols, no cycle line.
    d.key([
        (1, "Register values", "CQ base, tail and control bits, the cip clear bit, icvec and the MSI table."),
        (2, "Engine status", "Hardware head, cqcsr status bits and the ipsr bits."),
        (3, "Commands to the Table Walk block", "128-bit command; fence request, also to the ATS Link."),
        (4, "Commands to the ACD Link and ATS Link", "The same 128-bit command."),
        (5, "Room and done", "Room in the three destinations; fence done and DVM done."),
        (6, "Interrupt causes", "cip, fip, pip and pmip, to the MSI engine."),
        (7, "IOFENCE.C completion write", "64-bit address (56 bits kept) and 32-bit data."),
        (8, "A-bit updates", "PTE address and 8-bit data, from the PTW."),
        (9, "Table-walk port requests", "Command reads and MSI-engine writes."),
        (10, "DVM snoop channel", "Snoop requests and snoop responses."),
    ], side="bottom", cols=4, pt=7.5, balance="lines")
    d.save(path)


def cq_states(path):
    """The seven states of the CQ engine with the condition of each transition."""
    d = Diagram(600, 330)
    w, h = 96, 26
    X, XD, XE = 290, 70, 520                 # main column, DVM column, ERROR column
    pos = {"IDLE": (X, 30), "FETCH": (X, 115), "DECODE": (X, 200), "IOFENCE_END": (X, 305),
           "ERROR": (XE, 200), "DVM_SYNC": (XD, 115), "DVM_COMP": (XD, 215)}
    for n, (x, y) in pos.items():
        fill = OK if n == "IDLE" else (ERR if n == "ERROR" else STATE)
        d.terminal(x, y, w, h, n, fill=fill, size=8.5)
    L = dict(size=7.5, anchor="start")
    r, l = X + w / 2, X - w / 2
    d.line([(X, 43), (X, 102)]); d.label(X + 6, 68, "CQ on and cqt \u2260\nmasked head", **L)
    d.line([(X, 128), (X, 187)]); d.label(X + 6, 153, "read accepted (all three\ntargets have room)", **L)
    d.line([(X, 213), (X, 292)]); d.label(X + 6, 248, "IOFENCE.C:\nfence requested", **L)
    d.line([(r, 194), (420, 194), (420, 35), (r - 1.5, 35)])
    d.label(426, 100, "IOTINVAL, IODIR,\nATS: command\nwritten; head + 1", **L)
    d.line([(r, 206), (XE - w / 2, 206)])
    d.label(r + 6, 224, "error response, illegal or\nunknown command; head + 1", **L)
    d.line([(XE, 187), (XE, 23), (r - 1.5, 23)])
    d.label(XE + 6, 100, "software\nwrites 1 to\nan error flag", **L)
    d.line([(l, 305), (200, 305), (200, 62), (278, 62), (278, 43)])
    d.label(206, 238, "ATD and ACD\ndone (AV = 1:\nwrite queued);\nhead + 1", **L)
    d.line([(l, 30), (XD, 30), (XD, 102)]); d.label(XD + 6, 64, "DVM Sync\nmessage", **L)
    d.line([(XD, 128), (XD, 202)]); d.label(XD + 6, 160, "ATD and ACD\nsync done", **L)
    d.line([(XD + w / 2, 215), (140, 215), (140, 52), (264, 52), (264, 43)])
    d.label(146, 130, "read\naccepted", **L)
    d.save(path)


def msi_flow(path):
    """How the MSI engine chooses and makes its next write; state names in each box."""
    d = DiagramV2(520, 440)
    XQ, XA, XJ = 100, 270, 440               # decision column, action column, JUDGE_MASK
    d.terminal(XQ, 22, 84, 26, "IDLE", fill=OK)
    qs = [("Unmasked\nmasked cause?", 80), ("IOFENCE\nwrite waiting?", 145), ("A-bit update\nwaiting?", 210),
          ("New pending\ncause?", 275)]
    acts = ["GET_CQ/FQ/PM/PQ_CFG:\nread table entry", "GET_IOFENCE_CFG: take\nIOFENCE FIFO head",
            "GET_UP_AD: take\nA/D FIFO head", "GET_CQ/FQ/PM/PQ_CFG:\nread table entry"]
    d.line([(XQ, 35), (XQ, 58)])
    for i, (t, y) in enumerate(qs):
        d.decision(XQ, y, 124, 44, t)
        d.action(XA, y, 124, 34, acts[i], size=8)
        d.wire([(XQ + 62, y), (XA - 62, y)], "Y")
        if i < 3:
            d.wire([(XQ + 0, y + 22), (XQ, qs[i + 1][1] - 22)], "N")
    d.wire([(XQ, 297), (XQ, 314), (22, 314), (22, 26), (XQ - 42 + 0.6, 26)], "N", seg=0)
    d.decision(XJ, 80, 110, 44, "JUDGE_MASK:\nmasked?")
    d.line([(XA + 62, 80), (XJ - 55, 80)])
    d.line([(XA + 62, 275), (XJ, 275), (XJ, 102)])
    d.wire([(XJ, 58), (XJ, 22), (XQ + 42, 22)], "Y: back to IDLE, pending kept", seg=1)
    d.action(XA, 345, 220, 34, "AW_REQ, W_DATA, B_RESP:\none-beat write, wait for the response")
    d.line([(XA + 62, 145), (355, 145), (355, 328)], arrow="end")
    d.line([(XA + 62, 210), (355, 210)], arrow=None)
    d.wire([(XJ + 55, 80), (505, 80), (505, 312), (355, 312)], "N", seg=1, arrow=None)
    d.junction(355, 210)
    d.junction(355, 312)
    d.decision(XA, 400, 100, 40, "OKAY?")
    d.line([(XA, 362), (XA, 380)])
    d.action(XQ, 400, 140, 34, "MSI: clear pending flag,\nset ipsr bit", fill=OK, size=8)
    d.wire([(XA - 50, 400), (XQ + 70, 400)], "Y")
    d.action(XJ, 400, 110, 34, "ERROR: pending\nflag kept", fill=ERR, size=8)
    d.wire([(XA + 50, 400), (XJ - 55, 400)], "N")
    d.line([(XQ, 417), (XQ, 430), (10, 430), (10, 18), (XQ - 42 + 0.6, 18)], arrow="end")
    d.line([(XJ, 417), (XJ, 430), (XQ, 430)], arrow=None)
    d.save(path)


def fq_states(path):
    """FQ engine (iommu_atd_fq.sv, enum fq_cs in declaration order; next-state logic lines 293-350), circle
    style as the state diagrams of states.py. The queue-full check has the first priority in IDLE, then the
    ACD Link FIFO, the PTW FIFO and the CDW FIFO."""
    d = Diagram(700, 520)
    names = ["IDLE", "ACD_AW_REQ", "ACD_W_DATA", "PTW_AW_REQ", "PTW_W_DATA", "CDW_AW_REQ", "CDW_W_DATA",
             "B_RESP", "ERROR"]
    r = d.fsm_radius(names)
    X0, X1, X2, X3 = 90, 300, 470, 630
    Y0, Y1, Y2, YE = 100, 240, 380, 450
    P = {"IDLE": (X0, Y1), "ACD_AW_REQ": (X1, Y0), "ACD_W_DATA": (X2, Y0), "PTW_AW_REQ": (X1, Y1),
         "PTW_W_DATA": (X2, Y1), "CDW_AW_REQ": (X1, Y2), "CDW_W_DATA": (X2, Y2), "B_RESP": (X3, Y1),
         "ERROR": (X0, YE)}
    S = {n: d.fsm_state(x, y, r, n) for n, (x, y) in P.items()}
    d.fsm_start(S["IDLE"], ang=180, length=22)
    d.fsm_arc(S["IDLE"], S["ACD_AW_REQ"], "fqen, ACD Link\nFIFO not empty", via=(185, 150), ea=50, side=-1)
    d.fsm_arc(S["IDLE"], S["PTW_AW_REQ"], "fqen, PTW FIFO not empty,\nACD Link FIFO empty", via=(195, Y1 - 4))
    d.fsm_arc(S["IDLE"], S["CDW_AW_REQ"], "fqen, CDW FIFO\nonly not empty", via=(200, 322), side=-1)
    for src in ("ACD", "PTW", "CDW"):
        a, w = S[src + "_AW_REQ"], S[src + "_W_DATA"]
        d.fsm_arc(a, w, "fq_awready", via=((a[0] + w[0]) / 2, a[1] - 6))
        d.fsm_arc(w, S["B_RESP"], "fq_wready", via=((w[0] + X3) / 2 + (8 if w[1] != Y1 else 0),
                                                     (w[1] + Y1) / 2 - (0 if w[1] != Y1 else 6)),
                  side=1 if w[1] <= Y1 else -1)
    d.fsm_arc(S["B_RESP"], S["IDLE"], "fq_bvalid, OKAY:\ntail + 1, record written", via=(360, 18), ea=90, eb=90, side=1)
    d.fsm_arc(S["B_RESP"], S["ERROR"], "fq_bvalid, not OKAY: fqmf = 1", via=(390, 500), side=-1)
    d.fsm_arc(S["IDLE"], S["ERROR"], "fqen, record waiting,\nqueue full: fqof = 1", via=(X0 - 26, (Y1 + YE) / 2),
              side=1)
    d.fsm_arc(S["ERROR"], S["IDLE"], "software writes 1\nto fqmf or fqof", via=(X0 + 26, (Y1 + YE) / 2),
              side=-1)
    d.save(path)


if __name__ == "__main__":
    for ch in ("ch12", "ch13"):
        os.makedirs(os.path.join(HERE, "..", ch), exist_ok=True)
    # the Software Interface is drawn in two figures (registers, FQ and PQ; CQ and MSI engines)
    build(si_registers, os.path.join(HERE, "..", "ch12", "fig-12-01a-si-registers.svg"), landscape=True)
    build(si_engines, os.path.join(HERE, "..", "ch12", "fig-12-01b-si-engines.svg"), landscape=True)
    # fig-12-02 (state diagram) is drawn by states.py
    msi_flow(os.path.join(HERE, "..", "ch13", "fig-13-01-msi-flow.svg"))
    fq_states(os.path.join(HERE, "..", "ch12", "fig-12-03-fq-states.svg"))

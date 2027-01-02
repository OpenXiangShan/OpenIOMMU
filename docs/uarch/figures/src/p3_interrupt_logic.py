"""Figures 14-2 Interrupt Causes and ipsr Clear (causes) and 14-3 MSI Engine Pending and ipsr Logic (engine),
profile B1 (logic schematic). Split of the former Figure 14-2 at the only bus between the two halves, the
four causes (iommu_ipsr_r -> msi_intp_i); each figure carries its Key panel (call-outs 1-3 and 1-7).

Every gate, flop, field and signal is taken from the OpenIOMMU RTL:
  rtl_atd/atd_sw/iommu_sw_apb.sv   ipsr clear register: if (iommu_apb_wen_i) {if addr == 0x054:
                                   iommu_ipsr[3:0] <= wdata[3:0]; else hold} else iommu_ipsr[3:0] <= 0.
                                   iommu_apb_wen_i (captured psel && pwrite, iommu_atd.sv:398-408) is high in
                                   every cycle of the APB access, so a 1 clears its cause for the whole access
                                   (10 cycles for ipsr). Drawn as EN = (addr == 0x054), CLR = !wen, clear wins.
                                   read: {28'd0, iommu_ipsr_i}
  rtl_atd/atd_tw/iommu_tw_apb.sv   walk-slice copy iommu_ipsr_pmip_clr <= wdata[2], same enable / clear
  rtl_atd/atd_sw/iommu_atd_sw.sv   iommu_ipsr_r = {pip, pmip, fip, cip}; iommu_ipsr[0] -> CQ clear,
                                   [1] -> FQ clear, [3] -> PQ clear, [2] not connected
  rtl_atd/atd_sw/iommu_atd_cq.sv   iommu_cip_en: clear first, set on cq_ie && (cq_mf || cq_cmd_to ||
                                   cq_cmd_ill || fence_w_ip); cq_ie = cqcsr[1]
  rtl_atd/atd_tc/iommu_atd_c2t.sv  atd_c2t_iocntovf: clear (atd_pmip_clr_i) first, load rdata[35:5] on
                                   an accepted INTERRUPT message
  rtl_atd/atd_tc/iommu_atd_tc.sv   atd_ipsr_pmip_o = |iommu_acd_iocntovf || |atd_iocntovf_i
  rtl_atd/atd_sw/iommu_atd_msi.sv  msi_intp <= msi_intp_i; cq_msi_flag (set on rise, set wins; clear on
                                   fall or flag && OKAY response of ID 7 in B_RESP); ipsr_hw2sw_cq (clear
                                   on fall first, set on flag && OKAY); msi_mask <=
                                   iommu_msi_mask_i[iommu_icvec_i[3:0]] in GET_CQ_CFG; JUDGE_MASK goes to
                                   AW_REQ only when msi_mask is 0
                                   masked-cause bookkeeping (FIX1, gate by gate):
                                   cq_cfg_ren: clear in AW_REQ or IDLE (clear first), set in GET_CQ_CFG
                                   cq_msi_mask <= msi_mask when msi_cs == AW_REQ && cq_cfg_ren
                                   cq_pending_en: clear on cq_pending_en && B_RESP && bvalid && OKAY &&
                                   bid == 7 (clear first), set on AW_REQ && cq_cfg_ren && msi_mask
                                   IDLE: 1st choice cq_msi_flag && cq_pending_en && !cq_msi_mask; later
                                   choice cq_msi_flag && (!cq_cfg_ren || !fq_cfg_ren || !pm_cfg_ren)
FIX1 layout: the walk-slice ipsr copy sits above the ipsr register so that atd_pmip_clr_i passes over
the top of the ipsr bus (the old crossing is gone); the ACD Link group is above the CQ engine group.
Space fix: the NOTE is wrapped into the left column under the EN/CLR legend, the queue-slice register is
lowered (SL), the middle column (ACD Link, CQ engine, clear taps, concatenation bar) is spread to the
bottom, icvec/msi_cfg_tbl sit higher, and the MSI flag band is GM units higher (canvas GM shorter).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from svgdiag_v2 import DiagramV2, Diagram, REG_FILL, REG_STROKE   # noqa: E402
import keypanel                                                    # noqa: E402
from keypanel import KeyMixin, build                               # noqa: E402
from keyfit import KeyFit                                          # noqa: E402

OUT = os.path.join(HERE, "..")


class D(DiagramV2):
    """Buses (more than one bit) 2 px with a width slash; one-bit nets 1 px without one.
    hops: crossing points (x, y) where a horizontal segment jumps over a vertical wire (arc)."""
    hops = ()

    def wire(self, pts, name=None, width=None, *a, **k):
        k.setdefault("bus", width is not None and (isinstance(width, str) or width > 1))
        return super().wire(pts, name, width, *a, **k)

    def line(self, pts, arrow="end", color="#000000", sw=0.8, dash=None, jump=True):
        hs = [h for h in self.hops if any(abs(a[1] - h[1]) < 0.1 and abs(b[1] - h[1]) < 0.1 and
                                          min(a[0], b[0]) < h[0] < max(a[0], b[0])
                                          for a, b in zip(pts[:-1], pts[1:]))]
        if not hs:
            return super().line(pts, arrow, color, sw, dash, jump)
        if not self._mute:
            self._edge(pts, arrow, color, sw, dash, jump=jump)
        out = f"M{pts[0][0]:.1f},{pts[0][1]:.1f}"
        for a, b in zip(pts[:-1], pts[1:]):
            on = sorted([h for h in hs if abs(a[1] - h[1]) < 0.1 and abs(b[1] - h[1]) < 0.1 and
                         min(a[0], b[0]) < h[0] < max(a[0], b[0])], key=lambda h: h[0], reverse=b[0] < a[0])
            for h in on:
                s = 1 if b[0] > a[0] else -1
                out += f" L{h[0] - s * 4:.1f},{h[1]:.1f} A4,4 0 0 {1 if s > 0 else 0} {h[0] + s * 4:.1f},{h[1]:.1f}"
            out += f" L{b[0]:.1f},{b[1]:.1f}"
        ds = f' stroke-dasharray="{dash}"' if dash else ""
        self.items.append(f'<path d="{out}" fill="none" stroke="{color}" stroke-width="{sw}"{ds}/>')
        if arrow in ("end", "both"):
            self._head(pts[-2], pts[-1], color)
        if arrow in ("start", "both"):
            self._head(pts[1], pts[0], color)


class DK(KeyFit, KeyMixin, D):
    """D with the key panel inside the figure (rule 6.7) and every text printed at 7 pt or more."""


    def key_at(self, x, y, w, entries, **kw):
        """Key panel with its top-left corner at (x, y) and width w (canvas units), placed in clear space of
        the drawing instead of under it: key_panel() places a bottom panel under the bounding box it
        measures, so it is handed the box (x, y - gap, w, 0)."""
        gap = kw.get("gap_pt", keypanel.GAP_PT) / self.real_scale
        real = keypanel.svg_bbox
        keypanel.svg_bbox = lambda _svg: (x, y - gap, w, 0.0)
        try:
            return self.key(entries, side="bottom", **kw)
        finally:
            keypanel.svg_bbox = real


GM = 50          # MSI engine compacted: the flag band moved up by GM, the canvas is GM shorter
LAY = dict(SL=90, YLEG=436, YNOTE=540, DA=-244, DC=194, YCQ=552, YFQ=600, YNC=648, YPQ=700,
           BT=226, BB=722, YBL=372)
# The former NOTE (cause 0 shown, repeated per cause) is in the chapter text and the MSI engine region title.


def srff_s(d, x, ys, **k):
    """S/R flop placed so that its S pin is at height ys."""
    return d.srff(x, ys - 44 * 0.27, **k)


def causes(path):
    """Figure 15-1: the four interrupt causes and the ipsr clear (APB write side, ACD Link pmip, CQ engine
    cip, FQ / PQ engines), concatenated into iommu_ipsr_r, which goes to the MSI engine of Figure 15-3."""
    d = DK(1010, 842 - GM)
    FS = Diagram.FS
    # ================================================================== software write side (left)
    # ipsr clear registers (queue slice: bits [3:0]; walk slice: bit 2). EN = captured offset == 0x054,
    # CLR = no write in progress (!iommu_apb_wen_i), clear wins; otherwise the value is held.
    XEN, XCL = 272, 284                       # EN and CLR distribution (verticals)
    SL = LAY["SL"]                            # queue-slice register lowered by SL
    d.hops = [(XEN, 164), (XEN, 130), (XCL, 130), (XCL, 270 + SL)]
    W = 48

    def clreg(x, y):
        r = d.dff(x, y, W, 40, en=True)
        d._t(x + W - 2.5, y + 40 - 3, "CLR", size=5.5, anchor="end")
        d.bubble(x + W - 8, y + 40 + 3)
        return r

    pmc = clreg(212, 110)
    ipw = clreg(212, 250 + SL)
    d.tag(4, 24, 48, 186, "APB\nwrite", size=7.5)
    d.wire([(52, 40), (XCL, 40), (XCL, 304 + SL), (212 + W - 8, 304 + SL), (212 + W - 8, 296 + SL)], "iommu_apb_wen_i", None,
           seg=0, pos=0.4)
    d.junction(XCL, 164)
    d.wire([(XCL, 164), (212 + W - 8, 164), (212 + W - 8, 156)], None, None)
    d.wire([(52, 70), (196, 70)], "iommu_apb_addr_i", 12, width_at=16, pos=0.42)
    o54 = d.op(196, 62, 62, 16, "== 0x054", size=6)
    d.wire([(o54.r, 70), (XEN, 70), (XEN, 240 + SL), (pmc["en"][0], 240 + SL), ipw["en"]], None, None)
    d.junction(XEN, 100)
    d.wire([(XEN, 100), (pmc["en"][0], 100), pmc["en"]], None, None)
    J0 = (196, 190)
    d.wire([(52, 190), J0], "iommu_apb_wdata_i", 32, arrow=None, pos=0.43, width_at=16)
    d.junction(*J0)
    d.wire([J0, (196, ipw["d"][1]), ipw["d"]], None, None)
    d.wire([J0, (196, pmc["d"][1]), pmc["d"]], None, None)
    d.tap(196, 152, "[2]", vertical_wire=True, side=-1)
    d.tap(196, 212 + SL // 2, "[3:0]", vertical_wire=True, side=-1)
    d.text(128, 104, "ipsr clear\n(walk slice)", size=7, weight="bold")
    d.text(128, 236 + SL, "ipsr clear\n(queue slice)", size=7, weight="bold")
    d.legend(14, LAY["YLEG"], ["EN: offset 0x054", "CLR: no APB write", "in progress;", "clear wins, else hold"],
             size=6.5, style="italic")
    d.callout(165, 382, 1)
    # ---------------------------------------------------------------- clear pulses on a vertical bus
    XB = 296
    YCQ, YFQ, YNC, YPQ = LAY["YCQ"], LAY["YFQ"], LAY["YNC"], LAY["YPQ"]
    d.wire([ipw["q"], (XB, ipw["q"][1]), (XB, YPQ)], "iommu_ipsr", 4, arrow=None, seg=1, pos=0.45, width_at=290)
    d.wire([(XB, YPQ), (520, YPQ)], "iommu_pip_clr_i", None, pos=0.55)
    d.tap(308, YPQ, "[3]")
    # ================================================================== pmip (ACD Link block of the ATD)
    DA = LAY["DA"]
    SX = 6                                   # contents shifted right so that the tags fit their text
    RE = 776                                  # right edge of the ACD Link and CQ engine regions
    d.region(306, 400 + DA, 684 - 306, 166, "ACD Link", at="right", outer=True)
    d.tag(312, 446 + DA, 74, 28, "ACD Link\nreceiver", size=7)
    cpy = d.dff(526 + SX, 436 + DA, 50, 48, sub="atd_c2t_iocntovf")
    d.wire([(386, 460 + DA), cpy["d"]], "atd_c2t_rdata_i[35:5]", 31, width_at=10, pos=0.47, size=6.5)
    d.wire([(360, 446 + DA), (360, 426 + DA), (540 + SX, 426 + DA), (540 + SX, 436 + DA)], None, None)
    d._t(540 + SX, 436 + DA + 2 + 5.2 * FS, "EN", size=5.5)
    d.text(462 + SX, 421 + DA, "INTERRUPT message accepted", size=6.5, style="italic")
    d._t(574 + SX, 436 + DA + 2 + 5.2 * FS, "CLR", size=5.5, anchor="end")
    d.wire([pmc["q"], (566 + SX, pmc["q"][1]), (566 + SX, 436 + DA)], "atd_pmip_clr_i", None, seg=0, pos=0.6)
    d.text(551 + SX, 516 + DA, "clear wins", size=7, style="italic")
    # the walk-slice HPM is outside the ACD Link (iommu_atd_tw.sv:333); its counters also take the pmip clear
    # (iommu_atd_tw.sv:357, 384; iommu_atd_hpm.sv:162)
    YH = 350
    d.tag(312, YH - 14, 74, 28, "Walk-slice\nHPM", size=7)
    c1_in, c1_out = d.lgate(600 + SX, 448 + DA, "or", n=3, comb=True, h=24, pitch=6)
    c2_in, c2_out = d.lgate(600 + SX, 530 + DA, "or", n=3, comb=True, h=24, pitch=6)
    d.wire([cpy["q"], c1_in[0]], None, 31, width_at=10)
    # the vertical runs 14 units before the gate input, so that the arrowhead (rule 6.10) has room
    d.wire([(386, YH), (580 + SX, YH), (580 + SX, c2_in[0][1]), c2_in[0]], "atd_iocntovf_i", 32, seg=0,
           width_at=11, pos=0.4)
    XHC = 292                                 # atd_pmip_clr_i branch to the walk-slice HPM
    d.junction(XHC, pmc["q"][1])
    d.wire([(XHC, pmc["q"][1]), (XHC, YH), (312, YH)], None, None)
    p_in, p_out = d.lgate(648 + SX, 489 + DA, "or", n=2, pitch=12, h=24)
    d.wire([c1_out, (632 + SX, c1_out[1]), (632 + SX, p_in[0][1]), p_in[0]], None, None)
    d.wire([c2_out, (638 + SX, c2_out[1]), (638 + SX, p_in[1][1]), p_in[1]], None, None)
    d.callout(470, 500 + DA, 3)
    # ================================================================== CQ engine: cip
    DC = LAY["DC"]
    d.region(312, 196 + DC, RE - 312, 138, "CQ engine", at="right", outer=True)
    d.block(326, 214 + DC + 8, 96, 96, "", fill=REG_FILL, stroke=REG_STROKE)
    d.text(374, 214 + DC + 8 + 4 + 7.5 * FS * 0.9, "cqcsr", size=7.5, weight="bold")
    fields = [("cie [1]", "cq_ie", 238), ("cqmf [8]", "cq_mf", 254), ("cmd_to [9]", "cq_cmd_to", 270),
              ("cmd_ill [10]", "cq_cmd_ill", 286), ("fence_w_ip [11]", "fence_w_ip", 302)]
    fields = [(a, b, c + DC + 8) for a, b, c in fields]
    for fld, net, yy in fields:
        d._t(418, yy + 2.2 * FS, fld, size=6, anchor="end")
    o4_in, o4_out = d.lgate(524, 242 + DC + 8, "or", n=4, pitch=16, h=72)
    with d.align():                           # the four error flags into the OR: names on one line (rule 6.9)
        for k, (fld, net, yy) in enumerate(fields[1:]):
            d.wire([(422, yy), (o4_in[k][0], yy)], net, None)
    a_in, a_out = d.lgate(580, 260 + DC + 8, "and", n=2, pitch=12, h=24)
    d.wire([(422, fields[0][2]), (568, fields[0][2]), (568, a_in[0][1]), a_in[0]], "cq_ie", None, seg=0, pos=0.5)
    d.wire([o4_out, a_in[1]], None, None)
    cip = srff_s(d, 628, a_out[1], note="clear wins", title="iommu_cip_en")
    d.wire([a_out, cip["s"]], None, None)
    d.junction(XB, YCQ)
    d.wire([(XB, YCQ), (612, YCQ), (612, cip["r"][1]), cip["r"]], "iommu_cip_clr_i", None, seg=0, pos=0.5)
    d.tap(308, YCQ, "[0]")
    d.callout(452, 236 + DC, 2)
    # ================================================================== FQ / PQ engines (neighbours)
    d.tag(520, YFQ - 13, 90, 26, "FQ engine", size=8)
    d.junction(XB, YFQ)
    d.wire([(XB, YFQ), (520, YFQ)], "iommu_fip_clr_i", None, pos=0.55)
    d.tap(308, YFQ, "[1]")
    d.tag(520, YPQ - 13, 90, 26, "PQ engine", size=8)
    d.junction(XB, YNC)
    d.line([(XB, YNC), (XB + 16, YNC)], arrow=None, sw=0.8)
    d.tap(XB + 8, YNC, "[2]")
    d._t(XB + 19, YNC + 2.2 * FS, "NC", size=6.5, anchor="start")
    # ================================================================== concatenation bar
    BX = 790
    BT, BB = LAY["BT"], LAY["BB"]
    d.vbar(BX, BT, 16, BB - BT, "", size=7, weight="normal")
    d._t(BX + 8 + 7 * FS * 0.35, LAY["YBL"], "iommu_ipsr_r", size=7, rotate=-90)
    d.wire([p_out, (BX, p_out[1])], "atd_ipsr_pmip", None, pos=0.52)
    d.wire([cip["q"], (BX, cip["q"][1])], "iommu_ipsr_cip", None, pos=0.445)
    with d.align():
        d.wire([(610, YFQ), (BX, YFQ)], "iommu_ipsr_fip", None)
        d.wire([(610, YPQ), (BX, YPQ)], "iommu_ipsr_pip", None)
    for yy, b in ((cip["q"][1], "0"), (YFQ, "1"), (p_out[1], "2"), (YPQ, "3")):
        d._t(BX + 3, yy + 2.2 * FS, b, size=6, anchor="start")
    # ---------------------------------------------------------------- to the MSI engine (Figure 15-3)
    # to the MSI engine, above the bar (no empty column to the right of the bar)
    d.tag(BX + 8 - 52, 24, 104, 40, "MSI engine\n(Figure 15-3)", size=7.5)
    d.wire([(BX + 8, BT), (BX + 8, 64)], "msi_intp_i", 4, width_at=14, pos=0.55)
    d.key_at(14, LAY["YNOTE"] - 10, 254, [
        (1, "ipsr write", "Bits [3:0] of a write to 0x054 clear the causes for the whole access."),
        (2, "CQ cause (cip)", "Set when cie = 1 and an error flag of cqcsr is 1; the clear wins."),
        (3, "Monitor cause (pmip)", "OR of the ACD and ATD counter-overflow bits."),
    ], cols=1, pt=7.5)
    d.save(path)


def engine(path):
    """Figure 15-3: the per-cause logic of the MSI engine, shown for cause 0 (CQ): edge detection, pending
    flag, ipsr bit, mask, OKAY decode, configuration-read marker, masked-pending bookkeeping and the
    selection terms. Its input msi_intp_i comes from Figure 15-1."""
    d = DK(800, 842 - GM)
    BX = 790
    m = d.mark()
    J1 = msi_engine(d, BX)
    d.align_flush()                           # named alignment groups are drawn before the move below
    # everything above is moved down by DYT: the mask-path registers (neighbours in the queue slice) sit in
    # a band above the MSI engine region instead of a column on its left (no empty strip under them)
    d.shift(m, DYT)
    mask_band(d)
    # msi_intp_i (iommu_ipsr_r of Figure 15-1) enters from below, up to the edge detector
    YT = RB_ + DYT + 66                       # top of the Interrupt causes tag
    d.tag(J1[0] - 52, YT, 104, 40, "Interrupt causes\n(Figure 15-1)", size=7.5)
    d.wire([(J1[0], YT), (J1[0], J1[1] + DYT)], "msi_intp_i", 4, arrow=None, width_at=10, pos=0.19)
    d.key([
        (1, "Pending flag", "A rising edge of the cause sets it; a falling edge or an OKAY response clears "
                            "it; set wins."),
        (2, "ipsr bit", "Set by an OKAY response while the flag is set; cleared by a falling edge, which "
                        "wins."),
        (3, "Mask", "Mask bit of the MSI table entry that icvec.civ selects, taken in GET_CQ_CFG."),
        (4, "OKAY response", "B_RESP, response valid, OKAY and the ID of the cause (7 for the CQ)."),
        (5, "Configuration-read marker", "Set in GET_CQ_CFG; cleared in IDLE and AW_REQ, clear wins."),
        (6, "Masked-pending bookkeeping", "Copy of the mask bit and the masked-pending bit, kept in "
                                          "AW_REQ."),
        (7, "Selection in IDLE", "The two terms by which the state machine chooses the cause."),
    ], side="bottom", cols=2, pt=7.5, balance="lines")
    d.save(path)


DYT = 70                                     # band above the MSI engine region (mask-path registers)
RB_ = 790 - GM                                # bottom of the MSI engine region (before the shift)
MUXX, MUXY = 848, 112                        # msi_mask mux (before the shift)


def mask_band(d):
    """icvec and msi_cfg_tbl (queue slice) above the MSI engine region, drawn after the shift: msi_cfg_tbl
    feeds the mux input from above-left, icvec.civ the mux select from above (dashed: a real index select,
    iommu_atd_msi.sv:665)."""
    my, sy = MUXY + DYT, 142 + DYT
    msk = d.csr(770, 40, 30, 36, "msi_cfg_tbl", "mask [0] \u00d716", access="RW")
    d.wire([msk["q"], (830, msk["q"][1]), (830, sy), (MUXX, sy)], "iommu_msi_mask", 16, width_at=10, pos=0.74,
           seg=1)
    icv = d.csr(890, 40, 30, 36, "icvec", "civ [3:0]", access="RW")
    XS = 950
    d.wire([icv["q"], (XS, icv["q"][1]), (XS, my - 36), (MUXX + 11, my - 36), (MUXX + 11, my + 5)], "iommu_icvec", 4,
           seg=2, pos=0.5, width_at=8, sel=True)
    d.tap(936, icv["q"][1], "[3:0]")


def msi_engine(d, BX):
    FS = Diagram.FS
    RX, RY, RR, RB = 814, 50, 1394, RB_
    d.region(RX, RY, RR - RX, RB - RY, "MSI engine, cause 0 (CQ)", at="center", outer=True)
    # ---------------------------------------------------------------- mask path (top left); the registers
    # icvec and msi_cfg_tbl are drawn by mask_band() after the shift
    d.mux(MUXX, MUXY, 22, 60, "", out="right")
    mm = d.dff(905, 124, 30, 36, en=True)
    d.wire([(MUXX + 22, 142), mm["d"]], None, None)
    op1 = d.op(mm["en"][0] - 42, 84, 84, 16, "== GET_CQ_CFG", size=6)
    d.wire([(mm["en"][0], op1.b), mm["en"]], None, None)
    d.callout(888, 206, 3)
    # ---------------------------------------------------------------- state machine
    SM = d.block(1000, 206, 150, 56, "MSI engine\nstate machine", size=7.5, weight="normal",
                 fill=REG_FILL, stroke=REG_STROKE)
    XM, YM = 962, 222
    # ---------------------------------------------------------------- OKAY response decode (top right)
    d.tag(1196, 2, 150, 32, "Table-walk port\nwrite response", size=7)
    a4_in, a4_out = d.lgate(1340, 140, "and", n=4, pitch=14, h=64)
    XB7, XBO, XBV = 1318, 1280, 1238
    BRESP = d.align("bresp", widths=None)     # the three write-response wires: names at one height
    with BRESP:
        d.wire([(XB7, 34), (XB7, 128)], "msi_bid_i", 4, width_at=8)
    o7 = d.op(XB7 - 14, 128, 28, 16, "== 7", size=6)
    d.wire([(XB7, 144), (XB7, a4_in[0][1]), a4_in[0]], None, None)
    with BRESP:
        d.wire([(XBO, 34), (XBO, 144)], "msi_bresp_i", 2, width_at=8)
    d.op(XBO - 24, 144, 48, 16, "== OKAY", size=6)
    d.wire([(XBO, 160), (XBO, a4_in[1][1]), a4_in[1]], None, None)
    with BRESP:
        d.wire([(XBV, 34), (XBV, a4_in[2][1]), a4_in[2]], "msi_bvalid_i", None, seg=0)
    opb = d.op(1160, a4_in[3][1] - 8, 56, 16, "== B_RESP", size=6)
    XT = 1020
    JT = (XT, a4_in[3][1])
    d.wire([(XT, SM.t), JT, (XT, 92), (op1.r, 92)], "msi_cs", 4, seg=1, pos=0.45, width_at=10)
    d.junction(*JT)
    d.wire([JT, (opb.l, JT[1])], None, None)
    d.wire([(opb.r, a4_in[3][1]), a4_in[3]], None, None)
    d.callout(1380, 124, 4)
    XO = 1376
    return bookkeeping(d, SM, XM, YM, mm, a4_out, XO)


def bookkeeping(d, SM, XM, YM, mm, a4_out, XO):
    FS = Diagram.FS
    XJ, RS4, RS1 = 1368, 1348, 1358          # cq_msi_flag riser, selection-term risers
    YOKC, YJ4, YOKA = 594 - GM, 612 - GM, 624 - GM          # okay to the clear term, cq_msi_flag, okay to the flag band
    YMID = 315                                # cq_msi_flag between the two selection gates
    YMQ = 418                                 # cq_msi_mask
    d.hops = [(1072, YMQ), (XJ, YOKC), (RS1, YMID)]
    # ---------------------------------------------------------------- msi_cs decode
    XS = 1016
    og = d.op(1026, 282, 84, 16, "== GET_CQ_CFG", size=6)
    oi = d.op(1026, 314, 56, 16, "== IDLE", size=6)
    oa = d.op(1026, 346, 66, 16, "== AW_REQ", size=6)
    d.wire([(XS, SM.b), (XS, oa.cy), (oa.l, oa.cy)], None, 4, seg=0, width_at=6)   # msi_cs (4 bits)
    for o in (og, oi):
        d.junction(XS, o.cy)
        d.wire([(XS, o.cy), (o.l, o.cy)], None, None, bus=True)
    # cq_cfg_ren: set in GET_CQ_CFG, cleared in IDLE or AW_REQ (clear wins)
    cr = srff_s(d, 1150, og.cy, note="clear wins")
    d.wire([(og.r, og.cy), cr["s"]], None, None)
    or_in, or_out = d.lgate(1112, cr["r"][1] - 12, "or", n=2, pitch=12, h=24)
    d.wire([or_out, cr["r"]], None, None)
    d.wire([(oi.r, oi.cy), (1093, oi.cy), (1093, or_in[0][1]), or_in[0]], None, None)
    JA = (1100, oa.cy)
    d.wire([(oa.r, oa.cy), JA, (JA[0], or_in[1][1]), or_in[1]], None, None)
    d.junction(*JA)
    JC = (1204, cr["q"][1])
    d.junction(*JC)
    ae_in, ae_out = d.lgate(1226, oa.cy - 18, "and", n=2, pitch=12, h=24)
    d.wire([JC, (JC[0], ae_in[0][1]), ae_in[0]], None, None)
    d.wire([JA, ae_in[1]], None, None)
    # NAND of the cfg_ren markers of causes 0, 1 and 2
    nd_in, nd_out = d.lgate(1272, cr["q"][1] - 30, "and", n=3, pitch=12, h=36, out_inv=True)
    d.wire([cr["q"], JC, nd_in[2]], None, None)
    d._t(1238, cr["q"][1] + 10, "cq_cfg_ren", size=6)
    d.wire([(1258, 264), (1258, nd_in[0][1]), nd_in[0]], None, None)
    d.wire([(1246, 264), (1246, nd_in[1][1]), nd_in[1]], None, None)
    d._t(1244, 261, "pm_cfg_ren", size=6.5, anchor="end")
    d._t(1260, 261, "fq_cfg_ren", size=6.5, anchor="start")
    # ---------------------------------------------------------------- selection terms into the state machine
    s4_in, s4_out = d.lgate(1312, nd_out[1] - 6, "and", n=2, pitch=12, h=24)
    d.wire([nd_out, s4_in[0]], None, None)
    s1_in, s1_out = d.lgate(1312, YMID + 9, "and", n=3, pitch=12, h=36, inv=(1,))
    d.wire([s4_out, (RS4, s4_out[1]), (RS4, 246), (SM.r, 246)], None, None)
    d.wire([s1_out, (RS1, s1_out[1]), (RS1, 222), (SM.r, 222)], None, None)
    # ---------------------------------------------------------------- en = AW_REQ && cq_cfg_ren
    YE, XE = 380, 1268
    mc = d.dff(990, YMQ - 18, 30, 36, en=True)
    d.wire([ae_out, (XE, ae_out[1]), (XE, YE), (mc["en"][0], YE), mc["en"]], None, None)
    JE = (1072, YE)
    d.junction(*JE)
    sa_in, sa_out = d.lgate(1084, 446, "and", n=2, pitch=10, h=20)
    d.wire([JE, (JE[0], sa_in[0][1]), sa_in[0]], None, None)
    pd = d.srff(1130, sa_out[1] - 52 * 0.27, h=52, note="clear wins")
    d.wire([sa_out, pd["s"]], None, None)
    ca_in, ca_out = d.lgate(1084, pd["r"][1] - 10, "and", n=2, pitch=10, h=20)
    d.wire([ca_out, pd["r"]], None, None)
    # msi_mask: JUDGE_MASK input of the state machine (inverted), cq_msi_mask D, set term
    d.wire([mm["q"], (XM, mm["q"][1]), (XM, sa_in[1][1]), sa_in[1]], "msi_mask", None, seg=1, pos=0.13)
    d.junction(XM, YM)
    d.wire([(XM, YM), (SM.l - 6, YM)], None, None)
    d.bubble(SM.l - 3, YM)
    d.junction(XM, mc["d"][1])
    d.wire([(XM, mc["d"][1]), mc["d"]], None, None)
    d.wire([mc["q"], (1284, YMQ), (1284, s1_in[1][1]), s1_in[1]], "cq_msi_mask", None, seg=0, pos=0.6)
    # cq_pending_en: to the first selection term and back into its clear term
    JQ = (pd["q"][0] + 14, pd["q"][1])
    YQ = pd["box"].b + 30
    d.wire([pd["q"], JQ, (1294, JQ[1]), (1294, s1_in[2][1]), s1_in[2]], "cq_pending_en", None, seg=1, pos=0.5)
    d.wire([JQ, (JQ[0], YQ), (ca_in[1][0] - 10, YQ), (ca_in[1][0] - 10, ca_in[1][1]), ca_in[1]], None, None)
    d.junction(*JQ)
    # ---------------------------------------------------------------- write response OKAY of ID 7 in B_RESP
    JO = (XO, YOKC)
    d.wire([a4_out, (XO, a4_out[1]), JO, (1040, YOKC), (1040, ca_in[0][1]), ca_in[0]], None, None)
    d.junction(*JO)
    d.callout(1128, 274, 5)
    d.callout(1046, 402, 6)
    d.callout(1326, 384, 7)
    return flag_band(d, XO, YOKA, YJ4, XJ, YMID, s4_in, s1_in)


def flag_band(d, XO, YOKA, YJ4, XJ, YMID, s4_in, s1_in):
    """msi_intp edge detect, cq_msi_flag and ipsr_hw2sw_cq (the original figure's lower band)."""
    DF = YOKA - 244
    BX = 790
    YI = 304 + DF
    J1 = (832, YI)
    d.junction(*J1)                          # msi_intp_i enters from below (engine())
    fl = d.dff(856, YI - 18, 30, 36, sub="msi_intp")
    d.wire([J1, fl["d"]], None, 4, width_at=8)   # the 4-bit register (iommu_atd_msi.sv:106, 487)
    YT, YBt = 262 + DF, 356 + DF
    r_in, r_out = d.lgate(952, YT - 6, "and", n=2, pitch=12, h=24, inv=(1,))
    f_in, f_out = d.lgate(952, YBt - 18, "and", n=2, pitch=12, h=24, inv=(1,))
    d.wire([J1, (J1[0], YT), r_in[0]], None, None)
    d.tap(842, YT, "[0]")
    d.junction(J1[0], YBt)
    d.wire([(J1[0], YBt), f_in[1]], None, None)
    d.tap(914, YBt, "[0]")
    J2 = (922, YI)
    d.wire([fl["q"], J2], None, None, arrow=None)
    d.tap(900, YI, "[0]")
    d.junction(*J2)
    d.wire([J2, (J2[0], r_in[1][1]), r_in[1]], None, None)
    d.wire([J2, (J2[0], f_in[0][1]), f_in[0]], None, None)
    d.text(988, r_out[1] - 5, "rise", size=6.5, style="italic")
    d.text(1000, f_out[1] + 4, "fall", size=6.5, style="italic")
    flag = srff_s(d, 1036, r_out[1], note="set wins")
    d.wire([r_out, flag["s"]], None, None)
    o_in, o_out = d.lgate(996, flag["r"][1] - 12, "or", n=2, pitch=12, h=24)
    d.wire([o_out, flag["r"]], None, None)
    J3 = (982, f_out[1])
    d.wire([f_out, J3], None, None, arrow=None)
    d.junction(*J3)
    d.wire([J3, (J3[0], o_in[0][1]), o_in[0]], None, None)
    J4 = (1080, flag["q"][1])
    a2_in, a2_out = d.lgate(1100, flag["q"][1] - 12, "and", n=2, pitch=12, h=24)
    d.wire([flag["q"], J4], None, None, arrow=None)
    d.junction(*J4)
    d.wire([J4, (J4[0], a2_in[1][1]), a2_in[1]], None, None)
    # cq_msi_flag up to the two selection terms
    JM = (1302, YMID)
    d.wire([J4, (J4[0], YJ4), (XJ, YJ4), (XJ, YMID), JM], "cq_msi_flag", None, seg=1, pos=0.3)
    d.junction(*JM)
    d.wire([JM, (JM[0], s4_in[1][1]), s4_in[1]], None, None)
    d.wire([JM, (JM[0], s1_in[0][1]), s1_in[0]], None, None)
    ips = srff_s(d, 1172, a2_out[1], note="clear wins", title="ipsr_hw2sw_cq")
    J5 = (1140, a2_out[1])
    d.wire([a2_out, ips["s"]], None, None)
    d.junction(*J5)
    d.wire([J5, (J5[0], 378 + DF), (989, 378 + DF), (989, o_in[1][1]), o_in[1]], None, None)
    d.wire([J3, (J3[0], 394 + DF), (1156, 394 + DF), (1156, ips["r"][1]), ips["r"]], None, None)
    d.callout(1010, 232 + DF, 1)
    d.callout(1250, 300 + DF, 2)
    # okay into the flag band
    d.wire([(XO, YOKA - 30), (XO, YOKA), (1089, YOKA), (1089, a2_in[0][1]), a2_in[0]], None, None)
    # APB read
    d.tag(1290, 802 - GM, 80, 30, "APB read", size=7.5)
    d.wire([ips["q"], (1330, ips["q"][1]), (1330, 802 - GM)], "ipsr_hw2sw_o[0]", None, seg=0, pos=0.5)
    return J1


if __name__ == "__main__":
    # argv[1]: the figure folder of the chapter (make_figures.py); the logic is drawn in two figures
    _dir = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(OUT, "ch13")
    if _dir.endswith(".svg"):
        _dir = os.path.dirname(_dir)
    os.makedirs(_dir, exist_ok=True)
    build(causes, os.path.join(_dir, "fig-13-02a-interrupt-causes.svg"))
    build(engine, os.path.join(_dir, "fig-13-02b-msi-pending-logic.svg"))

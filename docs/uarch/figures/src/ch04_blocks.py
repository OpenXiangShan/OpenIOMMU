"""Figure 4-2 (new): OpenIOMMU Block Diagram, controller-level overview (profile A-OV + H7).

One page that shows every major block of both halves (ACD, ATD), the top-level parts and every external
interface. Facts (OpenIOMMU RTL):
  iommu_wrap.sv          top level: APB decode (iommu_paddr_i[15:12]), u0_iommu_gen_id (test control
                         registers), u1_iommu_axi4_traffic (traffic generator), u2_axi_mon (AXI monitor),
                         source / bypass multiplexing (assigns), u3_iommu_acd, u4_iommu_tr_bypass (DTI-ATS
                         bypass responder), u5_iommu_atd; single clock iommu_clk, reset iommu_rstn
  rtl_acd/iommu_acd.sv   bus handler, translate unit, cfg_ctrl_wrap, tc_if (link interface), dbg, hpm_top
  rtl_atd/atd_wrap/iommu_atd.sv  APB register stage (always_ff on iommu_apb_*), atd_tc (ACD Link), atd_tr
                         (ATS Link), atd_tw (Table Walk with CDW, PTW, DDTC/PDTC/S1PTC/S2PTC, inv, HPM),
                         atd_sw (CQ, FQ, PQ, MSI engine, registers), atd_ds (table-walk port arbiter)
RAM markers only where an SRAM macro (lib_sram) is instantiated:
  Bus Handler        acd_idx_fifo FIFOTYPE=1 -> sram_acd_2p32x297 (W Data Buffer)
  Translate Unit     iommu_acd_mtlb_ram_wrap.sv -> sram_acd_16x*/sram_acd_1p (main TLB)
  Table Walk         iommu_atd_{ddtc,pdtc,s1ptc,s2ptc}_mtlb_ram_wrap.sv -> sram_acd_* (cache main TLBs)
  AXI Monitor        rtl_test/iommu_axi_mon.sv -> sram_acd_2p64x206, sram_acd_2p256x361
Every other storage of the design is flop based (FIFOTYPE 0 / atd_sync_fifo).
Internal connections are plain lines named by function (per-signal detail is in Figures 4-1, 4-3, 4-4);
the test control registers also select the source, override the request identity and hold the soft reset
(iommu_sf_rstn, ANDed into the resets of u3_iommu_acd, u4_iommu_tr_bypass and u5_iommu_atd);
the ACD-ATD link is drawn once with its two channels. Four crossings remain; they are unavoidable
(the ATD blocks with the outside form a K3,4 graph, crossing number 2) and are drawn with arc jumps.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from svgdiag_v2 import DiagramV2, Diagram, LINE   # noqa: E402
from svgdiag import TAG_FILL, TAG_STROKE, REGION_STROKE, CHIP_FILL, CHIP_TEXT, CHIP_SIZE   # noqa: E402
from xml.sax.saxutils import escape   # noqa: E402
from keypanel import KeyMixin, build   # noqa: E402

ACD = ("#fff5eb", "#d79b00")      # identity colours of Figure 4-1
ATD = ("#f6f1f9", "#9673a6")
TEST = ("#fafafa", "#000000")
DEC = ("#eef4fd", "#6c8ebf")
RSP = ("#e6f6f7", "#0e8088")
WL = 7                             # wire-name size


class D(KeyMixin, DiagramV2):
    """KeyMixin (no key panel): drawn by keypanel.build(), every text prints at 7 pt or more (rule 6.7.3)."""

    def k(self, size):
        """Factor by which a text of kit size `size` is enlarged to print at 7 pt (1 if it already does)."""
        return self.text_k(size)

    def ram_marker(self, x, y, size=6):
        # the marker box grows with its text
        return super().ram_marker(x, y, size=size * self.k(size))

    def blk(self, x, y, w, h, name, sub=(), fill="#ffffff", stroke=LINE, dash=None, ram=False, size=8,
            subsize=7):
        """Block: bold name lines, then normal-weight sub lines, centred; optional RAM marker at the
        top-right corner inside."""
        F = Diagram.FS
        nl = name.split("\n")
        val = "<br>".join(f"<b>{escape(l)}</b>" for l in nl)
        if sub:
            val += "<br>" + "<br>".join(f'<font style="font-size:{subsize}px">{escape(l)}</font>' for l in sub)
        self._cell(x, y, w, h, val, self._box_style(fill, stroke, 0.9, 0, dash, h) + f"fontSize={size};")
        self._mute += 1
        self.rect(x, y, w, h, fill=fill, stroke=stroke, sw=0.9, dash=dash)
        lh, sh = size * F * 1.2, subsize * F * 1.2
        mw = 3 * 6 * self.k(6) * F * 0.62 + 6   # width of the RAM marker
        cx = x + w / 2 - ((mw + 4) / 2 if ram else 0)
        tot = len(nl) * lh + len(sub) * sh
        yy = y + h / 2 - tot / 2 + size * F * 0.95
        for l in nl:
            self._t(cx, yy, l, size=size, weight="bold")
            yy += lh
        yy += (subsize - size) * F * 0.95 + (sh - lh) * 0
        for l in sub:
            self._t(cx, yy, l, size=subsize)
            yy += sh
        self._mute -= 1
        if ram:
            self.ram_marker(x + w - mw - 3, y + 3)

    def dregion(self, x, y, w, h, name, fill, stroke=None, dash="6 4"):
        """Nested region (black outline, label at the top edge) with a dashed outline: test only."""
        return self.region(x, y, w, h, name, at="left", fill=fill, dash=dash)

    def con(self, pts, name=None, seg=None, pos=None, arrow=None, width=None, bus=False):
        """Internal connection named by function: plain 1 px line (no per-signal detail)."""
        self.wire(pts, name, width, arrow=arrow, seg=seg, pos=pos, bus=bus, width_at=12)

    def hlab(self, x0, x1, y, text):
        """Label above a horizontal line, centred between x0 and x1."""
        self._t((x0 + x1) / 2, y - 2.5, text, size=WL)

    def vlab(self, x, y0, y1, text):
        """Label left of a vertical line, reading bottom to top, centred between y0 and y1."""
        self._t(x - 2.5, (y0 + y1) / 2, text, size=WL, rotate=-90)


def blocks(path):
    d = D(1160, 650)
    F = Diagram.FS
    # ================================================================== frame and regions
    YR0, YR1 = 196, 544                     # top and bottom of the ACD / ATD regions
    d.region(200, 100, 950, 456, "OpenIOMMU", at="left", outer=True)
    d.region(340, YR0, 300, YR1 - YR0, "ACD", at="left", fill=ACD[0])
    d.region(704, YR0, 436, YR1 - YR0, "ATD", at="left", fill=ATD[0])
    # ================================================================== neighbours (tags, shadow)
    d.tag(100, 452, 64, 30, "Devices", size=8)
    d.tag(418, 44, 116, 26, "Software", size=8)
    d.tag(600, 44, 116, 26, "Clock and reset", size=8)
    d.tag(964, 44, 160, 26, "PCIe root complex", size=8)
    d.tag(170, 598, 980, 28, "Memory interconnect", size=8.5)
    # ================================================================== top-level parts
    d.dregion(210, 128, 122, 170, "Test logic", TEST[0], stroke=TEST[1])
    d.blk(220, 156, 104, 40, "Test Control\nRegisters")
    d.blk(220, 202, 104, 40, "Traffic\nGenerator")
    d.blk(220, 248, 104, 42, "AXI Monitor", ram=True)
    d.blk(418, 112, 116, 36, "APB Decoder", fill=DEC[0], stroke=DEC[1])
    d.mux(220, 412, 40, 110, "SOURCE / BYPASS", out="right", size=7)
    d.blk(964, 112, 160, 44, "ATS Bypass\nResponder", fill=RSP[0], stroke=RSP[1])
    # ================================================================== external interfaces (hollow arrows)
    # small hollow arrows; the interface name and its sizes are written beside the arrow, not inside
    T, HD = 20, 9                              # arrow thickness and head length

    def names(x, y, lines, anchor):
        lh = 6.5 * d.k(6.5) * F * 1.25
        for i, ln in enumerate(lines):
            d._t(x, y + i * lh, ln, size=6.5, anchor=anchor, weight="bold" if i == 0 else "normal")

    d.hollow_arrow(164, 467 - T / 2, 56, T, "right", [], head=HD)
    names(194, 414, ["Device port", "AXI4 + ACE-Lite slave", "data 256, address 40"], "end")
    d.hollow_arrow(476 - T / 2, 70, T, 42, "down", [], head=HD)
    names(470 - T / 2, 88, ["APB register port"], "end")
    d._t(482 + T / 2, 88, "address 32, data 32", size=6.5, anchor="start")
    d.hollow_arrow(658 - T / 2, 70, T, 30, "down", [], head=HD)
    names(652 - T / 2, 88, ["Clock, reset"], "end")
    d._t(664 + T / 2, 88, "1, 1", size=6.5, anchor="start")
    d.hollow_arrow(1004 - T / 2, 70, T, 42, "up", [], head=HD)
    d.hollow_arrow(1084 - T / 2, 70, T, 42, "down", [], head=HD)
    # one line each (two lines would touch the OpenIOMMU outline at 7 pt): name outside, width inside
    names(998 - T / 2, 88, ["DTI-ATS out"], "end")
    d._t(1010 + T / 2, 88, "64", size=6.5, anchor="start")
    names(1090 + T / 2, 88, ["DTI-ATS in"], "start")
    d._t(1078 - T / 2, 88, "64", size=6.5, anchor="end")
    d.hollow_arrow(240 - T / 2, 522, T, 76, "down", [], head=HD)
    names(234 - T / 2, 570, ["Memory port", "AXI4 + ACE-Lite"], "end")
    d._t(246 + T / 2, 570, "data 256, address 40", size=6.5, anchor="start")
    # ================================================================== ACD blocks
    CL, CR, BW, BH_ = 366, 536, 96, 48
    R1, R2, R3 = 228, 320, 438
    d.blk(CL, R1, BW, BH_, "Configuration\nand Control (C)")
    d.blk(CR, R1, BW, BH_, "Link\nInterface (D)")
    d.blk(CL, R2, BW, BH_, "Performance\nMonitor (F)")
    d.blk(CR, R2, BW, BH_, "Debug\nTranslation (E)")
    d.blk(CL, R3, BW, BH_, "Bus\nHandler (A)", ram=True)
    d.blk(CR, R3, BW, BH_, "Translate\nUnit (B)", ram=True)
    L1, R1x = CL + BW, CR                     # right edge of the left column, left edge of the right one
    d.con([(260, 467), (CL, 467)], "transactions", pos=0.45)
    d.con([(L1, 474), (CR, 474)], "translations")
    d.con([(CL + 48, R3), (CL + 48, R2 + BH_)], "events", pos=0.5)
    d.con([(CL + 48, R2), (CL + 48, R1 + BH_)], "counters", pos=0.5)
    d.con([(CL, R3 + 10), (352, R3 + 10), (352, R1 + 36), (CL, R1 + 36)], "outstanding lists", seg=1)
    d.con([(CR + 48, R3), (CR + 48, R2 + BH_)], "debug", pos=0.5)
    d.con([(CR + 48, R2), (CR + 48, R1 + BH_)], "debug", pos=0.5)
    d.con([(L1, R1 + 14), (CR, R1 + 14)], "messages")
    XA, XB = L1 + 22, L1 + 50
    d.con([(CR, R3 + 4), (XB, R3 + 4), (XB, R1 + 38), (L1, R1 + 38)], "walks, faults", seg=1)
    d.con([(CR, R3 + 14), (XA, R3 + 14), (XA, R2 + 24), (L1, R2 + 24)], "events", seg=1)
    # ================================================================== ACD-ATD link (two channels)
    GL = 712
    with d.align():
        d.wire([(CR + BW, R1 + 12), (GL, R1 + 12)], "C2T", 64, arrow="end", bus=True, pos=0.2, width_at=26)
        d.wire([(GL, R1 + 36), (CR + BW, R1 + 36)], "T2C", 64, arrow="end", bus=True, pos=0.22, width_at=20)
    # ================================================================== ATD blocks
    G = (GL, R1, 92, BH_)
    AP = (868, R1, 92, 40)
    TW = (868, 322, 124, 96)
    SI = (868, 448, 124, 76)
    AL = (1040, R1, 94, BH_)
    KA = (1040, 474, 94, 52)
    d.blk(*G, "ACD Link (G)")
    d.blk(*AP, "APB Front\nEnd")
    d.blk(*TW, "Table Walk (H)", sub=["CDW, PTW", "DDTC, PDTC", "S1PTC, S2PTC", "Invalidation Engine", "HPM"],
          ram=True)
    d.blk(*SI, "Software\nInterface (I)", sub=["queue slice, CQ, FQ,", "PQ, MSI engine"])
    d.blk(*AL, "ATS Link (J)")
    d.blk(*KA, "Table-Walk Port\nArbiter (K)")
    d.hollow_arrow(1087 - T / 2, KA[1] + KA[3], T, 598 - KA[1] - KA[3], "down", [], head=HD)
    # two lines (three would fill the room between the OpenIOMMU outline and the memory bar at 7 pt)
    names(1081 - T / 2, 572, ["Table-walk port", "ACE5-Lite with DVM snoop, data 256, address 56"], "end")
    # ATD connections
    d.con([(GL + 92, R1 + 20), (868, R1 + 20)], "registers")
    d.con([(912, R1 + 40), (912, 322)], "registers", pos=0.5)
    YGH, YAI, YGI = 372, 460, 486
    d.hop_line([(GL + 60, R1 + BH_), (GL + 60, YGH), (868, YGH)], hops=[(842, YGH)])
    d.vlab(GL + 60, R1 + BH_, YGH, "walks")
    d.con([(GL + 30, R1 + BH_), (GL + 30, YGI), (868, YGI)], "records, commands", seg=0)
    d.con([(880, R1 + 40), (880, 290), (842, 290), (842, YAI), (868, YAI)], None)
    d.vlab(842, YGH + 6, YAI, "registers")
    # ATS Link and arbiter
    d.con([(992, 344), (1064, 344), (1064, R1 + BH_)], "ATS", seg=1)
    YIJ = 446
    d.hop_line([(992, 470), (1004, 470), (1004, YIJ), (1110, YIJ), (1110, R1 + BH_)], hops=[(1028, YIJ)])
    d.vlab(1110, R1 + BH_, YIJ, "ATS commands")
    d.hop_line([(992, 410), (1028, 410), (1028, 488), (1040, 488)])
    d.vlab(1028, YIJ + 4, 488, "accesses")
    d.con([(992, 512), (1040, 512)], "accesses")
    # H <-> I: commands from the CQ to the invalidation engine; fault records, page requests and A-bit
    # updates from the walkers to the FQ, the PQ and the MSI engine
    d.con([(880, TW[1] + TW[3]), (880, SI[1])], None)
    d._t(884, SI[1] - 9, "commands, records", size=WL, anchor="start")
    # responder
    d.con([(1088, R1), (1088, 156)], "DTI-ATS", pos=0.5)
    # ================================================================== top-level connections
    d.con([(418, 140), (332, 140)], "test pages")
    d.con([(240, 298), (240, 412)], None)
    d._t(240 - 2.5 - WL * F * 1.25, 355, "traffic, bypass, source,", size=WL, rotate=-90)
    d._t(240 - 2.5, 355, "identity, taps", size=WL, rotate=-90)
    XR = 912
    d.hop_line([(534, 124), (XR - 30, 124), (XR - 30, R1)])
    d.hlab(560, 840, 124, "register page")
    d.hop_line([(332, 164), (944, 164), (944, 140), (964, 140)], hops=[(XR - 30, 164)])
    d.hlab(560, 840, 164, "bypass enable")
    # soft reset of the ACD, the ATD and the ATS Bypass Responder (ANDed with the reset input)
    d.hop_line([(332, 186), (956, 186), (956, 150), (964, 150)], hops=[(XR - 30, 186)])
    d.hlab(560, 840, 186, "soft reset")
    for xs in (400, 760):
        d.con([(xs, 186), (xs, YR0)], None)
        d.junction(xs, 186)
    # ================================================================== legend
    LX, LY = 10, 44
    d.rect(LX, LY, 18, 11, fill=ACD[0], stroke=LINE, sw=1.25)
    d._t(LX + 30, LY + 9, "ACD", size=7, anchor="start")
    d.rect(LX, LY + 18, 18, 11, fill=ATD[0], stroke=LINE, sw=1.25)
    d._t(LX + 30, LY + 27, "ATD", size=7, anchor="start")
    d.rect(LX, LY + 36, 18, 11, fill=TEST[0], stroke=LINE, sw=1.25, dash="4 2")
    d._t(LX + 30, LY + 45, "test only", size=7, anchor="start")
    d.ram_marker(LX - 1, LY + 54)
    d._t(LX + 30, LY + 63, "holds SRAM", size=7, anchor="start")
    d.save(path)


if __name__ == "__main__":
    _out = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(HERE, "..", "ch04", "fig-04-04-blocks.svg")
    os.makedirs(os.path.dirname(_out), exist_ok=True)
    build(blocks, _out, landscape=True)

"""Chapter 14, 15 and 17 figures: ATS link, table-walk port and top-level wrapper."""
import os
from svgdiag import Diagram, SHADE_FILL
from svgdiag_v2 import DiagramV2
from keypanel import KeyMixin, build
from keyfit import KeyFit

HERE = os.path.dirname(os.path.abspath(__file__))
EXT = dict(fill=SHADE_FILL, dash="4,2", size=8)
PORT = dict(fill="#e6f6f7", stroke="#0e8088")      # protocol bar at the edge of a block (pale teal)      # protocol bar at the edge of a block


class D(DiagramV2):
    """Buses (more than one bit) are drawn 2 px, control wires 1 px. hops: (x, y) points where a
    horizontal segment jumps over a vertical wire (arc), as in p2_integration.py."""
    hops = ()

    def wire(self, pts, name=None, width=None, *a, **k):
        k.setdefault("bus", width is not None and (isinstance(width, str) or width > 1))
        return super().wire(pts, name, width, *a, **k)

    def line(self, pts, arrow="end", color="#000000", sw=0.8, dash=None, jump=True):
        def on(a, b, h):
            return (abs(a[1] - h[1]) < 0.1 and abs(b[1] - h[1]) < 0.1 and min(a[0], b[0]) < h[0] < max(a[0], b[0]))
        hs = [h for h in self.hops if any(on(a, b, h) for a, b in zip(pts[:-1], pts[1:]))]
        if not hs:
            return super().line(pts, arrow, color, sw, dash, jump)
        if not self._mute:
            self._edge(pts, arrow, color, sw, dash, jump=jump)
        out = f"M{pts[0][0]:.1f},{pts[0][1]:.1f}"
        for a, b in zip(pts[:-1], pts[1:]):
            for h in sorted([h for h in hs if on(a, b, h)], key=lambda h: h[0], reverse=b[0] < a[0]):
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
    """D with the key panel (call-outs explained inside the figure, rule 6.7)."""


def _labeller(d):
    """Helpers that place a wire name so that its label box starts at a given x."""
    def tw(name, num):
        k = d.k() if hasattr(d, "k") else 1.0       # text enlarged to print at 7 pt (keyfit.py)
        return len(name or "") * 7 * k * Diagram.FS * 0.52 + ((len(str(num)) * 5.0 * Diagram.FS + 3) if num else 0) + 3

    def hw(p, name, w, num, x0, seg=0, **k):
        (ax, _), (bx, _) = p[seg], p[seg + 1]
        d.wire(p, name, w, num=num, seg=seg, pos=(x0 + tw(name, num) / 2 - ax) / (bx - ax), **k)
    return hw


def ats_link(path):
    SX = 60                                   # extra width of the right part (the page width is free)
    d = DK(966 + SX, 516 + 34)
    hw = _labeller(d)
    XB, TR, XL = 850 + SX, 864 + SX, 662 + SX               # right bracket, right tags, start of right-hand labels
    DY = 34                                   # extra height of the Sender (names at 7 pt)
    d.block(42, 6, 612 + SX, 500 + DY, "")
    d._frames.append((42, 6, 612 + SX, 500 + DY, "ATS Link frame"))
    d.vbar(18, 12, 24, 484 + DY, "ATS port (to the ATS Bypass Responder)", size=8, **PORT)

    def rtag(y0, y1, t):
        d.tag(TR, y0, 120, y1 - y0, t, size=8)
        d.bracket(XB, y0 + 3, y1 - 3, opens="left", stub=14)

    # ---------------------------------------------------------------- receiver
    d.region(140, 14, 502 + SX, 138, "Receiver", at="left")
    d.block(150, 40, 100, 80, "R2T FSM (6 states):\nmessage decode,\nconnected flag,\ntoken count,\nbeat assembly",
            size=7.5, weight="normal")
    # beat registers (filled over several beats) and the record registers ats_req_wdata 192 / pri_req_wdata
    # 128 (written in the cycle after the last beat, iommu_atd_r2t.sv:267-309); the cycle line runs through
    # the right part of the box, clear of its text
    d.store(290, 36, 132, 86, "Beat registers", sub="TRANS_REQ 2 \u00d7 64,\nPAGE_REQ 64;\nrecord registers\n192, 128\n(flops)",
            size=7.5)
    d.wire([(250, 83), (290, 83)], None, 64, width_at=16)
    hw([(42, 92), (150, 92)], "atd_r2t_r*", 64, 1, 67, width_at=102)
    rtag(38, 127, "CDW (Table Walk):\nATS Request FIFO,\nPage Request FIFO")
    with d.align(start=XL):
        d.wire([(422, 48), (XB, 48)], "ats_req_wen/wdata", 192, num=2)
        d.wire([(XB, 71), (422, 71)], "ats_req_full", None)
        d.wire([(422, 94), (XB, 94)], "pri_req_wen/wdata", 128, num=3)
        d.wire([(XB, 117), (422, 117)], "pri_req_full", None)
    rtag(130, 150, "CQ Engine")
    # ats_sync_ack is a registered pulse (atd_r2t_sync_ack, iommu_atd_r2t.sv:327-334): flop on the cut
    hw([(250, 104), (268, 104), (268, 144), (XB, 144)], "ats_sync_ack (cq_atc_fence_ready)", None, 7, 440, seg=2)
    # ---------------------------------------------------------------- sender
    # The lower part of the Sender (from the T2R FSM down) is drawn in its own coordinates and moved down by
    # DY, so that the names of the receiver-to-sender wires fit above the T2R FSM at 7 pt.
    d.region(140, 160, 502 + SX, 338 + DY, "Sender", at="right")
    d.store(430, 184, 96, 42, "SYNC_REQ,\nPAGE_ACK flags\n(flops)", size=7)
    d.wire([(430, 205), (240, 205), (240, 283 + DY)], "ats_sync_req_valid/page_ack_valid", None, seg=0)
    # ---------------------------------------------------------------- receiver to sender (registered flags)
    RY = 134                                  # their registers, on one horizontal cut
    # labels below the Sender top border (y 160), clear of the region borders
    with d.align():
        d.wire([(162, 120), (162, 283 + DY)], "atd_r2t_connected", 1, num=9)
        d.wire([(186, 120), (186, 283 + DY)], "atd_r2t_tok_trans_req", 8, num=9)
        d.wire([(210, 120), (210, 283 + DY)], "ats_inv_ack/page_respack", None, num=9)
    hw([(236, 120), (236, 172), (452, 172), (452, 184)], "pri_req_wen (ats_page_ack)", None, 3, 262, seg=1)
    # atd_r2t_connected (connection state) and atd_r2t_tok_trans_req (token count) are held registers
    # (iommu_atd_r2t.sv:123-145): no flop. ats_inv_ack/page_respack and pri_req_wen are one-cycle pulses
    # (iommu_atd_r2t.sv:284-291, 315-345): flop, one short line through both.
    for x in (210, 236, 268):
        d.flop(x, RY, horizontal_wire=False)
    d.cycle_cut(RY, 210, 268, vertical=False, ext=12)
    rtag(189, 209, "CQ Engine")
    hw([(XB, 199), (526, 199)], "cq_atd_fence_valid (ats_sync_req)", None, 7, 718)
    d.cycle_cut(406, 36, 122, ext=14)          # receiver: record registers (ats_/pri_req_wen/wdata are flops)
    m = d.mark()
    d.block(150, 283, 96, 187, "T2R FSM\n(11 states):\nfixed priority\nINV_REQ >\nTRANS_FAULT >\nTRANS_RESP >\n"
            "PAGE_RESP >\nSYNC_REQ >\nPAGE_ACK;\nCONDIS_ACK;\nINV_REQ read\nregister 1 \u00d7 128",
            size=7, weight="normal")
    F = 363
    d.store(F, 276, 96, 42, "TRANS_RESP FIFO\n16 \u00d7 114", sub="(flops)", size=7)
    d.store(F, 326, 96, 42, "TRANS_FAULT FIFO\n8 \u00d7 16", sub="(flops)", size=7)
    d.store(F, 376, 96, 42, "INV_REQ FIFO\n8 \u00d7 128", sub="(flops)", size=7)
    d.store(F, 426, 96, 64, "PAGE_RESP FIFO\n8 \u00d7 80", sub="(flops)", size=7)
    with d.align():
        for y, n, w in [(297, "ats_resp_dout", 114), (347, "ats_fault_dout", 16), (397, "ats_inv_dout", 128),
                        (458, "pri_resp_dout", 80)]:
            d.wire([(F, y), (246, y)], n, w)
    # no flop on ats_inv_dout: the INV_REQ read register is loaded in T2R_INV_RD and held while the
    # T2R state machine sends the message beats (iommu_atd_t2r.sv:301-312)
    hw([(150, 380), (42, 380)], "atd_t2r_t*", 64, 8, 67, width_at=6)
    # ---------------------------------------------------------------- right neighbours of the sender
    RX = 472                                  # input registers of the INV_REQ and PAGE_RESP FIFOs
    rtag(276, 367, "PTW (Table Walk)")
    RS = d.align("rs", start=XL)              # right-hand wires of the sender: names from XL, one width column
    with RS:
        d.wire([(XB, 285), (F + 96, 285)], "ats_resp_wen/wdata", 114, num=5)
        d.wire([(F + 96, 308), (XB, 308)], "ats_resp_full", None)
        d.wire([(XB, 335), (F + 96, 335)], "ats_fault_valid/record", 16, num=5)
        d.wire([(F + 96, 358), (XB, 358)], "ats_fault_ready", None)
    rtag(374, 417, "CQ Engine")
    rtag(449, 492, "CDW (Table Walk)")
    # full flags: cq_ats_fifo_full = INV_REQ full | PAGE_RESP full (iommu_atd_t2r.sv:218);
    # pri_resp_full_o = PAGE_RESP full | CQ command write (iommu_atd_t2r.sv:250)
    GX = 614 + SX
    g1_in, g1_out = d.lgate(GX, 372, "or", n=2, w=22, h=24)
    g2_in, g2_out = d.lgate(GX, 468, "or", n=2, w=22, h=24)
    hw([(F + 96, g1_in[0][1]), g1_in[0]], "ats_inv_full", None, None, 490)
    with RS:
        d.wire([g1_out, (XB, g1_out[1])], "cq_ats_fifo_full", None)
    hw([(F + 96, g2_in[1][1]), g2_in[1]], "pri_resp_full", None, None, 490)
    with RS:
        d.wire([g2_out, (XB, g2_out[1])], "pri_resp_full_o", None)
    JX, WX = 596, 626                         # PAGE_RESP-full branch, CQ write-enable tap
    d.hops = [(JX, 408), (JX, 461), (WX, 461)]
    d.wire([(JX, g2_in[1][1]), (JX, g1_in[1][1]), g1_in[1]], None, None, arrow="end")
    d.junction(JX, g2_in[1][1])
    d.wire([(WX, 408), (WX, g2_in[0][1]), g2_in[0]], None, None)
    d.tap(WX, 408, "wen")
    # CQ commands: ATS.INVAL to the INV_REQ input register; ATS.PRGR (reformatted 128 to 80 bits) and the
    # CDW page response share the PAGE_RESP input register through a 2:1 select, CQ first
    # (iommu_atd_t2r.sv:224-248)
    with RS:
        d.wire([(XB, 408), (RX + 24, 408)], "cq_acd_fifo_wen/din", 128, num=4)
    MX = 514
    d.mux(MX, 433, 16, 36, "", out="left", inputs=[(441, "1"), (461, "0")])
    d.line([(562, 408), (562, 441), (MX + 16, 441)], sw=1.6)
    d.junction(562, 408)
    d.wire([(522, 408), (522, 437)], None, None, sel=True)
    d.junction(522, 408)
    d.label(525, 427, "PRGR", size=6.5, anchor="start")
    d.line([(MX, 451), (RX + 24, 451)], sw=1.6)
    d.regcol(RX, 394, 24, 76, 2)
    d.line([(RX, 408), (F + 96, 408)], sw=1.6)
    d.line([(RX, 451), (F + 96, 451)], sw=1.6)
    with RS:
        d.wire([(XB, 461), (MX + 16, 461)], "pri_resp_wen/wdata", 80, num=6)
    d.align_flush()                           # drawn before the lower part is moved down
    # ---------------------------------------------------------------- clock-cycle boundaries
    # single-cycle division only: no line through the four sender FIFOs (read by the T2R state machine in
    # priority order, ats_inv_ren = T2R_INV_RD, iommu_atd_t2r.sv:301) or the SYNC_REQ / PAGE_ACK flags
    # (held until sent, iommu_atd_t2r.sv:275-294)
    d.cycle_cut(RX + 12, 402, 462, ext=12)    # sender: INV_REQ and PAGE_RESP input registers
    d.shift(m, DY)
    d.key([
        (1, "Inbound channel", "DTI-ATS messages from the root complex."),
        (2, "Translation requests", "Each TRANS_REQ as one 192-bit record, to the CDW."),
        (3, "Page requests", "Each PAGE_REQ as one 128-bit record, to the CDW; also sets the PAGE_ACK flag."),
        (4, "ATS commands", "Command writes of the CQ engine, and the full indication back."),
        (5, "Translation results", "Translation responses and faults of the PTW."),
        (6, "Page responses", "Page responses of the CDW."),
        (7, "Synchronisation", "Fence request of the CQ engine (sets SYNC_REQ) and the "
                               "\u201cATC fence done\u201d back."),
        (8, "Outbound channel", "DTI-ATS messages to the root complex."),
        (9, "Receiver to sender", "Connected flag, translation token count, INV_ACK and PAGE_RESPACK."),
    ], side="bottom", cols=3, pt=7.5, balance="lines")
    d.save(path)


def table_walk_port(path):
    d = DK(500, 512)
    X0, XA = 94, 180          # wire start (bracket) and arbiter left edge
    XR = 322                  # register slice column (its middle is the top-buffer cut of the R and B buffers)
    XB = 236                  # R and B buffers
    XP = 470                  # port bar
    d.block(88, 4, XP - 88, 504, "")          # frame of the Table-Walk Port Arbiter

    idx = []

    def inputs(ys, names, widths, num):
        with d.align():                       # aligned group (rule 6.9)
            for k, (y, n, w) in enumerate(zip(ys, names, widths)):
                d.wire([(X0, y), (XA, y)], n, w, num=num)
                idx.append((XA + 4, y + 3, str(k)))
        d.bracket(X0, ys[0] - 6, ys[-1] + 6, opens="right", stub=14)

    def outputs(ys, names, widths, num):
        with d.align():                       # aligned group (rule 6.9)
            for y, n, w in zip(ys, names, widths):
                d.wire([(XA, y), (X0, y)], n, w, num=num)
        d.bracket(X0, ys[0] - 6, ys[-1] + 6, opens="right", stub=14)

    def tag(ys, t):
        h = 34 if "\n" in t else 22
        d.tag(4, (ys[0] + ys[-1]) / 2 - h / 2, 76, h, t, size=8)

    def slice_(y, name):
        d.regcol(XR, y - 13, 24, 26, 1)
        d.label(XR + 20, y - 18, name, size=7, anchor="start")

    def mux(ys):
        d.mux(XA, ys[0] - 10, 24, ys[-1] - ys[0] + 20, "", out="right")

    # AR: 3-input arbiter, priority 0 (CQ) > 1 (PTW) > 2 (CDW) inside a round
    ar = [24, 44, 64]
    tag(ar, "CQ, PTW, CDW")
    inputs(ar, ["cq_ar*", "ptw_ar*", "cdw_ar*"], [56, 56, 56], 1)
    mux(ar)
    slice_(44, "AR slice 1 \u00d7 78 (flops)")
    d.wire([(XA + 24, 44), (XR, 44)], "buffer_wen/din", 78)
    d.wire([(XR + 24, 44), (XP, 44)], "atd_ace5_ar*", 56, num=3)
    # R: router to the three readers by rid[5:4]
    rr = [104, 124, 144]
    tag(rr, "CQ, PTW, CDW")
    outputs(rr, ["cq_r*", "ptw_r*", "cdw_r*"], [256, 256, 256], 4)
    mux(rr)
    d.store(XB, 102, 108, 44, "R router buffers", sub="8 \u00d7 265 + 8 \u00d7 266\n(flops)", size=7.5)
    d.wire([(XB, 124), (XA + 24, 124)], None, 256)
    d.wire([(XP, 124), (XB + 108, 124)], "atd_ace5_r*", 256, num=4)
    # AW: 4-input arbiter, priority 0 (PTW) > 1 (MSI) > 2 (FQ) > 3 (PQ) inside a round
    aw = [186, 206, 226, 246]
    tag(aw, "PTW, MSI,\nFQ, PQ")
    inputs(aw, ["ptw_aw*", "msi_aw*", "fq_aw*", "pq_aw*"], [56] * 4, 2)
    mux(aw)
    slice_(216, "AW slice 1 \u00d7 83 (flops)")
    d.wire([(XA + 24, 216), (XR, 216)], "buffer_wen/din", 83)
    d.wire([(XR + 24, 216), (XP, 216)], "atd_ace5_aw*", 56, num=3)
    # W: separate 4-input arbiter on wvalid
    ww = [290, 310, 330, 350]
    tag(ww, "PTW, MSI,\nFQ, PQ")
    inputs(ww, ["ptw_w*", "msi_w*", "fq_w*", "pq_w*"], [256] * 4, 2)
    mux(ww)
    slice_(320, "W slice 1 \u00d7 293 (flops)")
    d.wire([(XA + 24, 320), (XR, 320)], "buffer_wen/din", 293)
    d.wire([(XR + 24, 320), (XP, 320)], "atd_ace5_w*", 256, num=3)
    # B: router to the four writers by bid[5:4]
    bb = [390, 410, 430, 450]
    tag(bb, "PTW, MSI,\nFQ, PQ")
    outputs(bb, ["ptw_b*", "msi_b*", "fq_b*", "pq_b*"], [4] * 4, 5)
    mux(bb)
    d.store(XB, 398, 108, 44, "B router buffers", sub="8 \u00d7 8 + 8 \u00d7 10\n(flops)", size=7.5)
    d.wire([(XB, 420), (XA + 24, 420)], None, 4)
    d.wire([(XP, 420), (XB + 108, 420)], "atd_ace5_b*", 6, num=5)
    # DVM snoop channels pass straight through
    tag([478, 498], "CQ")
    with d.align(start=X0 + 30):
        d.wire([(XP, 478), (X0, 478)], "atd_ace5_ac* = cq_ac*", 52, num=6)
        d.wire([(X0, 498), (XP, 498)], "cq_cr* = atd_ace5_cr*", 5, num=6)
    d.bracket(X0, 472, 504, opens="right", stub=14)
    for x, y, t in idx:
        d.label(x, y, t, size=7, weight="bold", anchor="start")
    # clock-cycle boundaries: through the AR, AW and W register slices only. The R and B router buffers are
    # queue entries (a response waits a variable time, atd_rou_ad.v): no line through them (rule 8a.4a),
    # so the slice line is split where it would cross the R buffers
    d.cycle_cut(XR + 12, 31, 57)
    d.cycle_cut(XR + 12, 203, 333)
    d.vbar(XP, 8, 24, 496, "Table-walk port (atd_ace5_* = iommu_ds_*)", size=8, **PORT)
    d.key([
        (1, "Read requests", "From the CQ, the PTW and the CDW to the AR arbiter, on inputs 0, 1 and 2."),
        (2, "Write requests and data", "From the PTW and the MSI, FQ and PQ engines to the AW arbiter "
                                       "and the W arbiter, on inputs 0 to 3."),
        (3, "Port requests", "The output of each arbiter, through a one-entry register slice, to the port."),
        (4, "Read responses", "Returned by the read router to their requester."),
        (5, "Write responses", "Returned by the write router to their requester."),
        (6, "DVM", "The snoop and snoop-response channels, straight between the port and the CQ engine."),
    ], side="bottom", cols=2, balance="lines")
    d.save(path)


def integration(path):
    d = D(990, 584)
    hw = _labeller(d)
    # identity colours of the top-level blocks (as on the reference overview)
    TG = dict(fill="#eef6ee", stroke="#82b366")
    ID = dict(fill="#fff5eb", stroke="#d79b00")
    AC = dict(fill="#f0f6fe", stroke="#6c8ebf")
    AT = dict(fill="#f3eef5", stroke="#9673a6")
    RS = dict(fill="#e6f6f7", stroke="#0e8088")
    MO = dict(fill="#f5f5f5", stroke="#666666")
    d.block(60, 16, 892, 562, "", dash="6,4")
    d.label(66, 11, "IOMMU wrapper", size=9, weight="bold", anchor="start")
    # ---------------------------------------------------------------- ports
    d.portbar(20, 50, 22, 100, "DEVICE")
    d.portbar(960, 46, 22, 100, "MEMORY")
    d.portbar(960, 256, 22, 70, "WALK")
    d.portbar(960, 410, 22, 70, "ATS")
    d.portbar(20, 486, 22, 70, "APB")
    # ---------------------------------------------------------------- device to memory path
    d.block(64, 116, 86, 40, "Traffic\nGenerator", size=8, weight="normal", **TG)
    d.mux(254, 70, 24, 80, "", out="right")
    d.block(440, 91, 90, 38, "Identity\nOverride", size=8, weight="normal", **ID)
    d.block(600, 80, 90, 64, "ACD", size=10, weight="normal", **AC)
    d.mux(790, 50, 24, 90, "", out="right")
    d.wire([(42, 84), (254, 84)], "iommu_slv_*", 256, num=1)
    d.wire([(150, 136), (254, 136)], "traffic_axi_*", 256, num=1)
    d.wire([(278, 110), (440, 110)], None, 256)
    d.label(380, 105, "src_slv_*", size=7)
    d.wire([(530, 110), (600, 110)], "acd_slv_*", 256, num=2)
    d.wire([(690, 130), (790, 130)], "acd_mst_*", 256, num=3)
    hw([(814, 95), (960, 95)], "iommu_mst_*", 256, 3, 858, width_at=24)
    hw([(292, 110), (292, 40), (770, 40), (770, 60), (790, 60)], "bypass_slv_*", 256, 4, 420, seg=1)
    # ---------------------------------------------------------------- AXI monitor and its taps
    d.block(820, 220, 100, 40, "AXI Monitor", size=9, weight="normal", **MO)
    d.wire([(770, 40), (830, 40), (830, 220)], "src_slv_*", 256, num=11, seg=1, pos=0.62, dash="3,2",
           width_at=8)
    d.wire([(850, 95), (850, 220)], "iommu_mst_*", 256, num=11, pos=0.5, dash="3,2", width_at=8)
    # ---------------------------------------------------------------- ATD, responder and their ports
    d.block(600, 250, 90, 80, "ATD", size=10, weight="normal", **AT)
    d.block(600, 410, 100, 50, "DTI-ATS Bypass\nResponder", size=8, weight="normal", **RS)
    d.wire([(620, 144), (620, 250)], "c2t_t*", 64, num=5)
    d.wire([(670, 250), (670, 144)], "t2c_t*", 64, num=5)
    hw([(690, 290), (960, 290)], "iommu_ds_*", 256, 6, 700, width_at=34)
    d.wire([(625, 330), (625, 410)], "atd_t2r_t*", 64, num=7, width_at=10)
    d.wire([(675, 410), (675, 330)], "atd_r2t_r*", 64, num=7, width_at=10)
    hw([(960, 432), (700, 432)], "iommu_tr_r*", 64, 7, 812)
    hw([(700, 456), (960, 456)], "iommu_tr_t*", 64, 7, 812, width_at=24)
    # ---------------------------------------------------------------- test control registers and control nets
    d.store(290, 440, 220, 60, "Test Control\nRegisters", sub="test registers 0x000 to 0x13C (flops)",
            size=8)
    d.wire([(290, 452), (266, 452), (266, 150)], "device_dma_or_trafficgen", 1, num=8, seg=1)
    d.wire([(320, 110), (320, 440)], "src_slv_aw/araddr, aw/aruser", None, num=9)
    d.wire([(460, 440), (460, 129)], "mmio_did_pid_en", 1, num=8)
    d.wire([(505, 440), (505, 129)], "aw_mmio_*, ar_mmio_*", 46, num=9)
    d.wire([(510, 446), (545, 446), (545, 270), (600, 270)], "iommu_sf_rstn", 1, num=8, seg=1, width_at=8)
    d.wire([(545, 446), (600, 446)], None, 1, width_at=8)
    d.wire([(545, 270), (545, 136), (600, 136)], None, 1, width_at=8)
    hw([(510, 480), (802, 480), (802, 140)], "hw_bypass_en", 1, 8, 700)
    d.wire([(650, 480), (650, 460)], None, 1, width_at=8)
    d.line([(400, 500), (400, 512)], arrow=None)
    d.label(404, 521, "monitor_src_sel (not connected)", size=7, anchor="start")
    # ---------------------------------------------------------------- APB decode
    d.mux(140, 476, 24, 100, "", out="left")
    hw([(42, 520), (140, 520)], "iommu_p*", 32, 10, 64, width_at=14)
    d.wire([(146, 480), (146, 156)], "traffic_p*", 32, num=10)
    d.wire([(164, 494), (290, 494)], "gen_p*", 32, num=10)
    hw([(164, 530), (560, 530), (560, 310), (600, 310)], "iommu_inst_p*", 32, 10, 180)
    hw([(164, 566), (945, 566), (945, 240), (920, 240)], "axi_mon_p*", 32, 10, 600)
    d.save(path)


if __name__ == "__main__":
    for ch in ("ch14", "ch15", "ch17"):
        os.makedirs(os.path.join(HERE, "..", ch), exist_ok=True)
    build(ats_link, os.path.join(HERE, "..", "ch14", "fig-14-01-ats-link.svg"), landscape=True)
    build(table_walk_port, os.path.join(HERE, "..", "ch15", "fig-15-01-table-walk-port.svg"), pdfwidth=0.96)
    integration(os.path.join(HERE, "..", "ch17", "fig-17-01-integration.svg"))

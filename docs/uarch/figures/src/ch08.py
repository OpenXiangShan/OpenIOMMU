"""Chapter 8 figures: Table Walk and Context Directory Walker."""
import os
import svgdiag
from svgdiag import Diagram, SHADE_FILL, LINE
from keypanel import build
from ch07 import DK


class DA(DK):
    """Figures 10-1 and 10-2 (the two halves of the Table Walk): drawn at their own size, no stretch."""
    XMAP = None
    YMAP = None

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ch08")
EXT = dict(fill=SHADE_FILL, dash="4,2", size=8)



def buses(d):
    """Draw every connection of 32 bits or more as a 2 px bus."""
    import re
    orig = d.wire

    def wire(pts, name=None, width=None, **k):
        if "bus" not in k:
            k["bus"] = any(int(v) >= 32 for v in re.findall(r"\d+", str(width or "")))
        if width is not None and abs(pts[-1][1] - pts[-2][1]) < 0.5:
            # keep the width number on a horizontal wire clear of the box it enters
            kt = d.text_k(6) if hasattr(d, "text_k") else 1.0
            k["width_at"] = max(k.get("width_at", 14), len(str(width)) * 4.7 * Diagram.FS * kt / 1.5 + 12)
            if pts[-1][0] == 62:                 # ends at a neighbour tag on the left: keep the width clear
                k["width_at"] = max(k["width_at"], 30)   # of the frame line just inside the tag
        return orig(pts, name, width, **k)
    d.wire = wire
    return d


def frame(d, x, y, w, h, title):
    """Black frame of the drawn block, with its name above the top-left corner."""
    d.block(x, y, w, h, "", fill="#ffffff")
    if hasattr(d, "mx"):
        d._frames.append((d.mx(x), d.my(y), d.mx(x + w) - d.mx(x), d.my(y + h) - d.my(y), title))
    else:
        d._frames.append((x, y, w, h, title))
    d.label(x + 2, y - 5, title, size=10, anchor="start", weight="bold")



def hop(d, x, y, over="h", sw=0.8, under_sw=0.8, r=4):
    """Arc jump (rule 3.7) at the crossing (x, y): the wire running `over` ('h' = horizontal, 'v' =
    vertical) jumps over the other one. Added on top of the SVG only; the draw.io edges carry
    jumpStyle=arc and draw their own jumps."""
    if hasattr(d, "mx"):
        x, y = d.mx(x), d.my(y)
    d._mute += 1
    if over == "h":
        d.items.append(f'<line x1="{x - r:.1f}" y1="{y:.1f}" x2="{x + r:.1f}" y2="{y:.1f}" stroke="#ffffff" stroke-width="{sw + 2}"/>')
        d.items.append(f'<line x1="{x:.1f}" y1="{y - r - 1:.1f}" x2="{x:.1f}" y2="{y + r + 1:.1f}" stroke="{LINE}" stroke-width="{under_sw}"/>')
        d.items.append(f'<path d="M{x - r:.1f},{y:.1f} A{r},{r} 0 0 1 {x + r:.1f},{y:.1f}" fill="none" stroke="{LINE}" stroke-width="{sw}"/>')
    else:
        d.items.append(f'<line x1="{x:.1f}" y1="{y - r:.1f}" x2="{x:.1f}" y2="{y + r:.1f}" stroke="#ffffff" stroke-width="{sw + 2}"/>')
        d.items.append(f'<line x1="{x - r - 1:.1f}" y1="{y:.1f}" x2="{x + r + 1:.1f}" y2="{y:.1f}" stroke="{LINE}" stroke-width="{under_sw}"/>')
        d.items.append(f'<path d="M{x:.1f},{y - r:.1f} A{r},{r} 0 0 1 {x:.1f},{y + r:.1f}" fill="none" stroke="{LINE}" stroke-width="{sw}"/>')
    d._mute -= 1


def vwidth_left(d, x, y, text):
    """Width slash on a vertical wire at (x, y) with the width written on its left (used where the right
    side is the figure edge)."""
    d.line([(x - 3, y + 4), (x + 3, y - 4)], arrow=None, sw=0.8, jump=False)
    d.text(x - 4, y + 6, str(text), size=6, anchor="end")


def vlabel(d, x, y, lines, size=7):
    """Name of a vertical wire written on several lines, bottom-to-top, to the left of the wire at x and
    centred on y (for a bundle whose one-line name does not fit the run)."""
    from xml.sax.saxutils import escape
    F = Diagram.FS
    k = d.text_k(size)
    lh = size * F * k * 1.2
    n = len(lines)
    from keypanel import text_width
    L = max(text_width(l, size * F * k) for l in lines)
    xs = [x - 3 - (n - 1 - i) * lh for i in range(n)]       # baseline of each line (last line next to the wire)
    if hasattr(d, "mx"):
        pass
    d._cell(xs[0] - lh, y - L / 2, n * lh, L, "<br>".join(escape(l) for l in lines),
            f"text;html=1;strokeColor=none;fillColor=none;align=center;verticalAlign=middle;horizontal=0;"
            f"fontSize={size * F * k:.1f};spacing=0;")
    d._mute += 1
    for xi, l in zip(xs, lines):
        d._t(xi, y, l, size=size, rotate=-90)
    d._mute -= 1


def table_walk_cdw(path):
    """Figure 10-1: context walker side of the Table Walk (widths of the LITE configuration). A name ending
    in * is a valid / ready bundle; its width is that of its payload, key or content field."""
    d = buses(DA(1000, 480))
    SL, SR, ST, SB = 476, 580, 120, 396          # CDW state machine
    DL_, DR, DT_, DB = 730, 810, 120, 252        # DDTC, PDTC
    TX = 940                                     # neighbour tags on the right (Figure 10-2)
    FX, FW = 230, 120                            # input FIFOs
    Y0 = 120                                     # top of the first input FIFO

    # neighbours
    d.tag(446, 0, 70, 24, "FQ Engine", size=8, grow="up")
    d.tag(526, 0, 70, 24, "PQ Engine", size=8, grow="up")
    d.tag(0, Y0, 62, 44, "ACD Link", size=8, grow="left")
    d.tag(0, Y0 + 60, 62, 140, "ATS Link", size=8, grow="left")
    d.tag(0, 414, 62, 46, "Table-Walk\nPort Arbiter", size=8, grow="left")
    d.tag(TX, 52, 74, 32, "Walk Slice\n(Figure 10-2)", size=8, grow="right")
    d.tag(TX, 148, 74, 52, "Invalidation\nEngine\n(Figure 10-2)", size=8, grow="right")
    d.tag(TX, 266, 74, 106, "PTW\n(Figure 10-2)", size=8, grow="right")
    d.tag(TX, 380, 74, 42, "Performance\nmonitor\n(Figure 10-2)", size=8, grow="right")

    frame(d, 74, 40, TX - 12 - 74, 436, "Table Walk: context walker side")
    d.region(FX - 14, 94, SR + 14 - (FX - 14), SB + 14 - 94, "CDW", at="left")

    # input FIFOs and state machine
    for y, n, s in [(Y0, "CDW Request FIFO", "16 × 128 (flops)"), (Y0 + 60, "ATS Request FIFO", "16 × 192 (flops)"),
                    (Y0 + 120, "Page Request FIFO", "16 × 128 (flops)")]:
        d.store(FX, y, FW, 44, n, sub=s, size=8)
    d.block(SL, ST, SR - SL, SB - ST, "CDW state\nmachine", sub="one request\nat a time;\nfixed priority:\npage > ATS > CDW", size=9)
    d.store(DL_, DT_, DR - DL_, DB - DT_, "DDTC,\nPDTC", n=2, size=8.5)

    # 1 requests, and the full flags back
    with d.align("in"):
        for y, w, f, wd in [(Y0, "cdw_rfifo_wdata / _wen", "cdw_rfifo_full", 128),
                            (Y0 + 60, "ats_req_wdata / _wen", "ats_req_full", 192),
                            (Y0 + 120, "pri_req_wdata / _wen", "pri_req_full", 128)]:
            d.wire([(62, y + 11), (FX, y + 11)], w, wd, num=1)
            d.wire([(FX, y + 33), (62, y + 33)], f, 1, num=1)
    # read side: data and empty flag to the state machine, registered read enable back (iommu_atd_cdw.sv:450-528)
    for y, n, r, wd in [(Y0, "cdw_rfifo_rdata / _empty", "cdw_rfifo_ren", 128),
                        (Y0 + 60, "ats_req_rdata / _empty", "ats_req_ren", 192),
                        (Y0 + 120, "pri_req_rdata / _empty", "pri_req_ren", 128)]:
        d.wire([(FX + FW, y + 13), (SL, y + 13)], None, wd, width_at=10)
        hlabel(d, (FX + FW + SL) / 2 - 8, y + 13, [n.split(" / ")[0] + " /", "_empty"])
        with d.align("ren"):
            d.wire([(SL, y + 35), (FX + FW, y + 35)], r, 1)
    # 6 page responses to the ATS Link
    with d.align("resp"):
        d.wire([(SL, 308), (62, 308)], "pri_resp_*", 80, num=6)
    # 5 fault records, 6 page requests
    with d.align("up"):
        d.wire([(486, ST), (486, 24)], "cdw_fq_*", 256, num=5)
        d.wire([(548, ST), (548, 24)], "pq_pri_*", 128, num=6)
    # configuration from the register shadow (width written on the top run: the drop is short)
    with d.align("cfg"):
        d.wire([(TX, 68), (568, 68), (568, ST)],
               "ddtp_ppn, ddtp_mode, iommu_caps, iommu_fctl[0], iommu_fctl[2]", "44, 4, 64, 1, 1", seg=0, wseg=0,
               bus=False)

    # 2 context lookups (bundles: lookup key, cached context with hit and level, update with level and key)
    with d.align("ctx", wend="right"):
        for i, (n, w, out) in enumerate([("lookup_dc_*", 24, True), ("lookup_pc_*", "24, 20", True),
                                         ("ddtc_hit_*", 512, False), ("pdtc_hit_*", 128, False),
                                         ("up_dc_*", 512, True), ("up_pc_*", 128, True)]):
            y = 132 + 22 * i
            d.wire([(SR, y), (DL_, y)] if out else [(DL_, y), (SR, y)], n, w, num=2)
    # invalidations from the Invalidation Engine (bits [1:0] of its per-cache valid, ready and acknowledge)
    OFF = d.STACK_PT / d.real_scale             # the back copy of the stacked store: its right edge is the outline
    with d.align("inv"):
        d.wire([(TX, 166), (DR + OFF, 166)], "inv_req_*", 103, bus=True)
        d.wire([(DR + OFF, 188), (TX, 188)], "inv_ack_*", "2, 2×2")

    # 4 page-walk requests to the PTW, and the return of translated directory pointers
    with d.align("ptw"):
        for y, n, w, out in [(282, "ptw_rfifo_din / _wen", 465, True), (304, "ptw_rfifo_full", 1, False),
                             (326, "cdw_flush", 1, False), (348, "cdw_implicit_ppn", 44, False),
                             (370, "cdw_implicit_done", 1, False)]:
            d.wire([(SR, y), (TX, y)] if out else [(TX, y), (SR, y)], n, w, num=4)
        # walk events to the performance monitor
        d.wire([(SR, 392), (TX, 392)], "ddt_walk, pdt_walk, cdw_did, cdw_pid, cdw_pv", "1, 1, 24, 20, 1")

    # 3 context reads on the CDW read port of the Table-Walk Port Arbiter
    with d.align("tw", widths=None):
        d.wire([(486, SB), (486, 426), (62, 426)], "cdw_ar*", 56, num=3, seg=1, width_at=36)
        d.wire([(62, 448), (530, 448), (530, SB)], "cdw_r*", 256, num=3, seg=0)

    # no cycle lines: the FIFOs are read by the state machine one request at a time, and the DDTC / PDTC
    # lookups answer in one cycle only on a micro-TLB hit (see the note in table_walk_ptw)
    d.key_panel(KEY_CDW, side="bottom", cols=3, num_size=8)
    d.save(path)


KEY_CDW = [
    (1, "Requests", "Into the three CDW input FIFOs."),
    (2, "Context lookups", "Of the DDTC and the PDTC."),
    (3, "Context reads", "Directory entries."),
    (4, "Page-walk requests", "To the PTW, and back."),
    (5, "Fault records", "To the FQ engine."),
    (6, "Page requests", "To the PQ engine; responses to the ATS Link."),
]

def hlabel(d, x, y, lines, size=7):
    """Name of a horizontal wire at height y written on several lines above it, centred on x (for a bundle
    whose one-line name does not fit the run)."""
    from xml.sax.saxutils import escape
    from keypanel import text_width
    F = Diagram.FS
    k = d.text_k(size)
    fs = size * F * k
    lh = fs * 1.2
    n = len(lines)
    L = max(text_width(l, fs) for l in lines)
    d._cell(x - L / 2, y - 2.5 - n * lh, L, n * lh, "<br>".join(escape(l) for l in lines),
            f"text;html=1;strokeColor=none;fillColor=none;align=center;verticalAlign=bottom;"
            f"fontSize={fs:.1f};spacing=0;")
    d._mute += 1
    for i, l in enumerate(lines):
        d._t(x, y - 2.5 - (n - 1 - i) * lh, l, size=size)
    d._mute -= 1


def table_walk_ptw(path):
    """Figure 10-2: page-table walker side of the Table Walk (widths of the LITE configuration). Portrait
    (rule 6.8): the PTW, its caches and the Invalidation Engine on top, every neighbour of the PTW state
    machine on its left; the Walk Slice and the Performance monitor in a band under them, with their
    neighbours (APB Front End, CDW, ACD Link) at the bottom."""
    d = buses(DA(640, 600))
    FX, FR = 186, 246                    # PTW Request FIFO
    SL, SR, ST, SB = 336, 406, 58, 384   # PTW state machine (top under the PTW label)
    PL, PR, PT, PB = 526, 582, 284, 377  # S1PTC / S2PTC
    EL, ER, ET, EB = 468, 604, 172, 216  # Invalidation Engine
    RL, RR, RT, RB = 440, 572, 454, 510  # Walk Slice (bottom band)
    ML, MR, MT, MB = 196, 316, 450, 510  # Performance monitor (bottom band)
    BT = 624                             # neighbour tags at the bottom
    XR = 622                             # right edge of the frame
    YE = 422                             # PTW walk events: horizontal run to the performance monitor

    # neighbours: left (one tag per group of wires), top, bottom
    d.tag(0, 44, 48, 92, "CDW\n(Figure 10-1)", size=8, grow="left")
    d.tag(0, 143, 48, 74, "Table-Walk\nPort Arbiter", size=8, grow="left")
    d.tag(0, 221, 48, 29, "MSI Engine", size=8, grow="left")
    d.tag(0, 254, 48, 29, "ACD Link", size=8, grow="left")
    d.tag(0, 289, 48, 22, "FQ Engine", size=8, grow="left")
    d.tag(0, 317, 48, 29, "ATS Link", size=8, grow="left")
    d.tag(EL - 2, 0, 52, 18, "DDTC, PDTC\n(Figure 10-1)", size=8, grow="up")
    d.tag(EL + 64, 0, 70, 18, "CQ Engine", size=8, grow="up")
    d.tag(ML - 86, BT, 74, 22, "CDW\n(Figure 10-1)", size=8, grow="down")
    d.tag(ML + 16, BT, RL + 26 - (ML + 16), 22, "ACD Link\n(register path)", size=8, grow="down")
    d.tag(RL + 40, BT, 60, 22, "APB Front\nEnd", size=8, grow="down")
    d.tag(RR + 1, BT, 70, 22, "CDW\n(Figure 10-1)", size=8, grow="down")

    frame(d, 56, 26, XR - 56, BT - 6 - 26, "Table Walk: page-table walker side")
    d.region(FX - 8, 34, SR + 8 - (FX - 8), SB + 8 - 34, "PTW", at="right")

    # ---------------- PTW
    d.store(FX, 40, FR - FX, 50, "PTW Request\nFIFO", sub="16 × 465\n(flops)", size=7)
    d.block(SL, ST, SR - SL, SB - ST, "PTW state\nmachine", sub="one walk\nat a time", size=9)
    d.store(PL, PT, PR - PL, PB - PT, "S1PTC,\nS2PTC", n=2, size=8.5)
    # 1 page-walk requests from the CDW
    with d.align("in"):
        d.wire([(48, 54), (FX, 54)], "ptw_rfifo_din / _wen", 465, num=1)
        d.wire([(FX, 72), (48, 72)], "ptw_rfifo_full", 1, num=1)
    d.wire([(FR, 66), (SL, 66)], None, 465, width_at=10)
    hlabel(d, (FR + SL) / 2 - 8, 66, ["ptw_rfifo_rdata /", "_empty"])
    with d.align("ren"):
        d.wire([(SL, 80), (FR, 80)], "ptw_rfifo_ren", 1)   # iommu_atd_ptw.sv:440-465
    # every other wire between the state machine and its neighbours on the left: one aligned group
    # 1 return of translated directory pointers, 3 page-table reads and writes, 4 posted A-bit updates,
    # 5 walk results, 6 fault records, 8 ATS responses (back = towards the state machine)
    with d.align("left"):
        for y, n, w, num, back in [(100, "cdw_flush", 1, 1, False), (115, "cdw_implicit_ppn", 44, 1, False),
                                   (130, "cdw_implicit_done", 1, 1, False),
                                   (150, "ptw_ar*", 56, 3, False), (165, "ptw_r*", 256, 3, True),
                                   (180, "ptw_aw*", 56, 3, False), (195, "ptw_w*", 256, 3, False),
                                   (210, "ptw_b*", 4, 3, True),
                                   (228, "up_ad_waddr / _wen", 53, 4, False), (243, "up_ad_wdata", 8, 4, False),
                                   (261, "ptw_wfifo_wdata / _wen", 320, 5, False), (276, "ptw_wfifo_full", 1, 5, True),
                                   (300, "ptw_fq_*", 256, 6, False),
                                   (324, "ats_resp_*", 114, 8, False), (339, "ats_fault_*", 16, 8, False)]:
            d.wire([(48, y), (SL, y)] if back else [(SL, y), (48, y)], n, w, num=num)
    # 2 PTE lookups (bundles: lookup key, cached PTE line with hit and level, update with the line)
    with d.align("pte", wend="right"):
        for i, (n, w, out) in enumerate([("lookup_s1ptc_*", 52, True), ("lookup_s2ptc_*", 52, True),
                                         ("s1ptc_hit_*", 512, False), ("s2ptc_hit_*", 512, False),
                                         ("up_s1ptc_*", 512, True), ("up_s2ptc_*", 512, True)]):
            y = PT + 9 + 15 * i
            d.wire([(SR, y), (PL, y)] if out else [(PL, y), (SR, y)], n, w, num=2)

    # ---------------- Invalidation Engine
    d.store(EL, ET, ER - EL, EB - ET, "Invalidation Engine", sub="4 entries (LITE), 16 (default)\n(flops)", size=8)
    # to the DDTC / PDTC (bits [1:0] of the per-cache valid, ready and acknowledge) and to the S1PTC / S2PTC
    # (bits [3:2]); each request bundle carries inv_req_valid and inv_req_ready; 7 commands of the CQ engine
    with d.align("top"):
        d.wire([(EL + 12, ET), (EL + 12, 18)], "inv_req_*", 103, bus=True)
        d.wire([(EL + 34, 18), (EL + 34, ET)], "inv_ack_*", "2, 2×2")
        for x, n, w, up in [(EL + 70, "cq_atd_fifo_din / _wen", 128, False), (EL + 96, "cq_atd_fence_valid", 1, False),
                            (EL + 112, "cq_atd_fifo_full", 1, True), (EL + 128, "cq_atd_fence_ready", 1, True)]:
            d.wire([(x, ET), (x, 18)] if up else [(x, 18), (x, ET)], n, w, num=7, bus=w > 32)
    OFF = d.STACK_PT / d.real_scale             # the back copy of the stacked store: its top edge is the outline
    with d.align("ptc"):
        d.wire([(PL + 16, EB), (PL + 16, PT - OFF)], "inv_req_*", 103, bus=True)
        d.wire([(PR - 14, PT - OFF), (PR - 14, EB)], "inv_ack_*", "2, 2×2")

    # ---------------- Walk Slice and Performance monitor (bottom band)
    d.block(RL, RT, RR - RL, RB - RT, "Walk\nSlice", size=8.5)
    d.block(ML, MT, MR - ML, MB - MT, "Performance\nmonitor", sub="31 instances,\none counter each", size=8)
    with d.align("apb"):
        d.wire([(RL + 52, BT), (RL + 52, RB)], "iommu_apb_*", 46)
        d.wire([(RL + 70, BT), (RL + 70, RB)], "iommu_penable_i", 1)     # iommu_tw_apb.sv:82, 88
        d.wire([(RL + 88, RB), (RL + 88, BT)], "tw_apb_*", 34)
    # configuration to the CDW
    XC = RR + 32
    d.wire([(RR, RT + 14), (XC, RT + 14), (XC, BT)], None, None)
    vlabel(d, XC, BT - 84, ["ddtp_ppn, ddtp_mode,", "iommu_caps, iommu_fctl[0],", "iommu_fctl[2]"])
    vwidth_left(d, XC, BT - 14, "44, 4, 64, 1, 1")
    # fctl.GXL to the S2PTC
    with d.align("gxl"):
        d.wire([(PR - 30, RT), (PR - 30, PB)], "iommu_fctl[2]", 1)
    # to the performance monitor
    for y, lines, w, bus in [(RT + 16, ["atd_iocntinh,", "atd_pmip_clr"], "31, 1", False),
                             (RB - 10, ["atd_hpmevt,", "atd_hpmctr_r"], "31×64", True)]:
        d.wire([(RL, y), (MR, y)], None, w, bus=bus, width_at=8)
        hlabel(d, RL - 33, y, lines)
    d.wire([(RL + 12, RB), (RL + 12, BT)], None, None, bus=True)
    vlabel(d, RL + 12, (RB + BT) / 2 - 4, ["atd_hpmevt,", "atd_pmip_clr,", "atd_iocntovf[0]"])
    vwidth_left(d, RL + 12, BT - 16, "31×64, 1, 1")
    # walk events of the PTW and of the CDW
    XE = SR - 12
    d.wire([(XE, SB), (XE, YE), (ML + 40, YE), (ML + 40, MT)], None, None)
    hlabel(d, (XE + ML + 40) / 2, YE, ["ptw_s1_walk, ptw_s2_walk,", "ptw_gscid, ptw_pscid"])
    d.line([(ML + 50, YE + 4), (ML + 56, YE - 4)], arrow=None, sw=0.8, jump=False)
    d.text(ML + 58, YE + 9, "1, 1, 16, 20", size=6, anchor="start")
    XW = ML - 30
    d.wire([(XW, BT), (XW, MT + 20), (ML, MT + 20)], None, None)
    vlabel(d, XW, (MT + BT) / 2 + 8, ["ddt_walk, pdt_walk,", "cdw_did, cdw_pid, cdw_pv"])
    vwidth_left(d, XW, BT - 14, "1, 1, 24, 20, 1")
    with d.align("acd"):
        d.wire([(ML + 34, MB), (ML + 34, BT)], "atd_hpmctr", "31×64", bus=True)
        d.wire([(ML + 64, MB), (ML + 64, BT)], "atd_hpm_rvalid", 31)
        d.wire([(ML + 94, MB), (ML + 94, BT)], "atd_iocntovf[31:1]", 31)

    # ---------------- no cycle lines in this figure (single-cycle rule). Nothing drawn here is a fixed
    # one-cycle step: the PTW Request FIFO is read by the PTW state machine one request at a time; the
    # S1PTC / S2PTC lookups answer in one cycle only on a micro-TLB hit and through the Main TLB bank
    # pipeline otherwise (iommu_atd_ddtc_top.sv:209-236); the Invalidation Engine entries, Walk Slice
    # and Performance monitor hold their content for many cycles.
    d.key_panel(KEY_PTW, side="bottom", cols=2, num_size=8)
    d.save(path)


KEY_PTW = [
    (1, "Page-walk requests", "From the CDW, and back."),
    (2, "PTE lookups", "Of the S1PTC and the S2PTC."),
    (3, "Page-table reads and writes", "Of the PTW."),
    (4, "Posted A-bit updates", "To the MSI Engine."),
    (5, "Walk results", "To the ACD Link."),
    (6, "Fault records", "To the FQ engine."),
    (7, "Invalidations", "From the Command Queue."),
    (8, "ATS responses", "To the ATS Link."),
]


def connector(d, x, y, letter, r=9):
    """Flowchart connector: a small circle with a bold letter; exits with the same letter meet at the
    circle of that letter (F = fault, D = done)."""
    from xml.sax.saxutils import escape
    F = Diagram.FS
    d._cell(x - r, y - r, 2 * r, 2 * r, f"<b>{escape(letter)}</b>",
            "ellipse;whiteSpace=wrap;html=1;fillColor=#ffffff;strokeColor=#000000;fontSize=8;spacing=0;")
    d._mute += 1
    d.items.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="#ffffff" stroke="#000000" stroke-width="0.75"/>')
    d._t(x, y + 8 * F * 0.35, letter, size=8, weight="bold")
    d._mute -= 1


def cdw_flow(path):
    """Figure 10-3: the context walk. Red call-outs are the numbers of the step list in the chapter; where a
    box is one or more states of the CDW state machine, the state names are written small in italics at the
    top of the box (as in the flowcharts of the Bus Handler and the TLB Queue)."""
    from flows import sbox
    d = Diagram(612, 862)
    Y, N = "Y", "N"
    A, B, C = 170, 440, 590              # main column, walk column, connector column
    G, R = svgdiag.pale("#c6e0b4", 0.45), svgdiag.pale("#f8cbad", 0.55)   # light accents

    def st(q, name):
        """State name of a decision: small italics left of its top corner."""
        d.label(q.cx - 16, q.t + 2, name, size=7, anchor="end", style="italic")

    # ---------------- main column
    t0 = d.terminal(A, 20, 90, 24, "START")
    a0 = sbox(d, A, 64, 200, 40, "Take next request:\npage, then ATS, then walk request",
              state="IDLE, CDW_PRI/ATS/ACD_REQ")
    a1 = sbox(d, A, 113, 196, 34, "Look up device ID in DDTC", state="CDW_LOOKUP_DELAY, CDW_LOOKUP_REQ")
    q1 = d.decision(A, 164, 110, 44, "DDTC hit?")
    q2 = d.decision(A, 236, 110, 44, "Checks pass?")
    q3 = d.decision(A, 380, 110, 44, "PDTV = 1?")
    a3 = sbox(d, A, 440, 170, 44, "Look up DID and PID in PDTC\n(PID 0 if PV = 0)", state="CDW_LOOKUP_REQ")
    q4 = d.decision(A, 504, 110, 44, "PDTC hit?")
    q5 = d.decision(A, 576, 110, 44, "Checks pass?")
    q6 = d.decision(A, 668, 110, 44, "Request kind?")
    aw = sbox(d, A, 730, 170, 34, "Send walk request to PTW", state="CDW_END", fill=G)
    ap = sbox(d, A - 45, 794, 180, 50, "Page request to PQ (EN_ATS, EN_PRI);\npage response (PRPR, last)",
              state="CDW_END", fill=G)
    dn = d.terminal(330, 846, 70, 22, "Done", fill=G, size=8.5)
    st(q1, "CDW_LOOKUP_ACK")
    st(q4, "CDW_LOOKUP_ACK")
    # ---------------- walk column
    b1 = sbox(d, B, 164, 170, 50, "Walk device directory\nfrom ddtp.mode root level", state="DC_Lk_REQ, DC_Lk_ENTRY")
    b2 = d.decision(B, 228, 110, 44, "Checks pass?")
    b3 = sbox(d, B, 296, 180, 58, "If second stage is on and PDTV = 1:\ntranslate process-directory\nroot through the PTW",
              state="GUEST_TR, GUEST_DONE")
    b4 = sbox(d, B, 380, 170, 34, "Write device context to DDTC", state="DC_UPDATE_ACK")
    b5 = sbox(d, B, 504, 180, 62, "Walk process directory\n(pointers translated by the\nPTW if second stage is on)",
              state="PC_Lk_REQ/ENTRY, GUEST_TR/DONE")
    b6 = d.decision(B, 570, 110, 44, "Checks pass?")
    b7 = sbox(d, B, 628, 170, 34, "Write process context to PDTC", state="PC_UPDATE_ACK")
    # ---------------- fault path
    fb = sbox(d, C - 70, 752, 130, 84, "Fault record;\nerror record to\nPTW (walk) or\npage response\n(page request)",
              state="ERROR", fill=R)

    # main column flow
    for b0, b1_ in ((t0, a0), (a0, a1), (a1, q1), (q1, q2), (q2, q3), (q3, a3), (a3, q4), (q4, q5), (q5, q6),
                    (q6, aw)):
        d.line([(A, b0.b), (A, b1_.t)])
    d.label(A + 6, q1.b + 11, Y, anchor="start")
    d.label(A + 6, q2.b + 11, Y, anchor="start")
    d.label(A + 6, q3.b + 11, Y, anchor="start")
    d.label(A + 6, q4.b + 11, Y, anchor="start")
    d.label(A + 6, q5.b + 11, Y, anchor="start")
    d.label(A + 6, q6.b + 14, "walk", anchor="start", size=8)
    # DDTC miss -> device-directory walk
    d.line([(q1.r, q1.cy), (b1.l, q1.cy)]); d.label((q1.r + b1.l) / 2, q1.cy - 5, N)
    d.line([(B, b1.b), (B, b2.t)])
    d.line([(B, b2.b), (B, b3.t)]); d.label(B + 6, b2.b + 11, Y, anchor="start")
    d.line([(B, b3.b), (B, b4.t)])
    d.line([(b4.l, b4.cy), (q3.r, q3.cy)])
    # PDTC miss -> process-directory walk
    d.line([(q4.r, q4.cy), (b5.l, q4.cy)]); d.label((q4.r + b5.l) / 2, q4.cy - 5, N)
    d.line([(B, b5.b), (B, b6.t)])
    d.line([(B, b6.b), (B, b7.t)]); d.label(B + 6, b6.b + 11, Y, anchor="start")
    d.line([(b7.l, b7.cy), (A, b7.cy)])
    # PDTV = 0: straight to the request kind
    d.line([(q3.l, q3.cy), (30, q3.cy), (30, 618), (A, 618)]); d.label((q3.l + 30) / 2 + 4, q3.cy - 5, N)
    # fault exits (F) and PTW flush exits (D)
    for q, x in ((q2, 70), (q5, 70)):
        d.line([(q.l, q.cy), (x + 9, q.cy)]); d.label((q.l + x + 9) / 2, q.cy - 5, N)
        connector(d, x, q.cy, "F")
    for q in (b2, b6):
        d.line([(q.r, q.cy), (C - 9, q.cy)]); d.label((q.r + C - 9) / 2, q.cy - 5, N)
        connector(d, C, q.cy, "F")
    for b in (b3, b5):
        d.line([(b.r, b.cy), (C - 9, b.cy)]); d.label((b.r + C - 9) / 2, b.cy - 5, "flush", size=7.5)
        connector(d, C, b.cy, "D")
    connector(d, C - 70, 690, "F")
    d.line([(C - 70, 699), (C - 70, fb.t)])
    # request kinds
    d.line([(q6.l, q6.cy), (60, q6.cy), (60, ap.t)]); d.label((q6.l + 60) / 2, q6.cy - 5, "page", size=8)
    d.line([(q6.r, q6.cy), (330, q6.cy), (330, dn.t)]); d.label((q6.r + 330) / 2, q6.cy - 5, "ATS", size=8)
    d.line([(A, aw.b), (A, 754), (330, 754)], arrow=None)
    d.line([(ap.r, ap.cy), (330, ap.cy)], arrow=None)
    d.line([(fb.cx, fb.b), (fb.cx, dn.cy), (dn.r, dn.cy)])
    connector(d, 250, dn.cy, "D")
    d.line([(259, dn.cy), (dn.l, dn.cy)])
    # call-outs: the numbers of the step list of the chapter (Context Walk)
    for n, (x, y) in enumerate(((a1.l - 9, a1.cy), (q2.l + 14, q2.cy - 20), (b1.r + 9, b1.cy),
                                (b2.l + 14, b2.cy - 20), (b3.l - 9, b3.cy), (a3.l - 9, a3.cy),
                                (q5.l + 14, q5.cy - 20), (b5.r + 9, b5.t + 12), (aw.l - 9, aw.cy)), start=1):
        d.callout(x, y, n)
    d.save(path)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build(table_walk_cdw, os.path.join(OUT, "fig-08-01-table-walk-cdw.svg"), landscape=True)
    build(table_walk_ptw, os.path.join(OUT, "fig-08-02-table-walk-ptw.svg"))   # portrait (rule 6.8)
    cdw_flow(os.path.join(OUT, "fig-08-03-cdw-flow.svg"))

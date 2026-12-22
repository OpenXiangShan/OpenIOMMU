"""Chapter 4 figures: context, ACD blocks and buffers, ATD blocks and buffers.

Every connection carries its exact RTL signal name and its width (LITE configuration), and its arrow
points from the driver to the receiver. A bundle is named by its common prefix with a "*" (for example
slv_*_i: all inputs of the device port; iommu_ds_r*/b*: the read-data and write-response channels);
a valid/ready/payload group is named by its payload. The chapter key lists give the members.
Buses (16 bits and wider) are drawn thick, control signals thin. Logic is a cloud fitted to its name;
wires attach only to blocks, buffers, muxes and regions. Per-configuration sizes are in the yellow
parameter tables under the frames.
"""
import os

from svgdiag import Diagram, TAG_FILL, TAG_STROKE, pale
from keypanel import KeyMixin, build

HERE = os.path.dirname(os.path.abspath(__file__))


class DK(KeyMixin, Diagram):
    """Diagram with the key panel (the numbered call-outs explained inside the figure)."""
    WIRE_PT = 7.0
    CALLOUT_GAP = True


def W(d, pts, name, width, num=None, arrow="end", seg=None, pos=None):
    bus = not isinstance(width, int) or width >= 16
    (ax, ay), (bx, by) = pts[-2], pts[-1]
    wa = 8
    if abs(ay - by) < 0.5 and bx > ax:
        # the width number is written to the right of its slash: keep it clear of the receiver's edge
        k = d.text_k(6) if hasattr(d, "text_k") else 1.0
        wa = 8 + len(str(width)) * 6 * Diagram.FS * 0.52 * k
    d.wire(pts, name=name, width=width, num=num, arrow=arrow, seg=seg, pos=pos, width_at=wa, bus=bus)


def _plain(pts):
    return " ".join(("M" if i == 0 else "L") + f"{x:.1f},{y:.1f}" for i, (x, y) in enumerate(pts))


def _arc(pts, hops, r=4):
    """SVG path of an orthogonal polyline with an arc jump at each hop point (rule 3.7)."""
    d = f"M{pts[0][0]:.1f},{pts[0][1]:.1f}"
    for (ax, ay), (bx, by) in zip(pts[:-1], pts[1:]):
        on = []
        for hx, hy in hops:
            if abs(ay - by) < 0.5 and abs(hy - ay) < 0.5 and min(ax, bx) < hx < max(ax, bx):
                on.append((abs(hx - ax), hx, hy, "h"))
            elif abs(ax - bx) < 0.5 and abs(hx - ax) < 0.5 and min(ay, by) < hy < max(ay, by):
                on.append((abs(hy - ay), hx, hy, "v"))
        for _, hx, hy, k in sorted(on):
            if k == "h":
                s = 1 if bx > ax else -1
                d += f" L{hx - s * r:.1f},{hy:.1f} A{r},{r} 0 0 {1 if s > 0 else 0} {hx + s * r:.1f},{hy:.1f}"
            else:
                s = 1 if by > ay else -1
                d += f" L{hx:.1f},{hy - s * r:.1f} A{r},{r} 0 0 {0 if s > 0 else 1} {hx:.1f},{hy + s * r:.1f}"
        d += f" L{bx:.1f},{by:.1f}"
    return d


def J(d, hops, pts, *a, **k):
    """W() with arc jumps at the given crossing points (the draw.io edge already uses jumpStyle=arc)."""
    n0 = len(d.items)
    W(d, pts, *a, **k)
    key = f'<path d="{_plain(pts)}"'
    for i in range(n0, len(d.items)):
        if d.items[i].startswith(key):
            d.items[i] = d.items[i].replace(_plain(pts), _arc(pts, hops), 1)
            break


def DOT(d, x, y, r=2.8):
    """Junction dot where a wire branches."""
    d._cell(x - r, y - r, 2 * r, 2 * r, "", "ellipse;fillColor=#000000;strokeColor=none;")
    d._mute += 1
    d.items.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="#000000"/>')
    d._mute -= 1


def CL(d, cx, cy, text, size=7.5, weight="normal"):
    """A logic cloud centred on (cx, cy), fitted to its text."""
    w, h = Diagram.cloud_size(text, size)
    d.cloud(cx - w / 2, cy - h / 2, None, None, text, size=size, weight=weight)


# Identity colours of the reference (fill, stroke), one per block.
ID = {"A": ("#ffe6cc", "#d79b00"), "B": ("#b0e3e6", "#0e8088"), "C": ("#d5e8d4", "#82b366"),
      "D": ("#dae8fc", "#6c8ebf"), "E": ("#b1ddf0", "#10739e"), "F": ("#f5f5f5", "#666666"),
      "G": ("#dae8fc", "#6c8ebf"), "H": ("#ffe6cc", "#d79b00"), "I": ("#d5e8d4", "#82b366"),
      "J": ("#b0e3e6", "#0e8088"), "K": ("#b1ddf0", "#10739e")}
ID = {k: (pale(f), s) for k, (f, s) in ID.items()}   # light tints: colour is an accent, not an area
CHIP = ("#fff8dc", "#d6b656")              # name chip: pale cream (was #fff4c3)
PORT = (TAG_FILL, TAG_STROKE)            # neighbour port bars: pale tag colours


def IR(d, x, y, w, h, name, key, cx=None):
    """Identity-coloured region with its name on a yellow chip (reference structure style).
    A name with a line break gives a two-line chip. cx (optional) centres the chip elsewhere along the top
    edge, so that no wire enters the region through it."""
    f, s = ID[key]
    d.rect(x, y, w, h, fill=f, stroke=s, sw=0.9, rx=4)
    F = Diagram.FS
    lines = name.split("\n")
    cw = max(len(l) for l in lines) * 9.5 * F * 0.52 + 12
    ch = 14 * F + (len(lines) - 1) * 9.5 * F * 1.2
    if cx is not None:
        x, w = cx - w / 2, w
    d._cell(x + w / 2 - cw / 2, y + 3, cw, ch, "<br>".join(f"<b>{l}</b>" for l in lines),
            f"text;html=1;strokeColor=none;fillColor={CHIP[0]};align=center;verticalAlign=middle;fontSize=9.5;spacing=0;")
    d._mute += 1
    d.rect(x + w / 2 - cw / 2, y + 3, cw, ch, fill=CHIP[0], stroke="none", sw=0)
    y0 = y + 3 + 7 * F + 9.5 * F * 0.35
    for i, l in enumerate(lines):
        d._t(x + w / 2, y0 + i * 9.5 * F * 1.2, l, size=9.5, weight="bold")
    d._mute -= 1


def IB(d, x, y, w, h, name, fill, stroke, size=9, weight="normal", color="#000"):
    """Rounded identity-coloured block (reference overview style)."""
    lines = name.split("\n")
    d._cell(x, y, w, h, "<br>".join(lines),
            d._box_style(fill, stroke, 0.9, 6, None, h) + f"fontSize={size};fontColor={color};"
            + ("fontStyle=1;" if weight == "bold" else ""))
    d._mute += 1
    d.rect(x, y, w, h, fill=fill, stroke=stroke, sw=0.9, rx=6)
    lh = size * Diagram.FS * 1.2
    y0 = y + h / 2 - (len(lines) - 1) * lh / 2 + size * Diagram.FS * 0.35
    for i, ln in enumerate(lines):
        d._t(x + w / 2, y0 + i * lh, ln, size=size, weight=weight, color=color)
    d._mute -= 1


def HBAR(d, x, y, w, h, name):
    """Horizontal interface bar (port-bar colours, one line of capitals)."""
    IB(d, x, y, w, h, name, PORT[0], PORT[1], size=9, weight="bold")


def BOUNDARY(d, x, y, w, h, name):
    """Dashed boundary of the design with its bold title above the top-left corner."""
    d._cell(x, y, w, h, "", "rounded=1;whiteSpace=wrap;html=1;dashed=1;dashPattern=8 8;arcSize=3;fillColor=none;strokeColor=#000000;")
    d._mute += 1
    d.rect(x, y, w, h, fill="none", stroke="#000000", sw=0.8, rx=8, dash="6 6")
    d._mute -= 1
    d.label(x + 4, y - 5, name, size=10, anchor="start", weight="bold")


# ----------------------------------------------------------------------------------- fig-04-01
def context(path):
    """Neighbours of OpenIOMMU and the top-level parts (iommu_wrap.sv). The test logic (u0_iommu_gen_id,
    u1_iommu_axi4_traffic, u2_axi_mon) drives the source select, the bypass enable, the identity override
    and the soft reset, and taps the device-side and memory-side channels for the monitor."""
    d = DK(564, 630)
    X = 40                                            # shift of the ACD, the ATD and the right-hand parts
    d.portbar(4, 28, 20, 96, "SOFTWARE", fill=PORT[0], stroke=PORT[1], size=8)
    d.portbar(4, 368, 20, 96, "DEVICES", fill=PORT[0], stroke=PORT[1], size=8)
    HBAR(d, 400 + X, 4, 116, 22, "PCIe ROOT COMPLEX")
    HBAR(d, 116, 600, 400 + X, 24, "MEMORY INTERCONNECT")
    BOUNDARY(d, 116, 46, 400 + X, 524, "OpenIOMMU")
    IB(d, 150, 52, 84, 44, "APB Decoder", pale("#dae8fc"), "#6c8ebf")
    IB(d, 150, 184, 152, 46, "Test Logic\n(registers, traffic\ngenerator, monitor)", "#fafafa", "#666666", size=8.5)
    IB(d, 420 + X, 192, 80, 44, "ATS Bypass\nResponder", pale("#b0e3e6"), "#0e8088", size=8.5)
    MX, MY, MW, MH = 150, 360, 96, 116
    MR = MX + MW
    d.mux(MX, MY, MW, MH, "SOURCE / BYPASS MUX", out="right", size=7)
    top = lambda x: MY + 8 * (x - MX) / MW            # slanted top edge of the mux
    bot = lambda x: MY + MH - 8 * (x - MX) / MW       # slanted bottom edge
    AL, AR = 292 + X, 346 + X                         # ACD left and right edges
    TL = 420 + X                                      # ATD and responder left edge
    IB(d, AL, 378, 54, 94, "ACD", pale("#ffe6cc"), "#d79b00", size=11, weight="bold")
    IB(d, TL, 366, 80, 100, "ATD", pale("#e1d5e7"), "#9673a6", size=11, weight="bold")
    XP, XR, XS = TL - 36, TL - 52, TL - 20            # inst_psel, inst_prdata and soft-reset verticals
    # 4: register port
    with d.align():
        W(d, [(24, 64), (150, 64)], "iommu_p*_i", 32, num=4, pos=0.36)
        W(d, [(150, 86), (24, 86)], "iommu_p*_o", 32, pos=0.62)
    W(d, [(234, 64), (XP, 64), (XP, 392), (TL, 392)], "iommu_inst_psel", 1, seg=1, pos=0.78)
    W(d, [(TL, 408), (XR, 408), (XR, 86), (234, 86)], "iommu_inst_prdata", 32, seg=1, pos=0.22)
    with d.align():
        W(d, [(160, 96), (160, 184)], "iommu_test_psel", 1)
        W(d, [(182, 184), (182, 96)], "gen_p*/traffic_p*", "2×34")
        W(d, [(204, 96), (204, 184)], "axi_mon_psel", 1)
        W(d, [(226, 184), (226, 96)], "axi_mon_prdata", 32)
    # 7: test logic (traffic, taps, source select, identity override, bypass enable, soft reset)
    with d.align():
        W(d, [(160, 230), (160, top(160))], "traffic_axi_a*/w*", 256, num=7)
        W(d, [(180, top(180)), (180, 230)], "traffic_axi_r*/b*", 256)
        W(d, [(200, top(200)), (200, 230)], "src_slv_*/iommu_mst_*", 256)
        W(d, [(220, 230), (220, top(220))], "device_dma_or_trafficgen", 1)
        W(d, [(240, 230), (240, top(240))], "*mmio_*", 93)
    W(d, [(280, 230), (280, 372), (MR, 372)], "hw_bypass_en", 1, seg=0)
    J(d, [(XR, 200), (XP, 200)], [(302, 200), (TL, 200)], "hw_bypass_en", 1, pos=0.2)
    J(d, [(XR, 220), (XP, 220)], [(302, 220), (TL, 220)], "iommu_sf_rstn", 1, pos=0.17)
    W(d, [(AL + 27, 220), (AL + 27, 378)], None, 1)
    W(d, [(XS, 220), (XS, 376), (TL, 376)], None, 1)
    DOT(d, AL + 27, 220)
    DOT(d, XS, 220)
    # 1, 2: device and memory ports
    with d.align():
        W(d, [(24, 404), (MX, 404)], "iommu_slv_a*/w*", 256, num=1, pos=0.34)
        W(d, [(MX, 428), (24, 428)], "iommu_slv_r*/b*", 256, pos=0.52)
    with d.align():
        W(d, [(MR, 392), (AL, 392)], "acd_slv_a*/w*", 256)
        W(d, [(AL, 414), (MR, 414)], "acd_slv_r*/b*", 256)
        W(d, [(AL, 436), (MR, 436)], "acd_mst_a*/w*", 256)
        W(d, [(MR, 458), (AL, 458)], "acd_mst_r*/b*", 256)
    with d.align():
        W(d, [(178, bot(178)), (178, 600)], "iommu_mst_a*/w*", 256, num=2, pos=0.36)
        W(d, [(208, 600), (208, bot(208))], "iommu_mst_r*/b*", 256, pos=0.62)
    # 6: link
    with d.align():
        W(d, [(AR, 430), (TL, 430)], "tc_c2t_r*", 64, num=6)
        W(d, [(TL, 452), (AR, 452)], "tc_t2c_t*", 64)
    # 3: table-walk port
    with d.align():
        W(d, [(430 + X, 466), (430 + X, 600)], "iommu_ds_ar*/aw*/w*", 256, num=3, pos=0.38)
        W(d, [(452 + X, 600), (452 + X, 466)], "iommu_ds_r*/b*", 256, pos=0.62)
        W(d, [(474 + X, 600), (474 + X, 466)], "iommu_ds_ac*", 52, pos=0.62)
        W(d, [(494 + X, 466), (494 + X, 600)], "iommu_ds_cr*", 5, pos=0.38)
    # 5: ATS port
    with d.align():
        W(d, [(440 + X, 26), (440 + X, 192)], "iommu_tr_r*", 64, num=5)
        W(d, [(480 + X, 192), (480 + X, 26)], "iommu_tr_t*", 64)
    with d.align():
        W(d, [(440 + X, 236), (440 + X, 366)], "atd_r2t_r*", 64)
        W(d, [(480 + X, 366), (480 + X, 236)], "atd_t2r_t*", 64)
    d.key_panel([
        (1, "Device port", "AXI4 slave port with the ACE-Lite extensions, 256-bit data, 40-bit address; "
                           "the memory transactions of the devices."),
        (2, "Memory port", "AXI4 master port with the ACE-Lite extensions; translated device transactions "
                           "and MRIF updates."),
        (3, "Table-walk port", "AXI4 master port with ACE5-Lite DVM, 256-bit data, 56-bit "
                               "address; the accesses of OpenIOMMU itself."),
        (4, "Register port", "APB slave port, 32-bit address and data; software access to the registers."),
        (5, "ATS port", "Two 64-bit AXI4-Stream channels with DTI-ATS messages to and from the PCIe root "
                        "complex."),
        (6, "Link", "The 64-bit AXI4-Stream channels C2T (ACD to ATD) and T2C (ATD to ACD)."),
        (7, "Test logic", "Test registers, traffic generator and AXI monitor of the top level."),
    ], side="bottom", cols=2, num_size=8)
    d.save(path)


# ----------------------------------------------------------------------------------- fig-04-02
def acd(path):
    """ACD blocks and buffers. Region name chips are placed (cx=) where no wire enters the region."""
    S = 140                                   # the key panel lowers the printed scale: C, F and D move right
    d = DK(700 + S, 975)
    TY = -46                                  # tags above the canvas top: longer port wires (names, widths and the arrowheads fit)
    d.tag(0, TY, 108, 38, "Device port\n(source mux)")
    d.tag(208, TY, 108, 38, "Memory port\n(bypass mux)")
    # A: Bus Handler (two columns: x 20..150 and 158..284)
    AR = 360                                  # right edge of the Bus Handler
    IR(d, 10, 100, AR - 10, 222, "Bus Handler (A)", "A", cx=185)
    # names and sizes of the Bus Handler chapter (its block list and buffer table)
    CL(d, 98, 146, "Request Arbiter")
    CL(d, 268, 146, "Master Interface")
    d.store(20, 166, 156, 35, "Token Pool", depth="256 + 256 bits, flops", size=7)
    d.store(190, 166, 156, 35, "AW / AR Order Queues", depth="2 × 256 entries, flops", size=7)
    d.store(20, 206, 156, 35, "Transaction Queue", depth="8 entries, flops", size=7.5)
    d.store(190, 206, 156, 35, "Register Slices", depth="slave and master, 10 × 2", size=7)
    d.store(20, 246, 156, 56, "W Data Buffer", sub="RAM 32 × 297, 2-port SRAM;\nFIFOs 256 × 8, 16 × 137", size=7)
    CL(d, 268, 262, "Error Responder")
    CL(d, 268, 302, "MRIF Agent")
    # F: Performance Monitor
    IR(d, 446 + S, 100, 234, 116, "Performance Monitor (F)", "F")
    d.store(498 + S, 130, 130, 35, "Counters", depth="31 × 64, flops", size=7.5)
    CL(d, 563 + S, 190, "Event Filters")
    # B: Translate Unit (as tall as the twelve wires to C)
    BY, BH = 472, 262
    DB = BY - 440                             # everything under the Bus Handler moved down by DB
    BR = 230                                  # right edge of the Translate Unit
    IR(d, 10, BY, BR - 10, BH, "Translate\nUnit (B)", "B", cx=172)
    d.store(20, 494 + DB, 200, 35, "TLB Queue", depth="8 + 1 entries, flops", size=7.5)
    d.store(20, 574 + DB, 200, 35, "Micro TLB", depth="32 entries, flops", size=7.5)
    d.store(20, 654 + DB, 200, 35, "Main TLB", depth="536 entries, SRAM", size=7.5)
    # C: Configuration and Control
    IR(d, 334 + S, BY, 346, BH, "Configuration and\nControl (C)", "C", cx=450 + S)
    d.store(348 + S, 494 + DB, 100, 50, "Invalidation\nEntries", depth="2 entries", size=7.5)
    d.store(462 + S, 494 + DB, 100, 50, "Fault FIFO", depth="32 × 192, flops", size=7)
    d.store(576 + S, 494 + DB, 100, 50, "Walk Request\nFIFO", depth="1 × 105", size=7.5)
    d.store(348 + S, 600 + DB, 100, 35, "ACD Registers", depth="flops", size=7.5)
    CL(d, 512 + S, 616 + DB, "Walk-Result\nFilter")
    CL(d, 626 + S, 616 + DB, "Interrupt\nSender")
    # E: Debug Translation
    EY = 846 + DB
    IR(d, 10, EY, 210, 100, "Debug\nTranslation (E)", "E", cx=150)
    CL(d, 115, EY + 70, "Request and\nResponse Control")
    # D: Link Interface
    IR(d, 320 + S, EY, 256, 122, "Link Interface (D)", "D", cx=398 + S)
    d.store(328 + S, EY + 38, 80, 35, "C2T Slice", depth="2 × 90, flops", size=7.5)
    d.store(328 + S, EY + 79, 80, 35, "T2C Slice", depth="2 × 90, flops", size=7.5)
    CL(d, 496 + S, EY + 58, "C2T Arbiter")
    CL(d, 496 + S, EY + 96, "T2C Demultiplexer")
    d.vbar(664 + S, EY, 36, 120, "ATD: ACD Link (G)", fill=TAG_FILL, stroke=TAG_STROKE, size=8.5, weight="normal")
    with d.align():
        W(d, [(30, TY + 38), (30, 100)], "slv_*_i", 256, num=1)
        W(d, [(70, 100), (70, TY + 38)], "slv_*_o", 256)
    with d.align(wend="bottom"):
        W(d, [(238, 100), (238, TY + 38)], "mst_*_o", 256, num=2)
        W(d, [(286, TY + 38), (286, 100)], "mst_*_i", 256)
    with d.align(wend="bottom"):
        W(d, [(25, 322), (25, BY)], "translate_req", 105, num=3)
        W(d, [(58, BY), (58, 322)], "translate_ack", 119)
        W(d, [(92, 322), (92, BY)], "mrif_credit_grant_valid", 1)
    # 8: outstanding lists (rows ordered so that the two do not cross each other)
    W(d, [(AR, 250), (380 + S, 250), (380 + S, BY)], "bh2inv_outstanding_rw_list", 256, seg=1)
    W(d, [(AR, 274), (350 + S, 274), (350 + S, BY)], "bh2inv_outstanding_list", 256, num=8, seg=1)
    # 12: events (the event vector of B crosses the outstanding lists of A: two arc jumps)
    W(d, [(AR, 146), (446 + S, 146)], "riscv_hpmevt_intf[0]", 99, num=12)
    J(d, [(378, 250), (378, 274)], [(122, BY), (122, 424 + DB), (378, 424 + DB), (378, 196), (446 + S, 196)],
      "riscv_hpmevt_intf[1]", 99, seg=2, pos=0.25)
    # 13: performance registers (C to F) and counters (F to C)
    with d.align():
        W(d, [(512 + S, BY), (512 + S, 216)], "iohpmctr_counter_r", "64×31", num=13)
        W(d, [(552 + S, 216), (552 + S, BY)], "iohpmctr_counter", "64×31")
        W(d, [(592 + S, BY), (592 + S, 216)], "iohpmevt_*/iocountinh", "31×64")
        W(d, [(632 + S, 216), (632 + S, BY)], "iohpmevt_of", 31)
        W(d, [(670 + S, BY), (670 + S, 216)], "iommu_ipsr_pmip_clr", 1)
    rows = [("ptw_req", 105, 4, "r"), ("ptw_ack", 187, None, "l"), ("ptwreqinfo2_ptw", 840, None, "r"),
            ("fault_rpt", 192, 5, "r"), ("inv_tlbcache_req", 106, 6, "l"), ("inv_tlbcache_ack", 106, None, "r"),
            ("qinfo2_inv", 16, None, "r"), ("csr_ddtp_iommu_mode", 4, 7, "l"), ("csr_fctl_gxl", 1, None, "l"),
            ("multi_hit_check", 1, None, "l"), ("multi_hit_fault", 1, None, "r"),
            ("trans_unit_ecc_err_o", 2, None, "r")]
    with d.align():
        for i, (n, w, num, dr) in enumerate(rows):
            y = 458 + DB + 20 * i
            W(d, [(BR, y), (334 + S, y)] if dr == "r" else [(334 + S, y), (BR, y)], n, w, num=num)
    with d.align():
        W(d, [(30, EY), (30, BY + BH)], "dbg_translate_req", 105, num=11, pos=0.5)
        W(d, [(70, BY + BH), (70, EY)], "dbg_translate_ack", 119)
    with d.align():
        W(d, [(500 + S, BY + BH), (500 + S, EY)], "msg_[pifrn]*_i", 64, num=9)
        W(d, [(534 + S, EY), (534 + S, BY + BH)], "msg_[pifc]*_o", 64)
    with d.align():
        W(d, [(320 + S, EY + 48), (220, EY + 48)], "msg_g*_o", 64, num=10)
        W(d, [(220, EY + 80), (320 + S, EY + 80)], "msg_g*_i", 64)
    with d.align():
        W(d, [(576 + S, EY + 52), (664 + S, EY + 52)], "c2t_t*", 64, num=14)
        W(d, [(664 + S, EY + 92), (576 + S, EY + 92)], "t2c_t*", 64)
    d.key_panel([
        (1, "Device port", "Requests in, responses out"),
        (2, "Memory port", "Requests out, responses in"),
        (3, "Translations", "Requests and their results"),
        (4, "Walks", "Walk requests and walk results"),
        (5, "Fault reports", "Into the Fault FIFO"),
        (6, "TLB invalidations", "To both TLB tiers"),
        (7, "Control and status", "Registers and errors"),
        (8, "Outstanding lists", "Bus tokens in flight"),
        (9, "Link messages", "Of block C, as 64-bit beats"),
        (10, "Debug messages", "Requests, responses"),
        (11, "Debug translations", "Via the TLB Queue"),
        (12, "Performance events", "Event vectors"),
        (13, "Performance registers", "Counter access"),
        (14, "Link", "C2T and T2C channels"),
    ], side="bottom", cols=3, pt=7.5, num_size=8, balance="lines")
    d.save(path)


# ----------------------------------------------------------------------------------- fig-04-03
def atd(path):
    """Landscape: G, APB stage and the D / software tags on the left; H over I; J over K; the PCIe and
    memory tags on the right edge. Full flags of the FIFO writes are not drawn (a valid/ready/payload group
    is named by its payload). Connection 22 crosses connection 26 (H to K and J to I are crossing diagonals
    of the block placement): arc jumps on the connection-22 wires.
    With the key panel under the drawing the figure prints smaller and its text is relatively larger, so
    the blocks were widened and the store boxes made SH tall (two text lines with padding); the gaps that
    carry rotated wire names (H to I, APB column) were kept long enough for the names."""
    GR = 330                                   # right edge of G
    HX = GR + 186                              # left edge of H and I
    HR = HX + 344                              # right edge of H
    IR_ = HX + 400                             # right edge of I
    KX = IR_ + 140                             # left edge of K
    JX = KX + 20                               # left edge of J
    JR = KX + 244                              # right edge of J and K
    BX = JR + 190                              # PCIe and memory bars
    SH = 38                                    # height of a two-line store box
    P = SH + 4                                 # row pitch of the store boxes
    Y0 = 90                                    # first store row of H (under its name chip)
    HB = Y0 + 6 * P + 2                        # bottom of H
    IT = HB + 150                              # top of I: room for the rotated names of connections 20, 21
    KT = IT - 8                                # top of K
    IP = P + 7                                 # row pitch of the stores of I (I is as tall as K)
    IB = IT + 56 + 3 * IP + SH + 9             # bottom of I and K: room for the 10 wires of connection 27
    JB = 220                                   # bottom of J
    GB = 320                                   # bottom of G
    d = DK(BX + 30, IB + 6)
    TAG = dict(fill=TAG_FILL, stroke=TAG_STROKE, size=7.5, weight="normal")
    d.tag(40, 46, 184, 30, "ACD: Link Interface (D)")
    d.tag(20, IB - 42, 136, 30, "Software (APB)")
    d.vbar(BX, 40, 26, 186, "PCIe Root Complex (ATS port)", **TAG)
    d.vbar(BX, KT - 34, 26, IB - KT + 34, "Memory Interconnect (table-walk port)", **TAG)
    d.block(40, 444, 100, 46, "APB Front\nEnd", size=8)
    # G
    IR(d, 40, 192, GR - 40, GB - 192, "ACD Link (G)", "G")
    d.store(48, 218, 134, SH, "ACD Command FIFO", depth="16 × 128, flops", size=7)
    d.store(190, 218, 132, SH, "Walk Result FIFO", depth="16 × 320, flops", size=7)
    CL(d, 115, 288, "ACD-Link\nSlice")
    CL(d, 256, 288, "Fault Record\nAssembly")
    # H (two columns, in walk order)
    IR(d, HX, 58, HR - HX, HB - 58, "Table Walk (H)", "H")
    hx = (HX + 8, HX + 176)
    hy = [(0, 0, "s", "CDW Request FIFO", "16 × 128"), (1, 0, "s", "ATS Request FIFO", "16 × 192"),
          (0, 1, "s", "Page Request FIFO", "16 × 128"), (1, 1, "c", "CDW", None),
          (0, 2, "s", "DDTC / PDTC", "8 + 88 entries each"), (1, 2, "s", "PTW Request FIFO", "16 × 465, flops"),
          (0, 3, "c", "PTW", None), (1, 3, "s", "S1PTC / S2PTC", "32 + 296 entries each"),
          (0, 4, "s", "Invalidation Engine", "4 entries"), (1, 4, "s", "ATD HPM", "31 × 64 + cycles, flops"),
          (0, 5, "s", "Walk Slice", "flops")]
    for c, r, kind, n, dp in hy:
        y = Y0 + P * r
        if kind == "s":
            d.store(hx[c], y, 160, SH, n, depth=dp, size=7)
        else:
            CL(d, hx[c] + 80, y + SH / 2, n, size=9, weight="bold")
    # I (its name chip at the right of the top edge, clear of the wires from H and J)
    IR(d, HX, IT, IR_ - HX, IB - IT, "Software\nInterface (I)", "I", cx=IR_ - 74)
    IY = IT + 56                               # first store row of I (under its name chip)
    d.store(HX + 8, IY, 188, SH, "Queue Slice", depth="flops", size=7)
    d.store(HX + 204, IY, 188, SH, "CQ", depth="DVM FIFO 16 × 128", size=7)
    d.store(HX + 8, IY + IP, 188, SH, "FQ", depth="3 × 16 × 256", size=7)
    d.store(HX + 204, IY + IP, 188, SH, "PQ", depth="16 × 128", size=7)
    d.store(HX + 8, IY + 2 * IP, 384, SH, "MSI Engine", depth="IOFENCE FIFO 8 × 88, A/D FIFO 16 × 61", size=7)
    d.store(HX + 8, IY + 3 * IP, 384, SH, "MSI Configuration Table (in the registers)", depth="16 entries, flops",
            size=7)
    # J
    IR(d, JX, 58, JR - JX, JB - 58, "ATS Link (J)", "J")
    for k, (n, dp) in enumerate([("Resp.", "16×114"), ("Fault", "8×16"), ("Inval.", "8×128"), ("Page Resp.", "8×80")]):
        d.store(JX + 10 + 106 * (k % 2), 92 + 42 * (k // 2), 96, SH, n, depth=dp, size=7)
    CL(d, (JX + JR) / 2, 198, "Receiver / Sender")
    # K
    IR(d, KX, KT, JR - KX, IB - KT, "Table-Walk Port\nArbiter (K)", "K", cx=KX + 84)
    for k, n in enumerate(["RD ARB (3 to 1)", "AW ARB (4 to 1)", "W ARB (4 to 1)"]):
        d.mux(KX + 22 + 56 * k, KT + 60, 34, 110, n, out="right", size=7)
    d.store(KX + 8, IB - SH - 8, JR - KX - 16, SH, "Response Routers", depth="2 × (8 + 8) entries, flops", size=7)

    # 14, 15: link to the ACD, software port
    with d.align():
        W(d, [(80, 76), (80, 192)], "atd_c2t_r*", 64, num=14)
        W(d, [(160, 192), (160, 76)], "atd_t2c_t*", 64)
    with d.align():
        W(d, [(70, IB - 42), (70, 490)], "iommu_p*_i", 32, num=15)
        W(d, [(120, 490), (120, IB - 42)], "iommu_p*_o", 32)
    # APB stage to G, H and I
    with d.align():
        W(d, [(70, 444), (70, GB)], "iommu_apb_*", 32)
        W(d, [(120, GB), (120, 444)], "tc_apb_*", 32)
    W(d, [(40, 456), (24, 456), (24, 38), (HX + 16, 38), (HX + 16, 58)], "iommu_apb_*", 32, seg=2, pos=0.45)
    W(d, [(HX + 40, 58), (HX + 40, 14), (6, 14), (6, 478), (40, 478)], "tw_apb_*", 32, seg=1, pos=0.55)
    W(d, [(140, 456), (188, 456), (188, IB - 70), (HX, IB - 70)], "iommu_apb_*", 32, seg=2)
    W(d, [(HX, IB - 44), (170, IB - 44), (170, 478), (140, 478)], "sw_apb_*", 32, seg=0)
    # 16, 17: G to H
    gh = [("cdw_rfifo_wdata", 128, 16, "r"), ("ptw_wfifo_wdata", 320, None, "l"),
          ("atd_hpm*", "2×64×31+31", None, "l"), ("atd_iocntovf", 32, 17, "l"), ("atd_pmip_clr", 1, None, "l")]
    with d.align(widths="consumer"):
        for i, (n, w, num, dr) in enumerate(gh):
            y = 210 + 24 * i
            W(d, [(GR, y), (HX, y)] if dr == "r" else [(HX, y), (GR, y)], n, w, num=num,
              pos=0.42 if dr == "r" else 0.36)
    # 18, 19: G to I (out of the bottom of G, into the left side of I)
    gi = [("acd_fq_record", 256, 18, "d"), ("atd_ipsr_pmip", 1, None, "d"),
          ("cq_acd_fifo_din", 128, 19, "u"), ("cq_acd_fence_ready", 1, None, "d"), ("cq_acd_dvm_ready", 1, None, "d")]
    for i, (n, w, num, dr) in enumerate(gi):
        x, y = 196 + 30 * i, IT + 110 - 20 * i
        pts = [(x, GB), (x, y), (HX, y)]
        W(d, pts if dr == "d" else pts[::-1], n, w, num=num, seg=1 if dr == "d" else 0, pos=0.55)
    # 23, 24: H to J
    hj = [("ats_req_wdata", 192, 23, "l"), ("pri_req_wdata", 128, None, "l"), ("ats_resp_wdata", 114, 24, "r"),
          ("ats_fault_record", 16, None, "r"), ("pri_resp_wdata", 80, None, "r")]
    with d.align():
        for i, (n, w, num, dr) in enumerate(hj):
            y = 78 + 26 * i
            W(d, [(HR, y), (JX, y)] if dr == "r" else [(JX, y), (HR, y)], n, w, num=num,
              pos=0.4)
    # 20, 21: H to I
    hi = [("cq_atd_fifo_din", 128, 20, "u"), ("cq_atd_fence_valid", 1, None, "u"), ("cq_atd_fence_ready", 1, None, "d"),
          ("cdw_fq_record", 256, 21, "d"), ("ptw_fq_record", 256, None, "d"), ("pq_pri_wdata", 128, None, "d"),
          ("up_ad_w*", 61, None, "d")]
    with d.align(wend="bottom", fallback=False):
        for i, (n, w, num, dr) in enumerate(hi):
            x = HX + 18 + 32 * i
            W(d, [(x, HB), (x, IT)] if dr == "d" else [(x, IT), (x, HB)], n, w, num=num,
              pos=None if dr == "d" else 0.53)
    # 26: H to K (out of the right side of H, into the top of K)
    # the two request wires are the outer ones: their width numbers, at the K end, need room to their right
    hk = [("cdw_ar*", 56, 26, "d", JR - 4), ("ptw_ar*/aw*/w*", 256, None, "d", JR - 38), ("cdw_r*", 256, None, "u", JR - 56),
          ("ptw_r*/b*", 256, None, "u", JR - 74)]
    YK = [JB + 22 + 24 * i for i in range(len(hk))]
    LX = HR + 64                               # x of the names on these rows
    with d.align(widths=None):
        for i, (n, w, num, dr, x) in enumerate(hk):
            y = YK[i]
            if dr == "d":
                W(d, [(HR, y), (x, y), (x, KT)], n, w, num=num, seg=0, pos=(LX - HR) / (x - HR))
            else:
                W(d, [(x, KT), (x, y), (HR, y)], n, w, num=num, seg=1, pos=(x - LX) / (x - HR))
    # 22: I to J (out of the bottom of J, into the top of I); arc jumps over connection 26
    ji = [("cq_acd_fifo_din", 128, 22, "u"), ("cq_atd_fence_valid", 1, None, "u"), ("cq_atc_fence_ready", 1, None, "d")]
    for i, (n, w, num, dr) in enumerate(ji):
        xj, xi, yy = JX + 12 + 26 * i, HX + 250 + 22 * i, HB + 30 + 24 * i
        pts = [(xj, JB), (xj, yy), (xi, yy), (xi, IT)]
        J(d, [(xj, y) for y in YK], pts if dr == "d" else pts[::-1], n, w, num=num, seg=1, pos=0.5)
    # 25: ATS port
    with d.align():
        W(d, [(BX, 100), (JR, 100)], "atd_r2t_r*", 64, num=25)
        W(d, [(JR, 164), (BX, 164)], "atd_t2r_t*", 64)
    # 27: I to K
    ik = [("cq_ar*", 56, 27, "r"), ("cq_r*", 256, None, "l"), ("fq_aw*/w*", 256, None, "r"), ("fq_b*", 4, None, "l"),
          ("pq_aw*/w*", 256, None, "r"), ("pq_b*", 4, None, "l"), ("msi_aw*/w*", 256, None, "r"),
          ("msi_b*", 4, None, "l"), ("cq_ac*", 52, None, "l"), ("cq_cr*", 5, None, "r")]
    with d.align(widths="consumer"):
        for i, (n, w, num, dr) in enumerate(ik):
            y = IT + 19 + 25 * i                   # wide pitch: the ten parallel wires are not crowded
            W(d, [(IR_, y), (KX, y)] if dr == "r" else [(KX, y), (IR_, y)], n, w, num=num)
    # 28: table-walk port
    with d.align():
        W(d, [(JR, KT + 30), (BX, KT + 30)], "atd_ace5_ar*/aw*/w*", 256)
        W(d, [(BX, KT + 80), (JR, KT + 80)], "atd_ace5_r*/b*", 256)
        W(d, [(BX, KT + 130), (JR, KT + 130)], "atd_ace5_ac*", 52, num=28)
        W(d, [(JR, KT + 180), (BX, KT + 180)], "atd_ace5_cr*", 5)
    d.key_panel([
        (14, "Link", "C2T and T2C channels"),
        (15, "Register port", "Software accesses"),
        (16, "Walks", "Requests and results"),
        (17, "Counters", "ATD counter values"),
        (18, "Faults", "Records and interrupt"),
        (19, "ACD commands", "With completions"),
        (20, "Cache invalidations", "With fences"),
        (21, "Walk records", "Faults, PRI, A bits"),
        (22, "ATS commands", "With synchronisation"),
        (23, "ATS and page requests", "Into the CDW"),
        (24, "ATS responses", "With page responses"),
        (25, "ATS port", "DTI-ATS channels"),
        (26, "Walk accesses", "Of the Table Walk"),
        (27, "Queue accesses", "CQ, FQ, PQ and MSIs"),
        (28, "Table-walk port", "Read, write and snoop"),
    ], side="bottom", cols=5, pt=7.2, num_size=8)
    d.save(path)


if __name__ == "__main__":
    OUT = os.path.join(HERE, "..", "ch04")
    os.makedirs(OUT, exist_ok=True)
    build(context, os.path.join(OUT, "fig-04-01-context.svg"), pdfwidth=0.99)
    build(acd, os.path.join(OUT, "fig-04-02-acd.svg"))
    build(atd, os.path.join(OUT, "fig-04-03-atd.svg"), landscape=True)

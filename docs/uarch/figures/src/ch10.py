"""Chapter 10 and 11 figures: cache organisation (common to all caches) and invalidation paths.

Signal-level style: every connection carries its RTL signal name and its width.
"""
import os
from svgdiag import Diagram, TAG_FILL, TAG_STROKE
from keypanel import KeyMixin, build
from keyfit import KeyFit

HERE = os.path.dirname(os.path.abspath(__file__))
W = dict()
KEY_ROWH = 15


class DK(KeyFit, KeyMixin, Diagram):
    """Diagram with the key panel (call-outs explained inside the figure, rule 6.7)."""

    def key_at(self, entries, x, y, w, **kw):
        """Key panel as a band of width w whose top-left corner is (x, y), for example beside a parameter
        table under the frame. key_panel() places a bottom band under the bounding box of the drawing: it
        is handed a zero-height box ending one panel gap above y instead."""
        import keypanel
        gap = kw.get("gap_pt", keypanel.GAP_PT) / self.real_scale
        orig = keypanel.svg_bbox
        keypanel.svg_bbox = lambda _svg: (x, y - gap, w, 0.0)
        try:
            return self.key(entries, side="bottom", **kw)
        finally:
            keypanel.svg_bbox = orig


def buses(d):
    """Draw every connection of 32 bits or more as a 2 px bus."""
    import re
    orig = d.wire

    def wire(pts, name=None, width=None, **k):
        if "bus" not in k:
            k["bus"] = any(int(v) >= 32 for v in re.findall(r"\d+", str(width or "")))
        if width is not None and "width_at" not in k and abs(pts[-1][1] - pts[-2][1]) < 0.5:
            # keep the width number on a horizontal wire clear of the box it enters
            k["width_at"] = max(14, len(str(width)) * 4.7 * Diagram.FS / 1.5 + 6)
        return orig(pts, name, width, **k)
    d.wire = wire
    return d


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
                sg = 1 if bx > ax else -1
                d += f" L{hx - sg * r:.1f},{hy:.1f} A{r},{r} 0 0 {1 if sg > 0 else 0} {hx + sg * r:.1f},{hy:.1f}"
            else:
                sg = 1 if by > ay else -1
                d += f" L{hx:.1f},{hy - sg * r:.1f} A{r},{r} 0 0 {0 if sg > 0 else 1} {hx:.1f},{hy + sg * r:.1f}"
        d += f" L{bx:.1f},{by:.1f}"
    return d


def jwire(d, hops, pts, *a, **k):
    """d.wire() with arc jumps at the given crossing points (the draw.io edge already uses jumpStyle=arc)."""
    n0 = len(d.items)
    d.wire(pts, *a, **k)
    key = f'<path d="{_plain(pts)}"'
    for i in range(n0, len(d.items)):
        if d.items[i].startswith(key):
            d.items[i] = d.items[i].replace(_plain(pts), _arc(pts, hops), 1)
            break


def frame(d, x, y, w, h, title):
    """Black frame of the drawn block, with its name above the top-left corner."""
    d.block(x, y, w, h, "", fill="#ffffff")
    d._frames.append((x, y, w, h, title))
    d.label(x + 2, y - 5, title, size=10, anchor="start", weight="bold")



def atd_cache(path):
    """Cache organisation, drawn for the S1PTC (iommu_atd_s1ptc_wrap) with the widths of the LITE configuration.

    The frame is the cache as its neighbours see it: the Multi-Update block splits each 64-byte PTE line of
    the PTW into single-PTE updates (iommu_atd_ptc_multiupdate, a 2-state FSM), and the lookup result is
    returned as a 64-byte line. Micro TLB fills come only from level-0 Main TLB hits (s1ptc_top.sv:276-279).
    Result mux: the Main TLB result goes first (mtlb_lookup_ack_valid_demux[0], s1ptc_top.sv:266-306).
    Bank RAM ports: address from Write when Write uses the RAM, else from Read (mtlb_bank.sv:246-260);
    SECDED encoders and decoders sit at the RAM ports (mtlb_bank.sv:263-340).

    Clock-cycle lines (flop boundaries, from the RTL; single-cycle division only): through flops on the two
    registered outputs of the Micro TLB (entry lookup results and the registered miss request,
    micro_tlb_entry.sv:173-205, micro_tlb.sv:353-357), and after each of the four stages of the bank
    pipeline (Read also marks the SRAM read latency; the line stops at the RAM). None through the cabins
    (state machines) or the Multi-Update block (state machine)."""
    G = 40                                   # extra width of the Level 0 group: room for the arbiter inputs
    E = 18                                   # room right of the Level 0 group for the stack of Levels 1 to 4
    d = buses(DK(1220 + G + E, 690))
    # ------------------------------------------------------------------ rows (y)
    YLQ, YFL, YML = 62, 86, 110              # lookup request, fill, Main TLB result (Lookup Cabins side)
    YFA, YMA, YRS = 272, 300, 286            # result-mux inputs and output
    YUR, YUA = 384, 428                      # walker update and its acknowledge (frame edge)
    YIR, YIM, YIA = 486, 504, 522            # invalidation request, Micro TLB invalidation, acknowledge
    # ------------------------------------------------------------------ neighbours
    tip = d.bracket(86, YLQ - 4, YUA + 4, opens="right")
    d.tag(0, tip[1] - 20, 64, 40, "PTW", size=8.5)
    tip = d.bracket(86, YIR - 4, YIA + 4, opens="right")
    d.tag(0, tip[1] - 20, 76, 40, "Invalidation\nEngine", size=8)

    frame(d, 98, 24, 1132 + G + E, 532, "ATD cache (drawn for the S1PTC, widths of the LITE configuration)")
    # ------------------------------------------------------------------ Micro TLB, result mux, Multi-Update
    MX, MW = 310, 124
    d.store(MX, 48, MW, 70, "Micro TLB", sub="32 entries,\nfully associative\n(flops)", size=8)
    XI, XA, XF = MX + 36, MX + 72, MX + 108  # Micro TLB invalidation, hit result, refill
    d.mux(270, 258, 16, 56, "", out="left")
    d.label(278, 330, "Main TLB\nresult first", size=6.5, style="italic")
    d.block(234, 364, 100, 76, "Multi-Update", sub="2-state FSM,\nup to 8 PTEs\nper line", size=8)
    d.label(100, YRS + 24, "65-bit result placed in\na 64-byte PTE line", size=6.5, style="italic", anchor="start")

    # ------------------------------------------------------------------ Main TLB
    CX = 632                      # left edge of the cabin column
    C = CX + 100                  # right edge of the cabins
    d.region(466, 32, 754 + G + E, 516, "Main TLB", at="right")
    d.store(CX, 50, 100, 72, "Lookup Cabins", sub="2 entries\n(flops)", size=8)
    d.cloud(476, 196, None, None, "Update arbiter\n(refill first)", size=7.5)
    d.store(CX, 392, 100, 56, "Update Cabins", sub="2 entries\n(flops)", size=8)
    d.store(CX, 470, 100, 64, "Invalidation\nCabins", sub="2 entries\n(flops)", size=8)

    # Level 0 group: bank arbiter, 4-stage pipeline, RAM-port address mux, RAMs
    # Levels 1 to 4: four groups built like Level 0 and wired to the same cabin requests and responses,
    # drawn as an offset stack behind the Level 0 group (rule 8.3) rather than as a separate box
    import svgdiag as _S
    for i in range(4, 0, -1):
        d.rect(806 + i * 4, 96 - i * 4, 404 + G, 360, fill="#ffffff", stroke=_S.NESTED_STROKE, sw=_S.NESTED_SW)
    d.region(806, 96, 404 + G, 360, "Level 0 Group (2 banks)", at="left")
    AX = 820 + G                  # bank arbiter: its three input widths sit between the region edge and it
    d.mux(AX, 140, 26, 90, "Bank arbiter", out="right", size=7.5 * d.k(7.5))
    d.label(802 + G, 250, "round robin over\nthe cabins of each\nkind, then update >\ninvalidation >\nlookup",
            size=6.5, style="italic", anchor="start")
    px, rw, py, ph = 920 + G, 8, 160, 34
    PW = [58, 50, 48, 66]         # stage widths: "Response" needs the widest box
    sx = [px + sum(PW[:i]) + i * rw for i in range(4)]
    for x0, pw, s_ in zip(sx, PW, ["Read", "Match", "Write", "Response"]):
        d.block(x0, py, pw, ph, s_, size=7.5, weight="normal")
        d.flop(x0 + pw + rw / 2, py + ph / 2, w=rw, h=ph)
    pw = PW[3]
    PE = sx[3] + pw + rw          # right end of the pipeline
    d.label((px + PE) / 2, py - 30, "4-stage pipeline (per bank)", size=7.5, style="italic")
    RY, RH = 356, 84
    YW = 232                      # Write-stage address run, under the pipeline
    AM = (sx[0] + 2, RY - 18, 48)  # RAM-port address mux (x, y, w), on the RAM's top edge
    d.mux(AM[0], AM[1], AM[2], 18, "", out="down")
    d.label(AM[0] - 4, AM[1] + 4, "Write\nfirst", size=6.5, style="italic", anchor="end")
    d.store(px, RY, sx[3] + pw - px, RH, "Tag RAM 16 x 106,\nData RAM 16 x 62",
            sub="per way (8 ways); PLRU RAM 16 x 7\nper bank; single-port SRAM,\nSECDED at the RAM ports", size=8)
    d.label(1182 + G, 474, "Stacked behind: Level 1 to Level 4 Groups,\nbuilt and connected like Level 0",
            size=7, style="italic", anchor="end")

    # 1 lookups
    d.wire([(86, YLQ), (MX, YLQ)], "lookup_req_*", 90, num=1, **W)
    # 7 results
    d.wire([(270, YRS), (86, YRS)], "lookup_ack_*", 582, num=7, **W)
    d.wire([(XA, 118), (XA, YFA), (286, YFA)], "ftlb_lookup_ack_o", 65, num=7, seg=0, pos=0.62, width_at=24, **W)
    d.flop(XA, 140, horizontal_wire=False)
    d.wire([(CX, YML), (440, YML), (440, YMA), (286, YMA)], "mtlb_lookup_ack_o", 154, num=7, seg=1, pos=0.67,
           width_at=24, **W)
    # 2 micro misses (registered request)
    d.wire([(MX + MW, YLQ), (CX, YLQ)], "ftlb_mtlb_lookup_req_o", 90, num=2, width_at=20, pos=0.49, **W)
    d.flop(MX + MW + 7, YLQ)
    # 6 fills (level-0 hits only)
    d.wire([(CX, YFL), (MX + MW, YFL)], "ftlb_mtlb_update_req_i", 154, num=6, pos=0.405, width_at=8, **W)
    # 3 updates and refills
    with d.align():
        d.wire([(86, YUR), (234, YUR)], "update_req_*", 671, num=3, **W)
        d.wire([(234, YUA), (86, YUA)], "update_ack_idx_o", 1, num=3, pos=0.44, width_at=9, **W)
    d.wire([(334, YUR), (520, YUR), (520, 244)], "tc_update_req_o", 154, num=3, seg=1, **W)
    d.wire([(CX, YUA - 6), (334, YUA - 6)], "tc_update_ack_o", 154, num=3, pos=0.33, **W)
    jwire(d, [(440, 172)], [(XF, 118), (XF, 172), (604, 172), (604, 196)], "ftlb_mtlb_refill_req_o", 154, num=3,
          seg=1, pos=0.6, **W)
    d.wire([(597, 220), (648, 220), (648, 392)], "upd_update_req_i", 154, seg=1, **W)
    # 4 invalidations
    with d.align():
        d.wire([(86, YIR), (CX, YIR)], "invalid_req_*", 103, num=4, pos=0.64, width_at=34, **W)
        d.wire([(CX, YIA), (86, YIA)], "invalid_ack_idx_o", 2, num=4, pos=0.41, **W)
    jwire(d, [(XI, YIR), (XI, YUA - 6), (XI, YUR), (XI, YMA), (XI, YFA)],
          [(CX, YIM), (XI, YIM), (XI, 118)], "mtlb_invalid_req_o", 103, num=4, seg=1, pos=0.84, **W)
    # 5 bank requests and responses
    d.wire([(C, 90), (752, 90), (752, 158), (AX, 158)], "lkp_req_i", 190, num=5, seg=1, **W)
    d.wire([(C, 404), (768, 404), (768, 184), (AX, 184)], "upd_req_i", 318, num=5, seg=1, pos=0.3, **W)
    d.wire([(C, 482), (788, 482), (788, 210), (AX, 210)], "inv_req_i", 218, num=5, seg=1, pos=0.36, width_at=22, **W)
    # the width of bank_req_i is written under the wire: above it, the name and the width would not both fit
    # between the arbiter and the Read stage at 7 pt
    d.wire([(AX + 26, py + ph / 2), (px, py + ph / 2)], "bank_req_i", None, pos=0.45, **W)
    d.line([(px - 11, py + ph / 2 + 4), (px - 5, py + ph / 2 - 4)], arrow=None, sw=0.8, jump=False)
    d.text(px - 12, py + ph / 2 + 12, "372", size=6, anchor="end")
    d.wire([(PE, py + 6), (1178 + G, py + 6), (1178 + G, 64), (C, 64)], "lkp_ack_o", 310, num=5, seg=2, pos=0.33, **W)
    jwire(d, [(788, 446)], [(PE, py + 28), (1190 + G, py + 28), (1190 + G, 446), (C, 446)], "upd_ack_o", 308, num=5, seg=1,
          pos=0.55, **W)
    d.wire([(PE, py + 17), (1202 + G, py + 17), (1202 + G, 524), (C, 524)], "inv_ack_o", 206, num=5, seg=2, pos=0.55, **W)
    # pipeline <-> RAMs: addresses from Read and from Write through the RAM-port mux, tag and PLRU data to
    # Match, write data from Write, data of the hit way to Response
    d.wire([(sx[0] + 4, py + ph), (sx[0] + 4, AM[1])], "rd0_*addr_o", 68, **W)
    jwire(d, [(sx[1] + 26, YW)], [(sx[2] + 10, py + ph), (sx[2] + 10, YW), (sx[0] + 31, YW), (sx[0] + 31, AM[1])],
          "wr2_*addr_o", 68, seg=2, **W)
    with d.align(widths="consumer"):
        d.wire([(sx[1] + 26, RY), (sx[1] + 26, py + ph)], "{t,u}ram_rdata_i", 791, pos=0.42, **W)
        d.wire([(sx[2] + 36, py + ph), (sx[2] + 36, RY)], "{t,d,u}ram_wdata_o", 1231, pos=0.6, **W)
        d.wire([(sx[3] + 26, RY), (sx[3] + 26, py + ph)], "dram_rdata_i", 440, **W)

    # clock-cycle lines (flop boundaries)
    # single-cycle division only: lines where the next line is exactly one cycle away
    d.cycle_cut(MX + MW + 7, YLQ - 8, YLQ + 8, ext=8)                  # registered miss request
    d.cycle_cut(140, XA - 5, XA + 5, vertical=False, ext=8)            # registered hit results
    # no line through the cabins: each cabin is a state machine that holds its request until the banks
    # answer (cs/ns, iommu_atd_ptc_mtlb_lkp_cabin.sv:128-133)
    cx = [x0 + w_ + rw / 2 for x0, w_ in zip(sx, PW)]
    d.cycle_cut(cx[0], py, RY - 16)                    # Read register; RAM read latency (stops at the RAM)
    d.cycle_cut(cx[1], py, py + ph)                    # Match register
    # Write and Response registers: the Write registers load in the first cycle in which a request is in
    # Write; after a RAM access Write only keeps the NEXT request out for one more cycle (do_ram_write_cnt /
    # do_ram_read_cnt, iommu_atd_ptc_mtlb_bank_wr2.sv), so every request moves on after exactly one cycle
    # (confirmed on the trace of a Main TLB hit and of an update)
    d.cycle_cut(cx[2], py, py + ph)                    # Write register
    d.cycle_cut(cx[3], py, py + ph)                    # Response (acknowledgement) register

    # parameter table and key side by side under the frame (the key no longer spans the height of the figure)
    TW = [44, 196, 162, 168, 232]
    tb = d.param_table(4, 574, TW, [
        ["S.No.", "Parameter", "LITE", "Default", "Description"],
        ["1", "Level 0 (banks x sets x ways)", "2 x 16 x 8", "16 x 16 x 32", "Level-0 group of the S1PTC"],
        ["2", "Levels 1 to 4", "2x4x2, 2x2x2, 2x2x2, 2x2x2", "8x8x16, 4x4x8, 2x2x4, 2x2x2", "Sizes of the other groups"],
        ["3", "Request index, invalidation index", "1, 2", "3, 4", "Index buses grow by the difference"],
        ["4", "PLRU RAM width", "7", "31", "Tree-PLRU bits per set (ways - 1)"],
        ["5", "Cabins of each kind", "2", "2", "Lookup, update, invalidation cabins"],
    ], rowh=KEY_ROWH)
    kx = tb.x + tb.w + 18
    d.key_at([
        (1, "Lookups", "First to the Micro TLB."),
        (2, "Micro TLB misses", "On to the lookup cabins."),
        (3, "Updates", "Walker entries and Micro TLB victims."),
        (4, "Invalidations", "To the cabins, then the Micro TLB."),
        (5, "Bank traffic", "Cabin requests to the banks, and back."),
        (6, "Fills", "Main TLB hits into the Micro TLB."),
        (7, "Results", "Back to the requester."),
    ], kx, tb.y, 98 + 1132 + G + E - kx, cols=2, pt=7.5, balance="lines")
    d.save(path)


def invalidation(path):
    """Invalidation paths in the ATD and the ACD (widths of the LITE configuration).

    ATD: the CQ sends each command to the invalidation engine, to the ATS Link (with the fence request as
    the SYNC trigger, cq_atd_fence_valid = ats_sync_req_i, iommu_atd.sv:537-538) and to the ATD Command
    FIFO; the Link receiver returns the acknowledgements and the invalidation token that limits the
    commands in flight (atd_c2t_inv_tok, a 1-bit wire, iommu_atd_tc.sv:100; iommu_atd_t2c.sv:238).
    ACD: the invalidation entries reach the Main TLB through a 2-input fixed-priority arbiter in which the
    internal invalidations of the TLB Queue win (U_entry_invalid_req_arb, iommu_acd_tlb_wrap.sv:366-389).
    qinfo2_inv_i is not drawn: the entries never read it (iommu_acd_inv_entry.sv:96-119 commented out).

    Clock-cycle lines (flop boundaries, from the RTL; single-cycle division only): flops on the four
    registered outputs of the Link receiver (iommu_atd_c2t.sv:133-166) and on the registered output of the
    walk-result filter. The Link receiver itself is a state machine and gets no line; engines, entries and
    cabins run by state machines get no line."""
    d = buses(DK(1280, 649))
    d.vbar(0, 40, 24, 600, "Command Queue", fill=TAG_FILL, stroke=TAG_STROKE, weight="normal")

    # ---------------- ATD ----------------
    frame(d, 30, 30, 638, 612, "ATD")
    X = 200                                   # left edge of the ATD blocks
    d.store(X, 58, 145, 106, "Invalidation Engine", sub="4 entries (LITE),\n16 (default)\n(flops)", size=8.5)
    CA = 510                                  # left edge of the ATD caches
    d.store(CA, 58, 150, 106, "ATD caches", sub="DDTC, PDTC,\nS1PTC, S2PTC\n(Invalidation Cabins)", size=8.5, n=4)
    for i, t in enumerate(["inv_req_* = inv_req_idx (2), inv_req_type (2),",
                           "inv_req_dv_gv (1), inv_req_did_gscid (24),",
                           "inv_req_pscv (1), inv_req_pid_pscid (20),",
                           "inv_req_av (1), inv_req_addr (52)"]):
        d.label(345, 198 + 11.5 * d.k(6.5) * i, t, size=6.5, anchor="start")
    d.tag(X, 206, 110, 70, "ATS Link", size=8.5)

    # 1 ATD invalidations
    with d.align():
        d.wire([(24, 76), (X, 76)], "cq_atd_fifo_din", 128, num=1, **W)
        d.wire([(24, 100), (X, 100)], "cq_atd_fence_valid", 1, num=1, **W)
        d.wire([(X, 124), (24, 124)], "cq_atd_fifo_full", 1, num=1, width_at=22, pos=0.4, **W)
    # 2 cache broadcasts (a wide pitch: the three return widths at the engine are not stacked)
    with d.align(widths="consumer"):
        d.wire([(X + 145, 70), (CA, 70)], "inv_req_valid", 4, num=2, **W)
        d.wire([(X + 145, 92), (CA, 92)], "inv_req_*", 103, num=2, bus=True, **W)
        d.wire([(CA, 114), (X + 145, 114)], "inv_req_ready", 4, num=2, **W)
        d.wire([(CA, 136), (X + 145, 136)], "inv_ack_valid", 4, num=2, **W)
        d.wire([(CA, 158), (X + 145, 158)], "inv_ack_idx", "4x2", num=2, **W)
    # 3 fence ready
    d.wire([(234, 164), (234, 182), (24, 182)], "cq_atd_fence_ready", 1, num=3, seg=1, width_at=22, **W)
    # commands and the fence (synchronisation) request also to the ATS Link
    with d.align():
        d.wire([(24, 222), (X, 222)], "cq_acd_fifo_din", 128, **W)
        d.wire([(24, 242), (X, 242)], "cq_atd_fence_valid", 1, **W)
        d.wire([(X, 262), (24, 262)], "cq_ats_fifo_full", 1, width_at=22, **W)

    d.region(184, 290, 476, 302, "ACD Link")
    d.store(X, 318, 145, 56, "ACD Command FIFO", sub="16 x 128 (flops)", size=8.5)
    d.block(X, 518, 145, 56, "Link receiver", sub="(INV_ACK, FENCE_ACK)", size=8.5)
    LB = 700                                  # left edge of the ACD Link-interface bar
    # 4 ACD commands
    with d.align():
        d.wire([(24, 332), (X, 332)], "cq_acd_fifo_din", 128, num=4, width_at=24, **W)
        d.wire([(X, 360), (24, 360)], "cq_acd_fifo_full", 1, num=4, width_at=22, **W)
    d.wire([(X + 145, 346), (LB, 346)], "atd_t2c_tdata_o", 64, num=4, **W)
    # 7 acknowledgements and the invalidation token (all four outputs of the Link receiver are registers)
    d.wire([(LB, 546), (X + 145, 546)], "atd_c2t_rdata_i", 64, num=7, **W)
    with d.align():
        d.wire([(224, 518), (224, 374)], "atd_c2t_cq_ack", 1, num=7, pos=0.5, **W)
        d.wire([(284, 518), (284, 374)], "atd_c2t_inv_tok", 1, num=7, pos=0.5, **W)
    with d.align():
        d.wire([(X, 532), (24, 532)], "cq_acd_fence_ready", 1, num=7, width_at=150, pos=0.56, **W)
        d.wire([(X, 560), (24, 560)], "cq_acd_dvm_ready", 1, num=7, width_at=150, pos=0.56, **W)
    for fx_, fy_ in ((224, 509), (284, 509)):
        d.flop(fx_, fy_, horizontal_wire=False)
    for fy_ in (532, 560):
        d.flop(X - 8, fy_)

    # ---------------- ACD ----------------
    A = 676
    frame(d, A, 30, 504, 612, "ACD")
    d.vbar(LB, 60, 20, 572, "Link Interface", size=8)
    EX, EW = 840, 130                         # invalidation entries
    d.store(EX, 56, EW, 92, "Invalidation\nEntries", sub="2 entries (LITE),\n4 (default)\n(flops)", size=8.5)
    TX = 1200                                 # neighbour tags on the right
    d.tag(TX, 66, 76, 60, "Bus Handler", size=8)
    d.tag(TX, 262, 76, 36, "TLB Queue", size=8)
    d.tag(TX, 588, 76, 32, "TLB Queue", size=8)
    d.wire([(LB + 20, 76), (EX, 76)], "msg_wdata_i", 64, num=4, **W)
    d.wire([(EX, 128), (LB + 20, 128)], "msg_idata_o", 64, num=7, pos=0.40, width_at=9, **W)
    # fence dependencies
    with d.align():
        d.wire([(TX, 84), (EX + EW, 84)], "bh2inv_outstanding_list_i", 256, **W)
        d.wire([(TX, 110), (EX + EW, 110)], "bh2inv_outstanding_rw_list_i", 256, **W)
    # 5 TLB invalidations: fixed-priority arbiter (TLB Queue first) on the Main TLB input
    MA = (905, 300, 60, 24)                   # arbiter (x, y, w, h), its output edge on the Main TLB
    d.mux(*MA, "", out="down")
    d.label(MA[0] + MA[2] + 4, MA[1] + 16, "TLB Queue first", size=6.5, style="italic", anchor="start")
    d.store(870, MA[1] + MA[3], 130, 46, "Main TLB", sub="Invalidation Cabins", size=8.5)
    d.store(890, 516, 110, 40, "Micro TLB", sub="(flops)", size=8.5)
    d.wire([(920, 148), (920, MA[1])], "inv_tlbcache_req_o", 106, num=5, **W)
    d.wire([(TX, 280), (955, 280), (955, MA[1])], "tlbq_invalid_req_i", 106, seg=0, **W)
    d.wire([(880, MA[1] + MA[3]), (880, 148)], "inv_tlbcache_ack_i", 106, num=5, **W)
    d.wire([(955, MA[1] + MA[3] + 46), (955, 516)], "mtlb_invalid_req_o", 106, num=5, **W)
    # 6 walk-result filter (its output is registered)
    flt = d.cloud(838, 588, None, None, "Walk-Result Filter", size=8)
    fy = 604
    fx = flt.x + flt.w
    d.wire([(850, 148), (850, flt.y + 4)], "inv_ptwackfilter_req", 212, num=6, **W)
    d.wire([(LB + 20, fy), (flt.x + 4, fy)], "ptw_ptw_ack_o", 187, **W)
    d.wire([(fx - 1, fy), (TX, fy)], "ptw_ack_o", 187, num=6, width_at=16, pos=0.5, **W)
    d.flop(fx + 9, fy)

    # clock-cycle lines (flop boundaries)
    # single-cycle division only. No lines through the Invalidation Engine entries, the invalidation cabins
    # (ATD caches, Main TLB), the ACD invalidation entries or the Link receiver: state machines that hold a
    # request for many cycles; none through the ACD Command FIFO: the T2C sender state machine reads it
    # over several beats (iommu_atd_t2c.sv:200, 234-272).
    d.cycle_cut(509, 224 - 5, 284 + 5, vertical=False, ext=8)    # Link receiver: registered ack and token
    d.cycle_cut(X - 8, 532, 560, ext=8)                         # Link receiver: registered fence/DVM ready
    d.cycle_cut(fx + 9, fy - 8, fy + 8)                          # walk-result filter output register
    d.key([
        (1, "ATD invalidations", "Commands and the fence indication to the Invalidation Engine."),
        (2, "Cache broadcasts", "Each command to all four ATD caches; acknowledgements with the entry index."),
        (3, "Fence ready", "The Invalidation Engine holds no command."),
        (4, "ACD commands", "Through the ACD Command FIFO and the link to the invalidation entries."),
        (5, "TLB invalidations", "From an invalidation entry to the Main TLB, then to the Micro TLB."),
        (6, "Walk-Result Filter", "Marks walk results that match an invalidation \u201cdo not cache\u201d."),
        (7, "Acknowledgements", "INV_ACK, FENCE_ACK, the invalidation token, the ACD fence and DVM ready."),
    ], side="bottom", cols=4, pt=7.5, balance="lines")
    d.save(path)


if __name__ == "__main__":
    for ch in ("ch10", "ch11"):
        os.makedirs(os.path.join(HERE, "..", ch), exist_ok=True)
    build(atd_cache, os.path.join(HERE, "..", "ch10", "fig-10-01-atd-cache.svg"), landscape=True)
    build(invalidation, os.path.join(HERE, "..", "ch11", "fig-11-01-invalidation.svg"), landscape=True)

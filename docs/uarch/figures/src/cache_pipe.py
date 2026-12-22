"""Cache Architecture chapter: bank pipeline figures, drawn left to right.

The figures are drawn for one bank of the 4KB group of the ACD TLB in the LITE configuration
(iommu_acd_mtlb_bank.sv and its stages rd0, match1, wr2 and ack3: 16 sets, 8 ways, 4 cabins of each kind), with
the RTL names and widths of that bank. The ATD caches use the same stage modules (iommu_atd_ptc_mtlb_bank_*.sv,
iommu_atd_dtc_mtlb_bank_*.sv); their differences are stated in the text.

Clock-cycle lines (flop boundaries, from the RTL; single-cycle division only):
  L1  rd0 request register (bank_req_o, mtlb_bank_rd0.sv) and the SRAM read latency of the Read-stage access;
  L2  match1 request and result registers (bank_req_o, tag_hit_o, tag_o, itag_o, utag_o, err_o, match1.sv);
  L3  wr2 request and result registers (bank_req_o, tag_hit_o, tag_o, itag_o, wr2.sv), ak3_ram_valid_i
      (mtlb_bank.sv) and the SRAM read latency of the hit-way data read. The wr2 registers load in the first
      cycle in which a request is in Write; a request that used a RAM there is held one more cycle only to keep
      the next request out (do_ram_write_cnt, do_ram_read_cnt), so Write to Response is one cycle for every
      request;
  L4  ack3 acknowledgement registers (lkp_ack, upd_ack, inv_ack and the cabin index, ack3.sv).
No line through the arbiters (combinational, in the cycle of the Read-stage RAM access), the way-select and
PLRU logic of Write (combinational) or the last-update register of Write (it holds across requests).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from svgdiag_v2 import DiagramV2, Diagram, LINE            # noqa: E402
from keypanel import KeyMixin, build                       # noqa: E402
from keyfit import KeyFit                                  # noqa: E402
from ch10 import buses, jwire                               # noqa: E402
from svgdiag import cloud_edge                             # noqa: E402

OUT = os.path.join(HERE, "..", "ch10")
W = dict()


class D(KeyFit, KeyMixin, DiagramV2):
    pass


def regs(d, x, ys, w=14, ch=16):
    """Register column centred on the cycle line x: a gray column with one white flop cell (clock chevron on
    its left edge) at each y of ys; wires enter and leave the cells at those y."""
    y0, y1 = min(ys) - ch / 2 - 4, max(ys) + ch / 2 + 4
    d.rect(x - w / 2, y0, w, y1 - y0, fill="#f5f5f5", stroke="#666666", sw=0.8, rx=5)
    for y in ys:
        d.rect(x - w / 2 + 3, y - ch / 2, w - 6, ch, fill="#ffffff", stroke=LINE, sw=0.6)
        cx0 = x - w / 2 + 3
        d.items.append(f'<polyline points="{cx0:.1f},{y - 4:.1f} {cx0 + 4:.1f},{y:.1f} {cx0:.1f},{y + 4:.1f}" '
                       f'fill="none" stroke="{LINE}" stroke-width="0.6"/>')
    return (y0, y1)


# ---------------------------------------------------------------------------------------------- figure A
def bank_pipeline(path):
    """The bank pipeline: one bank of the 4KB group of the ACD TLB, LITE configuration."""
    d = buses(D(1260, 600))
    L1, L2, L3, L4 = 360, 640, 990, 1180          # cycle lines (register columns)
    YH, YR, YQ = 22, 58, 90                       # stage names, ready lane, request lane
    for x0, x1, n in ((80, L1, "Read (rd0)"), (L1, L2, "Match (match1)"), (L2, L3, "Write (wr2)"),
                      (L3, L4 + 50, "Response (ack3)")):
        d.label((x0 + x1) / 2, YH, n, size=9, weight="bold")
    RT, RB = 492, 538                             # bank RAMs (top, bottom)
    YK = [570, 594, 618]                          # acknowledgement lanes under the RAMs

    # ------------------------------------------------------------ neighbour: the cabins
    tip = d.bracket(60, 112, YK[-1] + 4, opens="right")
    d.tag(0, tip[1] - 24, 46, 48, "Cabins", size=8.5)

    # ------------------------------------------------------------ Read: bank arbiter, address generation, RAM port
    AX, AY0, AY1 = 180, 108, 214
    d.mux(AX, AY0, 26, AY1 - AY0, "", out="right")
    with d.align():
        for yy, nm, wd in ((128, "upd_req_*", 1148), (161, "inv_req_*", 452), (194, "lkp_req_*", 432)):
            d.wire([(60, yy), (AX, yy)], nm, wd, num=1, pos=0.42, **W)
    d.label(4, 74, "round robin per kind,\nthen update >\ninvalidation > lookup", size=6.5,
            style="italic", anchor="start")
    J = (212, 161)
    d.wire([(AX + 26, J[1]), J, (J[0], YQ), (L1 - 8, YQ)], "arb_bank_req_o", 523, num=2, seg=2, pos=0.4, **W)
    d.junction(*J)
    ag = d.cloud(168, 244, None, None, "RAM address\nand select", size=7.5)
    d.line([J, (J[0], ag.y + 2)])
    MX, MY, MW, MH = 184, 384, 84, 18             # RAM-port address mux, the Write stage first
    d.mux(MX, MY, MW, MH, "", out="down", inputs=[(MX + 18, "R"), (MX + 66, "W")])
    d.label(MX + MW + 4, MY + 30, "Write first", size=6.5, style="italic", anchor="start")
    d.wire([(MX + 18, ag.y + ag.h - 3), (MX + 18, MY)], "rd0_*_addr_o", 36, num=3, pos=0.38, width_at=10, **W)
    d.wire([(MX + MW / 2, MY + MH), (MX + MW / 2, 446), (336, 446), (336, RT)], "*ram_addr_o", 100, seg=1, **W)

    # ------------------------------------------------------------ bank RAMs
    d.store(330, RT, 760, RB - RT, "Bank RAMs: tag 16 x 121, invalidation tag 16 x 95 and data 16 x 87 for each "
            "way [0] .. [7]; PLRU 16 x 7", sub="single-port SRAMs; SECDED encoders and decoders at the RAM ports",
            size=8, n=3)

    # ------------------------------------------------------------ Match: read-data hold, compare
    XR = 430                                      # direct read data
    HM = (416, 352, 70, 16)                       # hold mux (out up)
    d.mux(*HM, "", out="up")
    d.wire([(XR, RT), (XR, HM[1] + HM[3])], "*ram_rdata*_i", 1655, num=4, pos=0.5, width_at=10, **W)
    hold = d.block(458, 392, 104, 34, "Read-data hold", sub="(when stalled)", size=7.5, fill="#f5f5f5",
                   stroke="#666666", weight="normal")
    d.junction(XR, 462)
    d.line([(XR, 462), (510, 462), (510, hold.y + hold.h)])
    d.line([(472, hold.y), (472, HM[1] + HM[3])])
    XM = HM[0] + HM[2] / 2
    cmpc = d.cloud(390, 168, None, None, "Compare ways\n[0] .. [7]", size=7.5)
    d.wire([(XM, HM[1]), (XM, cmpc.y + cmpc.h - 3)], "mt1_*_rdata*_i", 1655, pos=0.62, **W)
    d.junction(XM, 252)
    R1 = regs(d, L1, [YQ])
    R2 = regs(d, L2, [YQ, 180, 206, 252])
    d.wire([(L1 + 7, YQ), (L2 - 7, YQ)], "rd0_bank_req_o", 523, num=2, pos=0.45, **W)
    with d.align():
        d.wire([(cmpc.x + cmpc.w - 3, 180), (L2 - 7, 180)], "*_hit_err_masked", 8, num=5, pos=0.45, **W)
        d.wire([(cmpc.x + cmpc.w - 3, 206), (L2 - 7, 206)], "err_o_nxt", 16, num=5, pos=0.45, **W)
    d.line([(XM, 252), (L2 - 7, 252)])

    # ------------------------------------------------------------ Write
    wc = d.cloud(742, 160, None, None, "Way select,\nPLRU update,\nRAM access\ncontrol (1 or\n2 cycles)", size=7.5)
    d.wire([(L2 + 7, 206), (wc.x + 3, 206)], "mt1_*_o", 1639, num=5, **W)
    d.wire([(L2 + 7, YQ), (L3 - 7, YQ)], "mt1_bank_req_o", 523, num=2, pos=0.3, **W)
    R3 = regs(d, L3, [YQ, 186, 226])
    d.wire([(wc.x + wc.w - 3, 186), (L3 - 7, 186)], "*_muxed", 202, num=5, width_at=26, **W)
    xa, xd = wc.x + 22, wc.x + wc.w - 26                    # Write-stage addresses, write data, way read
    jwire(d, [(XM, 330)], [(xa, wc.y + wc.h - 3), (xa, 330), (MX + 66, 330), (MX + 66, MY)], "wr2_*_addr_o", 36,
          num=6, seg=1, pos=0.89, width_at=10, **W)
    d.wire([(xd, wc.y + wc.h - 3), (xd, RT)], "*ram_wdata_o", 2239, num=6, pos=0.5, **W)
    d.wire([(wc.x + wc.w - 3, 226), (L3 - 7, 226)], "wr2_dram_cs_o", 8, pos=0.4, width_at=18, **W)
    # stall: Write keeps the next request out for 1 cycle after a RAM access
    jwire(d, [(wc.cx + 12, YQ)], [(wc.cx + 12, wc.y + 6), (wc.cx + 12, YR), (AX + 13, YR), (AX + 13, AY0 + 4)], "wr2_bank_req_ready_o", 1,
          num=9, seg=1, pos=0.22, width_at=8, **W)
    for x_ in (L1, L2):
        d.junction(x_, YR)
        d.line([(x_, YR), (x_, YQ - 9)])

    # ------------------------------------------------------------ Response
    DM = (1026, 372, 60, 16)                      # hit-way data select (out up)
    d.mux(*DM, "", out="up")
    d.wire([(1056, RT), (1056, DM[1] + DM[3])], "dram_rdata_i", 632, num=7, pos=0.45, width_at=10, **W)
    d.wire([(L3 + 7, 226), (1106, 226), (1106, 380), (DM[0] + DM[2] - 4, 380)], "ak3_ram_valid_i", 8, seg=1, sel=True,
           pos=0.5, width_at=10, **W)
    ack = d.block(L4 - 36, 112, 72, 144, "lkp_ack,\nupd_ack,\ninv_ack", size=7.5, fill="#f5f5f5", stroke="#666666",
                  weight="normal")
    d.wire([(L3 + 7, YQ), (ack.x - 14, YQ), (ack.x - 14, 128), (ack.x, 128)], "wr2_bank_req_o", 523, num=2, seg=0,
           pos=0.5, width_at=8, **W)
    d.wire([(L3 + 7, 186), (ack.x, 186)], "wr2_*tag*_o", 202, num=5, **W)
    d.wire([(1056, DM[1]), (1056, 240), (ack.x, 240)], "dram_rdata_muxed", 79, seg=0, pos=0.5, **W)
    for i, (yy, nm, wd) in enumerate(((146, "lkp_ack_*", 1128), (184, "upd_ack_*", 1124), (222, "inv_ack_*", 424))):
        xk = 1240 + 16 * i
        with d.align("acks"):
            d.wire([(ack.x + ack.w, yy), (xk, yy), (xk, YK[i]), (60, YK[i])], nm, wd, num=8, seg=2, pos=0.5, **W)

    # ------------------------------------------------------------ cycle lines
    d.cycle_cut(L1, YQ - 9, RB)
    d.cycle_cut(L2, YQ - 9, 261)
    d.cycle_cut(L3, YQ - 9, RB)
    d.cycle_cut(L4, ack.y, ack.y + ack.h)

    d.key([
        (1, "Cabin requests", "Lookups, updates and invalidations of the 4 cabins of each kind."),
        (2, "Bank request", "The winner of the arbiter, moved on by the stage registers."),
        (3, "Read-stage access", "All ways of the tag, invalidation-tag and data RAMs, and the PLRU RAM."),
        (4, "Read data", "Tags, PLRU state and ECC errors; held while Match is stalled."),
        (5, "Match and Write results", "Hit and error vectors, then the tag of the hit way."),
        (6, "Write-stage access", "Write of the selected ways, or read of the data of the hit way."),
        (7, "Hit data", "Data of the hit way, one cycle after its read."),
        (8, "Acknowledgements", "Result or acknowledgement to the cabin that sent the request."),
        (9, "Stall", "Write keeps the next request out for 1 cycle after a RAM access."),
    ], side="bottom", cols=3, pt=7.5, balance="lines")
    d.save(path)



# ---------------------------------------------------------------------------------------------- figure B
def lookup_cabin(path):
    """One lookup cabin: index generation for the four groups and collection of their answers
    (iommu_acd_mtlb_lkp_cabin.sv, LITE: 4KB group 4 banks x 16 sets, the other groups 2 x 2).
    The index generators take the incoming request in IDLE (idx_va = lkp_req_i.va) and the held request
    otherwise; only the IDLE value is used (lkp2bank_req loads on IDLE -> ALL), so the input mux is not drawn.

    Cycle lines: the four bank-request registers (lkp2bank_req) and the result register (lkp_ack_o,
    lkp_ack_hit_o, lkp_ack_valid_o). None through the answer registers (cur_bank2lkp_ack, lkp_all_ack_got:
    they hold until the cabin is idle again), the request register (req: held for the whole lookup) or the
    state machine."""
    d = buses(D(670, 420))
    RX = 596                                       # right bracket (groups)
    C1, C2 = 460, 186                              # request register, result register
    YQ, YA, YB, YS = 96, 196, 276, 350             # request row, answer row, first-hit row, state machine row
    tip = d.bracket(74, YQ - 10, YQ + 10, opens="right")
    d.tag(0, tip[1] - 18, 56, 36, "Micro TLB", size=7.5)
    tip = d.bracket(74, YB - 10, YS + 10, opens="right")
    d.tag(0, tip[1] - 22, 56, 44, "Result\nmux,\nMicro TLB", size=7.5)
    tip = d.bracket(RX, YQ - 10, YA + 10, opens="left")
    d.tag(RX + 20, tip[1] - 30, 54, 60, "Groups\n4KB, 2MB,\n1GB,\n512GB", size=7.5)
    d.region(96, 40, 476, 340, "Lookup cabin (1 of 4)", at="right")
    # request row: index generation, group requests
    hg = d.cloud(206, 66, None, None, "Mask the IOVA\nand hash, per\ngroup [0] .. [3]", size=7.5)
    d.wire([(74, YQ), (hg.x + 3, YQ)], "lkp_req_i", 102, num=1, pos=0.45, **W)
    JX = 108
    d.junction(JX, YQ)
    d.wire([(hg.x + hg.w - 3, YQ), (C1 - 7, YQ)], "idx", "4 x 6", num=2, pos=0.3, width_at=34, **W)
    regs(d, C1, [YQ])
    d.wire([(C1 + 7, YQ), (RX, YQ)], "lkp2bank_req_*", 432, num=3, pos=0.4, **W)
    rq = d.block(126, 140, 100, 34, "req", sub="request held", size=7.5, fill="#f5f5f5", stroke="#666666",
                 weight="normal")
    d.line([(JX, YQ), (JX, rq.cy), (rq.x, rq.cy)])
    # answer row (right to left), then the first hit and the result register on the row below
    ab = d.block(340, YA - 25, 120, 50, "Answer of\neach group", sub="cur_bank2lkp_ack\n[0..3]", size=7.5,
                 fill="#f5f5f5", stroke="#666666", weight="normal")
    d.wire([(RX, YA), (ab.x + ab.w, YA)], "bank2lkp_ack_*", 1128, num=4, pos=0.4, **W)
    fh = d.cloud(316, YB - 30, None, None, "First hit in\nthe order 4KB,\n2MB, 1GB, 512GB", size=7.5)
    XF = ab.x + 25
    d.line([(XF, ab.y + ab.h), (XF, fh.y + 4)])
    d.wire([(fh.x + 3, YB), (C2 + 7, YB)], "fast_bank2lkp_ack", 282, pos=0.4, width_at=10, arrow="end", **W)
    regs(d, C2, [YB])
    d.wire([(C2, rq.y + rq.h), (C2, YB - 8)], "req", 102, pos=0.4, width_at=36, **W)
    d.wire([(C2 - 7, YB), (74, YB)], "lkp_ack_*", 282, num=5, pos=0.32, **W)
    # state machine
    sm = d.block(350, YS - 20, 200, 40, "State machine", sub="IDLE, ALL, ACK, WAIT_ALL_ACK", size=7.5)
    XG = ab.x + ab.w - 14
    d.wire([(XG, ab.y + ab.h), (XG, sm.y)], "lkp_all_ack_got", 4, pos=0.5, width_at=8, **W)
    d.wire([(74, YS), (sm.x, YS)], "lkp_ack_ready_i", 1, num=5, pos=0.4, **W)
    d.cycle_cut(C1, YQ - 8, YQ + 8)
    d.cycle_cut(C2, YB - 8, YB + 8)
    d.key([
        (1, "Lookup", "A Micro TLB miss; taken when the cabin is idle."),
        (2, "Index", "Bank and set of each group, from the masked IOVA."),
        (3, "Group requests", "One request to each group, each held until accepted."),
        (4, "Answers", "Hit or miss of each group, kept until the cabin is idle."),
        (5, "Result", "First hit in page-size order, or the miss once all have answered."),
    ], side="bottom", cols=2, pt=7.5, balance="lines")
    d.save(path)


# ---------------------------------------------------------------------------------------------- figure C
def compare_paths(path):
    """Match stage, compare paths of one way (iommu_acd_mtlb_bank_match1.sv, iommu_acd_mtlb_tag_hit.sv),
    drawn once for the 8 ways [0] .. [7] of a bank of the 4KB group (LITE). The invalidation compare also
    uses fields of the tag (device ID, process ID, page number): tram_rdata feeds both compares.
    err_o_nxt = OR of the decoder flags of the RAMs read for the kind (lookup: tag, invalidation tag, data;
    invalidation: tag, invalidation tag; update: tag). A hit with an error is cancelled
    (tag_hit_err_masked, inv_hit_err_masked); the kind selects which hit is registered.

    Cycle line: the match registers (bank_req_o, tag_hit_o, err_o; tag_o, itag_o, utag_o not drawn here)."""
    d = buses(D(790, 440))
    L2 = 668                                      # match registers
    XJ, XQ, XC = 198, 216, 248                    # tag fan-out, request distribution, compare clouds
    T_TC = ("Tag compare: valid,\ntranslated flag, PV,\nprocess ID, device ID\nand the VPN fields of\n"
            "the entry's page size")
    T_IC = "Invalidation\ncompare: the\nfields that the\ncommand names"
    T_EC = "Flags of the\nRAMs read"
    kt = d.text_k(7.5)                            # clouds sized for the enlarged text (printed 7 pt)
    (tw, th), (iw, ih), (ew, eh) = ((round((cw - 24) * kt + 24), round((ch - 18) * kt + 18))
                                    for cw, ch in (Diagram.cloud_size(t, 7.5) for t in (T_TC, T_IC, T_EC)))
    TY = 70
    IY = TY + th + 44
    EY = IY + ih + 34
    YS = EY + eh + 22
    RB = YS + 22
    for k in (2, 1):
        d.rect(XC - 16 + 5 * k, 30 - 5 * k, 400, RB - 30, fill="none", stroke="#666666", sw=0.6)
    d.region(XC - 16, 30, 400, RB - 30, "Way [i], drawn once for i = 0 .. 7", at="right")
    tc = d.cloud(XC, TY, tw, th, T_TC, size=7.5)
    ic = d.cloud(XC, IY, iw, ih, T_IC, size=7.5)
    ec = d.cloud(XC, EY, ew, eh, T_EC, size=7.5)
    YR = 52
    YT, YI, YE = tc.cy - 10, ic.cy - 12, ec.cy
    YT2, YI2 = tc.cy + 14, ic.cy + 12              # second inputs: request fields, tag fields
    tip = d.bracket(76, YT - 10, YE + 10, opens="right")
    d.tag(0, tip[1] - 24, 56, 48, "Read-data\nhold mux", size=7.5)
    tip = d.bracket(76, YR - 8, YR + 8, opens="right")
    d.tag(0, tip[1] - 18, 56, 36, "Read\nregister", size=7.5)
    YQB = YE + 18                                 # lowest tap of the request bus
    d.wire([(76, YR), (XQ, YR), (XQ, YQB)], "mt1_bank_req_i", 523, num=3, seg=0, pos=0.5, arrow=None, **W)
    jwire(d, [(XQ, YT)], [(76, YT), (tc.x + 3, YT)], "mt1_tram_rdata_i[i]", 113, num=1, pos=0.36, width_at=12,
          **W)
    jwire(d, [(XJ, YI), (XQ, YI)], [(76, YI), (ic.x + 3, YI)], "mt1_iram_rdata_i[i]", 87, num=1, pos=0.36,
          width_at=12, **W)
    jwire(d, [(XQ, YE)], [(76, YE), (ec.x + 3, YE)], "mt1_*_rdata_err_i[i]", 6, num=2, pos=0.36, width_at=12, **W)
    d.junction(XJ, YT)
    jwire(d, [(XQ, YI2)], [(XJ, YT), (XJ, YI2), (ic.x + 4, YI2)], None, None)
    for yy, c_ in ((YT2, tc), (YE + 18, ec)):
        if c_ is not ec:
            d.junction(XQ, yy)
        d.line([(XQ, yy), (c_.x + 8, yy)])
    # error reduction and masking
    XG = XC + 220                                 # AND gates
    go_in, go_out = d.lgate(XG - 52, YE - 14, "or", n=2, w=24, h=28)
    d.line([(ec.x + ec.w - 3, YE), (go_in[0][0] - 6, YE)], arrow=None)
    d.line([(go_in[0][0] - 6, YE), (go_in[0][0] - 6, go_in[1][1])], arrow=None)
    for p_ in go_in:
        d.line([(go_in[0][0] - 6, p_[1]), p_], arrow=None)
    ga, oa = d.lgate(XG, YT - 12, "and", n=2, w=26, h=30, inv=(1,))
    gb, ob = d.lgate(XG, YI - 12, "and", n=2, w=26, h=30, inv=(1,))
    d.wire([(tc.x + tc.w - 3, ga[0][1]), ga[0]], "tag_hit", None, pos=0.5, **W)
    d.wire([(ic.x + ic.w - 3, gb[0][1]), gb[0]], "inv_hit", None, pos=0.5, **W)
    XE = XG - 18
    d.line([go_out, (XE, go_out[1]), (XE, gb[1][1]), gb[1]])
    d.junction(XE, gb[1][1])
    d.line([(XE, gb[1][1]), (XE, ga[1][1]), ga[1]])
    km = (XG + 136, YT - 22, 24, YI - YT + 44)        # room for the names and the heads (rule 6.10)
    d.mux(*km, "", out="right", inputs=[(oa[1], "0"), (ob[1], "1")])
    d.wire([oa, (km[0], oa[1])], "tag_hit_err_masked", None, pos=0.47, **W)   # clear of the head at the mux
    d.wire([ob, (km[0], ob[1])], "inv_hit_err_masked", None, pos=0.47, **W)
    d.junction(XQ, YQB)
    d.wire([(XQ, YQB), (XQ, YS), (km[0] + 12, YS), (km[0] + 12, km[1] + km[3] - 5)], "req_is_inv", 1, sel=True,
           seg=1, pos=0.75, **W)
    YM = (YT + YI) / 2
    regs(d, L2, [YR, YM, YE])
    d.wire([(km[0] + km[2], YM), (L2 - 7, YM)], None, 1)
    XB = ec.x + ec.w + 12                         # error flags bypass the masking, under the gates
    d.junction(XB, YE)
    d.wire([(XB, YE), (XB, YE + 24), (L2 - 30, YE + 24), (L2 - 30, YE), (L2 - 7, YE)], "err_o_nxt[i]", 2, seg=1,
           pos=0.3, width_at=8, **W)
    d.wire([(XQ, YR), (L2 - 7, YR)], None, None)
    d.junction(XQ, YR)
    XO = 790                                      # the outputs end at the Write stage (brace and tag, rule 6.12)
    with d.align():
        d.wire([(L2 + 7, YR), (XO, YR)], "mt1_bank_req_o", 523, pos=0.42, **W)
        d.wire([(L2 + 7, YM), (XO, YM)], "mt1_tag_hit_o[i]", 1, num=4, pos=0.42, **W)
        d.wire([(L2 + 7, YE), (XO, YE)], "mt1_err_o[i]", 2, num=4, pos=0.42, **W)
    tip = d.bracket(XO + 4, YR - 8, YE + 8, opens="left")
    d.tag(tip[0] + 2, tip[1] - 18, 56, 36, "Write\nstage", size=7.5)
    d.cycle_cut(L2, YR - 8, YE + 8)
    d.key([
        (1, "Tags", "Tag and invalidation tag of way i, read in the Read stage."),
        (2, "ECC flags", "Single-bit and double-bit flags of each RAM of way i."),
        (3, "Request", "Kind, key fields or invalidation command."),
        (4, "Match results", "Hit of way i and its error flags, to the Write stage."),
    ], side="bottom", cols=2, pt=7.5, balance="lines")
    d.save(path)


# ---------------------------------------------------------------------------------------------- figure D
def write_stage(path):
    """Write stage (iommu_acd_mtlb_bank_wr2.sv), 4KB group of the ACD TLB, LITE (8 ways, 16 sets).

    do_ram_write: invalidation with a hit on a valid way (inv_tag_hit = tag_hit & tag.valid), update without
    a hit, or any ECC error; do_ram_read: lookup with a hit. In the first cycle of an access the RAMs are
    driven and bank_req_ready_o is low; do_ram_write_cnt / do_ram_read_cnt (1-bit) then let the request go.
    upd_sel: the highest-numbered way whose tag is invalid and that was not written by the update just
    before (upd_do_write_ff & upd_do_write_upd_sel_ff), else the PLRU victim plru_sel. req_plru_list: the
    PLRU state written by that update when it was to the same set, else the state read from the PLRU RAM.
    The PLRU (iommu_acd_mtlb_plru) is updated only by an update that writes (lu_hit_valid = update).

    No cycle line: the counters and the last-update registers hold across requests, and the output
    registers are drawn in Figure A."""
    d = buses(D(1000, 430))
    tip = d.bracket(76, 32, 364, opens="right")
    d.tag(0, tip[1] - 30, 56, 60, "Match\nregisters\nand Read\nregister", size=7.5)
    YQ, YH, YT, YE, YU = 72, 112, 168, 214, 312
    ad = d.cloud(250, 74, None, 92, "Access decision:\nwrite, read\nor none", size=7.5)
    # the four Match results enter the cloud's left side at an even pitch, widths in one column (rule 6.9)
    XW = 214
    for pts, nm, wd in (([(76, YQ), (204, YQ), (204, 94)], "wr2_bank_req_i", 523),
                        ([(76, YH)], "wr2_tag_hit_i", 8),
                        ([(76, YT), (180, YT), (180, 130)], "wr2_tag_i", 904),
                        ([(76, YE), (192, YE), (192, 148)], "wr2_err_i", 16)):
        yy = pts[-1][1]
        xe = cloud_edge(ad, yy, "left")
        d.wire(pts + [(xe, yy)], nm, wd, num=1, seg=0, pos=0.4, width_at=xe - XW, **W)
    cn = d.counter(504, 196, 112, 40, "do_ram_*_cnt", sub="1 bit each", size=7.5)
    st = d.cloud(600, 96, None, None, "Hold the request in\nthe first access cycle", size=7.5)
    d.wire([(cloud_edge(ad, 118, "right"), 118), (cloud_edge(st, 118, "left"), 118)], "do_ram_write, do_ram_read", 2, num=2, pos=0.36, **W)
    d.junction(542, 118)
    d.line([(542, 118), (542, cn.y)])
    d.line([(cn.x + cn.w, 216), (650, 216), (650, cloud_edge(st, 650, "bottom"))])
    d.wire([(st.cx, cloud_edge(st, st.cx, "top")), (st.cx, 40), (76, 40)], "wr2_bank_req_ready_o", 1, num=2, seg=1, pos=0.5, **W)
    # fill way, PLRU, last update
    fw = d.cloud(250, 252, None, None, "Fill way: highest invalid\nway not written by the\nlast update, else victim",
                 size=7.5)
    d.junction(180, YT)
    d.line([(180, YT), (180, 272), (cloud_edge(fw, 272, "left"), 272)])
    pm = (330, YU + 30, 20, 56)
    d.mux(*pm, "", out="right", inputs=[(YU + 44, "0"), (YU + 72, "1")])
    d.wire([(76, YU + 44), (pm[0], YU + 44)], "wr2_utag_i", 7, num=1, pos=0.4, **W)
    pl = d.cloud(446, 340, None, None, "Tree PLRU:\nvictim, new state", size=7.5)
    d.wire([(pm[0] + pm[2], YU + 58), (cloud_edge(pl, YU + 58, "left"), YU + 58)], "req_plru_list", 7, pos=0.5, **W)
    d.wire([(pl.cx, cloud_edge(pl, pl.cx, "top")), (pl.cx, 290), (cloud_edge(fw, 290, "right"), 290)],
           "plru_sel", 8, seg=0, pos=0.5, **W)
    lu = d.block(600, 380, 200, 40, "Last update", sub="upd_do_write_ff, set, way, PLRU state", size=7.5,
                 fill="#f5f5f5", stroke="#666666", weight="normal")
    d.wire([(cloud_edge(pl, 362, "right"), 362), (690, 362), (690, lu.y)], "plru_list", 7, seg=0, pos=0.5, **W)
    d.wire([(lu.x, 410), (pm[0] - 30, 410), (pm[0] - 30, YU + 72), (pm[0], YU + 72)], "upd_do_write_*_ff", 20,
           seg=0, pos=0.5, **W)
    d.junction(pm[0] + 10, 410)
    d.line([(pm[0] + 10, 410), (pm[0] + 10, pm[1] + pm[3] - 5)], dash="4 3")
    d.label(pm[0] - 6, pm[1] - 6, "same set as the last update", size=6.5, style="italic", anchor="start")
    d.junction(740, 268)
    d.line([(740, 268), (740, lu.y)])
    rw = d.cloud(720, 160, None, None, "RAM write and read:\nupdate way, hit ways,\nerror ways, hit-way read",
                 size=7.5)
    d.wire([(cloud_edge(fw, 268, "right"), 268), (800, 268), (800, cloud_edge(rw, 800, "bottom"))], "upd_sel", 8,
           num=3, seg=0, pos=0.4, **W)
    d.line([(590, 118), (620, 118)], arrow=None) if False else None
    d.wire([(cloud_edge(rw, 190, "right"), 190), (980, 190)], "wr2_*ram_*", None, num=4, pos=0.5, **W)
    d.wire([(690, 362), (960, 362), (960, 220), (980, 220)], "uram_wdata_o", 7, num=4, seg=1, pos=0.5, **W)
    d.junction(690, 362)
    tip = d.bracket(980, 180, 230, opens="left")
    d.tag(1000, tip[1] - 18, 60, 36, "RAM ports", size=7.5)
    d.key([
        (1, "Match results", "Request, hit vector, tags, PLRU state and errors."),
        (2, "Access and stall", "A RAM access holds the next request for 1 cycle."),
        (3, "Fill way", "Way written by an update."),
        (4, "RAM accesses", "Writes of the selected ways and the read of the hit way."),
    ], side="bottom", cols=2, pt=7.5, balance="lines")
    d.save(path)




# ---------------------------------------------------------------------------------------------- figures E
PATH = "#1f6fb2"     # path of the operation (legend in each figure)


def op_path(path, op):
    """Path of one operation through a cache (skeleton of Figures 10-1 and 10-2), drawn as a thick blue line
    with the step numbers of the text. Portrait page. No cycle lines: an overview of the path, not of the
    registers (the registers and lines are in the bank pipeline figure)."""
    H = 330 if op == "inv" else 300               # the invalidation path runs under the cabins (y 306)
    d = D(640, H)
    F = Diagram.FS
    d.tag(0, 40, 64, 36, "Requester", size=7.5)
    if op == "update":
        d.tag(0, 210, 64, 36, "Walker", size=7.5)
    if op == "inv":
        d.tag(0, 210, 64, 46, "Invalidation\nrequests", size=7.5)
    mt = d.block(96, 34, 92, 48, "Micro TLB", sub="(flops)", size=7.5)
    rm = d.mux(118, 108, 18, 50, "", out="left")
    cb = d.block(228, 34, 84, 226, "Cabins", sub="lookup,\nupdate,\ninvalidation", size=7.5)
    ar = d.mux(340, 100, 18, 90, "", out="right")
    d.label(349, 206, "arbiter", size=6.5, style="italic")
    X = [380, 446, 512, 578]
    for x_, n in zip(X, ("Read", "Match", "Write", "Resp.")):
        d.block(x_, 128, 50, 34, n, size=7.5, weight="normal")
    ram = d.store(380, 232, 182, 40, "Bank RAMs", sub="tag, inv. tag, data, PLRU", size=7.5)
    # plain connections (black)
    d.line([(64, 58), (96, 58)])
    d.line([(188, 58), (228, 58)])
    d.line([(228, 133), (136, 133)])
    d.line([(118, 133), (64, 133), (64, 76)]) if False else d.line([(118, 133), (32, 133), (32, 76)])
    d.line([(312, 145), (340, 145)])
    d.line([(358, 145), (380, 145)])
    for a_, b_ in zip(X[:-1], X[1:]):
        d.line([(a_ + 50, 145), (b_, 145)])
    d.line([(628, 145), (636, 145), (636, 20), (270, 20), (270, 34)])
    d.line([(400, 162), (400, 232)])
    d.line([(468, 232), (468, 162)])
    d.line([(536, 162), (536, 232)])
    d.line([(590, 232), (590, 162)]) if False else None
    d.line([(228, 46), (188, 46)]) if op == "lookup" else None
    if op == "update":
        d.line([(64, 228), (228, 228)])
    if op == "inv":
        d.line([(64, 232), (228, 232)])
        d.line([(270, 260), (270, 300), (142, 300), (142, 82)])
    # path overlay
    def P(pts, nums):
        d.line(pts, color=PATH, sw=3.0)
        for (x_, y_), n in nums:
            d.callout(x_, y_, n)
    if op == "lookup":
        P([(64, 52), (96, 52)], [((80, 44), 1)])
        P([(188, 66), (228, 66)], [((208, 76), 2)])
        P([(312, 152), (380, 152)], [((326, 162), 3)])
        P([(408, 162), (408, 232)], [((418, 198), 3)])
        P([(474, 232), (474, 162)], [((486, 200), 4)])
        P([(496, 152), (512, 152)], [])
        P([(542, 162), (542, 232)], [((552, 198), 5)])
        P([(560, 232), (560, 212), (600, 212), (600, 162)], [((610, 200), 6)])
        P([(628, 138), (642, 138), (642, 14), (276, 14), (276, 34)], [((460, 6), 6)])
        P([(228, 126), (136, 126)], [((182, 116), 7)])
        P([(118, 140), (26, 140), (26, 76)], [((70, 150), 7)])
        P([(228, 40), (188, 40)], [((208, 30), 8)])
    if op == "update":
        P([(64, 236), (228, 236)], [((150, 246), 1)])
        P([(312, 152), (380, 152)], [((326, 162), 2)])
        P([(408, 162), (408, 232)], [((418, 198), 2)])
        P([(474, 232), (474, 162)], [((486, 200), 3)])
        P([(496, 152), (512, 152)], [])
        P([(542, 162), (542, 232)], [((552, 198), 4)])
        P([(562, 152), (578, 152)], [((570, 168), 5)])
        P([(628, 138), (642, 138), (642, 14), (276, 14), (276, 34)], [((460, 6), 5)])
        P([(228, 220), (64, 220)], [((150, 210), 6)])
    if op == "inv":
        P([(64, 240), (228, 240)], [((104, 224), 1)])
        P([(312, 152), (380, 152)], [((326, 162), 2)])
        P([(408, 162), (408, 232)], [((418, 198), 2)])
        P([(474, 232), (474, 162)], [((486, 200), 3)])
        P([(496, 152), (512, 152)], [])
        P([(542, 162), (542, 232)], [((552, 198), 4)])
        P([(562, 152), (578, 152)], [((570, 168), 5)])
        P([(628, 138), (642, 138), (642, 14), (276, 14), (276, 34)], [((460, 6), 5)])
        P([(276, 260), (276, 306), (148, 306), (148, 82)], [((212, 316), 6)])
        P([(228, 250), (64, 250)], [((104, 262), 7)])
    d.line([(420, H - 8), (450, H - 8)], color=PATH, sw=3.0, arrow=None)
    d.label(456, H - 4, "path of the operation; numbers are the steps in the text", size=7, anchor="start")
    d.save(path)


def plru_tree(path):
    """Tree-PLRU of an 8-way set (iommu_acd_mtlb_plru.sv, iommu_acd_mtlb_plru_node.sv): node n = 2^i - 1 + j
    at level i; bit 0 points to the lower half (child 2j at level i+1), bit 1 to the upper half; a write to a way
    sets each node on its path to point away from it."""
    d = D(600, 280)
    lv = [(300,), (170, 430), (100, 240, 360, 500)]
    nodes = {}
    n = 0
    for i, xs in enumerate(lv):
        for j, x in enumerate(xs):
            y = 30 + i * 70
            d.block(x - 40, y, 80, 30, f"plru_list[{n}]", size=7.5, weight="normal")
            nodes[(i, j)] = (x, y)
            n += 1
    for i in range(2):
        for j in range(2 ** i):
            x, y = nodes[(i, j)]
            for c in (0, 1):
                cx, cy = nodes[(i + 1, 2 * j + c)]
                d.line([(x - 20 + 40 * c, y + 30), (cx, cy)], arrow=None)
                d.text((x - 20 + 40 * c + cx) / 2 + (-10 if c == 0 else 10), (y + 30 + cy) / 2 + 4, str(c), size=7.5,
                       weight="bold")
    for j in range(4):
        x, y = nodes[(2, j)]
        for c in (0, 1):
            wx = x - 30 + 60 * c
            d.line([(x - 15 + 30 * c, y + 30), (wx, 240)], arrow=None)
            d.text((x - 15 + 30 * c + wx) / 2 + (-8 if c == 0 else 8), (y + 30 + 240) / 2 + 4, str(c), size=7.5,
                   weight="bold")
            d.store(wx - 22, 240, 44, 26, f"way {2 * j + c}", size=7.5)
    d.save(path)




if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build(bank_pipeline, os.path.join(OUT, "fig-10-02-bank-pipeline.svg"), landscape=True)
    build(lookup_cabin, os.path.join(OUT, "fig-10-03-lookup-cabin.svg"))
    build(compare_paths, os.path.join(OUT, "fig-10-04-compare.svg"))
    build(write_stage, os.path.join(OUT, "fig-10-05-write-stage.svg"), landscape=True)
    for op, nm in (("lookup", "06-path-lookup"), ("update", "07-path-update"), ("inv", "08-path-invalidation")):
        build(op_path, os.path.join(OUT, f"fig-10-{nm}.svg"), op)
    build(plru_tree, os.path.join(OUT, "fig-10-09-plru-tree.svg"))

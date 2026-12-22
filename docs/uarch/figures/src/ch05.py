"""Chapter 5 figures: Bus Handler.

Every connection carries its RTL wire name (a bundle as prefix*) and its payload width.
Widths are for the default (LITE) configuration: token 8 bits, 256 tokens.
"""
import os
from svgdiag import Diagram

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ch05")


def _lw(name, num=None):
    """Length of a wire label (name plus call-out number), as the kit draws it."""
    F = Diagram.FS
    return len(name or "") * 7 * F * 0.52 + ((len(str(num)) * 5.0 * F + 3) if num is not None else 0) + 3


def _nw(width):
    """Length of a width number."""
    return len(str(width)) * 6 * Diagram.FS * 0.52


def wire(d, pts, name=None, width=None, num=None, seg=None, at=None, arrow="end", wa=None, **kw):
    """d.wire with the label centred at coordinate `at` of segment `seg` (x of a horizontal
    segment, y of a vertical one), or centred in the part of the segment that the width number
    leaves free. A width number on a wire that ends going right is kept clear of the end."""
    segs = list(zip(pts[:-1], pts[1:]))
    lens = [abs(b[0] - a[0]) + abs(b[1] - a[1]) for a, b in segs]
    (ex0, ey0), (ex1, ey1) = segs[-1]
    wa0, wa = wa, 14
    if width is not None and abs(ey1 - ey0) < 0.5 and ex1 > ex0:
        wa = _nw(width) + 7
    if wa0 is not None:
        wa = wa0
    pos = None
    if name or num is not None:
        k = seg if seg is not None else max(range(len(segs)), key=lambda i: lens[i])
        (ax, ay), (bx, by) = segs[k]
        L = lens[k]
        horiz = abs(by - ay) < 0.5
        if at is not None:
            c = abs(at - (ax if horiz else ay))
        else:
            lo = 8 if (k == 0 and arrow in ("start", "both")) else 3
            hi = L - 3
            if k == len(segs) - 1:
                if width is not None:
                    hi = (L - wa - _nw(width) - 5) if (horiz and bx < ax) else (L - wa - 6 if horiz else L - 9)
                elif arrow in ("end", "both"):
                    hi = L - 9
            c = (lo + hi) / 2
        pos = c / L
        seg = k
    d.wire(pts, name, width, num=num, arrow=arrow, seg=seg, pos=pos, width_at=wa, **kw)


def slice_bar(d, x, y, w, h, name, tx, size=7.5):
    """A register-slice column whose rotated name sits at tx (left part), leaving the right part
    free for the flop-boundary line."""
    from xml.sax.saxutils import escape
    F = Diagram.FS
    d.vbar(x, y, w, h, "")
    d._cell(tx - size * F * 0.7, y, size * F * 1.4, h, f"<b>{escape(name)}</b>",
            "text;html=1;strokeColor=none;fillColor=none;align=center;verticalAlign=middle;horizontal=0;"
            f"fontSize={size * F:.1f};fontStyle=1;spacing=0;", scaled=True)
    d._mute += 1
    d._t(tx + size * F * 0.35, y + h / 2, name, size=size, weight="bold", rotate=-90)
    d._mute -= 1


def bus_handler(path):
    W, H = 1200, 664
    d = Diagram(W, H)
    # ---------------------------------------------------------------- neighbours
    d.tag(4, 4, 104, 54, "Configuration\nand Control")
    d.tag(715, 4, 106, 26, "Translate Unit")
    d.tag(852, 4, 144, 26, "Performance Monitor")
    YD0, YD1 = 162, 526                      # device wires span
    d.tag(2, (YD0 + YD1) / 2 - 12, 52, 24, "Device")
    bx, by = d.bracket(62, YD0, YD1, opens="right")
    d.line([(bx, by), (54, by)], arrow=None, sw=1.3)
    XM = 1136                                # memory bracket
    YM0, YM1 = 138, 460
    d.tag(1144, (YM0 + YM1) / 2 - 12, 54, 24, "Memory")
    mx, my = d.bracket(XM, YM0, YM1, opens="left")
    d.line([(mx, my), (1144, my)], arrow=None, sw=1.3)

    # ---------------------------------------------------------------- Bus Handler outline
    OT, OB, OR = 66, 540, 1048
    d.rect(70, OT, OR - 70, OB - OT, fill="#ffffff", stroke="#000000", sw=1.0)
    d.label(78, OT + 17, "Bus Handler", size=10, anchor="start", weight="bold")
    slice_bar(d, 154, 120, 30, 414, "SLAVE REGISTER SLICES (2 entries per channel)", 163)

    # ---------------------------------------------------------------- Request Arbiter
    d.region(186, 76, 210, 188, "Request Arbiter", chip="bottom")
    d.store(240, 86, 112, 48, "Token pool", sub="256 + 256 bits", size=8)
    d.mux(362, 146, 28, 84, "arbiter", out="right")

    # ---------------------------------------------------------------- Transaction Queue
    TX = 580
    d.region(552, 76, 174, 176, "Transaction Queue")
    d.store(TX, 108, 140, 136, "Entries", sub="8 x (request,\nstate, dependency)", size=8.5)

    # ---------------------------------------------------------------- W Data Buffer
    WT = 330
    BT = WT + 22                             # top of the boxes (room for the width numbers above)
    d.region(186, WT, 360, 126, "W Data Buffer", chip="bottom")
    d.store(190, BT, 100, 54, "Enqueue token\nFIFO", sub="256 x 8, flops", size=8)
    d.store(296, BT, 94, 58, "W Data RAM", sub="32 x 297\ntwo-port RAM", size=8.5)
    d.store(398, BT, 112, 58, "Issue FIFO", sub="16 x 137, flops\n(writes only)", size=8.5)

    # ---------------------------------------------------------------- MRIF Agent
    d.region(622, WT, 198, 104, "MRIF Agent", chip="bottom")
    CL = 650
    cl = d.cloud(CL, BT, None, None, "MSI write\nand B steer")

    # ---------------------------------------------------------------- Master Interface
    QX = 904
    d.region(858, 76, 186, 458, "Master Interface")
    d.store(QX, 106, 84, 52, "AW order\nqueue", sub="256 entries", size=8)
    d.store(QX, 164, 84, 52, "AR order\nqueue", sub="256 entries", size=8)
    ew, eh = Diagram.cloud_size("Error\nResponder")
    er = d.cloud(QX + 42 - ew / 2, 336, None, None, "Error\nResponder")
    slice_bar(d, 1006, 124, 30, 406, "MASTER REGISTER SLICES (2 entries per channel)", 1015)

    # ================================================================ wires
    # 1 device AR / AW in, slices to arbiter
    wire(d, [(62, 162), (154, 162)], "slv_ar*", 173, num=1, bus=True, at=100)
    wire(d, [(62, 192), (154, 192)], "slv_aw*", 173, num=1, bus=True, at=100)
    wire(d, [(184, 162), (362, 162)], "slv_ar_regslice_out*", 173, bus=True, at=270)
    wire(d, [(184, 192), (362, 192)], "slv_aw_regslice_out*", 173, bus=True, at=270)
    # 2 admitted request to the Transaction Queue, hint back, token to the W Data Buffer
    wire(d, [(390, 160), (TX, 160)], "s2q_*", 127, num=2, bus=True, at=470)
    wire(d, [(TX, 190), (390, 190)], "s2q_w_can_enqueue_hint", 1, at=480)
    wire(d, [(240, 110), (202, 110), (202, BT)], "s2q_token", 8, num=2, seg=1, at=228)
    # token lists to Configuration and Control
    wire(d, [(318, 86), (318, 18), (108, 18)], "bh2inv_outstanding_rw_list", 256, seg=1)
    wire(d, [(290, 86), (290, 48), (108, 48)], "bh2inv_outstanding_list", 256, seg=1)
    # 4 translation request / response; MRIF credit grant; event tap
    wire(d, [(720, 178), (744, 178), (744, 30)], "translate_req_*", 105, num=4, bus=True, seg=1, at=120)
    wire(d, [(768, 30), (768, 196), (720, 196)], "translate_ack_*", 119, num=4, bus=True, seg=0, at=124)
    wire(d, [(720, 214), (792, 214), (792, 30)], "mrif_credit_grant_valid", 1, seg=1, at=140)
    wire(d, [(720, 232), (830, 232), (830, 17), (852, 17)], "riscv_hpmevt_intf[0]", 99, seg=1, at=140)
    # 3 W data in
    YS = BT + 70
    wire(d, [(62, YS), (154, YS)], "slv_w*", 297, num=3, bus=True, at=100)
    wire(d, [(184, YS), (300, YS), (300, BT + 58)], "s2w_*", 297, num=3, bus=True, seg=0, at=209)
    # W buffer status back to the Transaction Queue
    wire(d, [(360, BT), (360, 290), (588, 290), (588, 244)], "wdata_ready", 256, seg=1, at=497)
    wire(d, [(404, BT), (404, 220), (TX, 220)], "wbuf_dequeue_fifo_empty", 1, seg=1, at=478)
    # 5 issue: writes to the Issue FIFO, reads to the MRIF Agent
    wire(d, [(620, 244), (620, BT + 6), (510, BT + 6)], "qout_*", 137, num=5, bus=True, seg=0, at=(262 + WT) / 2)
    wire(d, [(668, 244), (668, BT)], "r2m_ar*", 127, num=5, bus=True, at=(254 + WT) / 2)
    wire(d, [(690, 244), (690, BT)], "mrif_*", 44, at=(254 + WT) / 2)
    wire(d, [(712, BT), (712, 244)], "mrif_done", 1, at=298, wa=32)
    # 6 to the MRIF Agent and on to memory
    wire(d, [(510, BT + 24), (CL + 2, BT + 24)], "w2m_aw*", 127, num=6, bus=True, at=584)
    wire(d, [(370, BT + 58), (370, YS), (610, YS), (610, BT + 42), (CL + 8, BT + 42)], "w2m_w*", 297,
         num=6, bus=True, seg=1, at=498)
    wire(d, [(cl.r - 10, BT + 14), (848, BT + 14), (848, 132), (QX, 132)], "mst_w2m_*", "127+297", num=6, bus=True,
         seg=1)
    wire(d, [(cl.r - 2, BT + 28), (874, BT + 28), (874, 190), (QX, 190)], "mst_r2m_*", 127, bus=True, seg=1)
    wire(d, [(QX + 84, 132), (1006, 132)], None, None, bus=True)
    wire(d, [(QX + 84, 190), (1006, 190)], None, None, bus=True)
    wire(d, [(1036, 138), (XM, 138)], "mst_aw*", 127, num=6, bus=True, at=1080)
    wire(d, [(1036, 168), (XM, 168)], "mst_w*", 297, num=6, bus=True, at=1080)
    wire(d, [(1036, 198), (XM, 198)], "mst_ar*", 127, num=6, bus=True, at=1080)
    # 8 faulted requests to the Error Responder, its responses into the response paths
    YR = 526
    YB = er.b + 22
    wire(d, [(QX + 42, 216), (QX + 42, er.y)], "err_ar* / err_aw*", 127, num=8, bus=True)
    wire(d, [(QX + 42, er.b), (QX + 42, YR)], "err_r* / err_b*", 279, num=8, bus=True, at=(YB + YR - 5) / 2)
    # 7 responses from memory
    wire(d, [(XM, 460), (1036, 460)], "mst_r*", 279, num=7, bus=True, at=1101, wa=18)
    wire(d, [(XM, YB), (1036, YB)], "mst_b*", 22, num=7, bus=True, at=1101, wa=18)
    wire(d, [(1006, YR), (184, YR)], "m2r_* / r2s_*", 279, num=7, bus=True, at=560)
    wire(d, [(1006, YB), (790, YB), (790, BT + 42), (cl.r - 8, BT + 42)], "mst_m2b_*", 22, num=7, bus=True, seg=0,
         at=878)
    wire(d, [(CL + 16, cl.b - 12), (CL + 16, 492), (184, 492)], "m2b_* / b2s_*", 22, num=7, bus=True, seg=1, at=420)
    wire(d, [(154, 492), (62, 492)], "slv_b*", 22, num=7, bus=True, at=126)
    wire(d, [(154, YR), (62, YR)], "slv_r*", 279, num=7, bus=True, at=126)
    # ================================================================ flop boundaries (RTL-checked)
    # register slices: acd_reg_slice payload[0..1] / valid[0..1] flops, all five channels
    d.cycle_cut(175, 120, 534)                       # slave register slices
    d.cycle_cut(1027, 124, 530)                      # master register slices
    # no lines through the token pool, the Transaction Queue entries, the enqueue token FIFO, the
    # W Data RAM or the Issue FIFO: each holds its content for several cycles (single-cycle rule)
    # single registered wires: flop at the source end, short cut through it
    # mrif_credit_grant_valid and riscv_hpmevt_intf[0] (one column, one line)
    for cy in (214, 232):
        d.flop(780, cy)
    d.cycle_cut(780, 214, 232)
    # mrif_* (TQ register) and mrif_done (MRIF Agent register): one row, one line
    for cx in (690, 712):
        d.flop(cx, 258, horizontal_wire=False)
    d.cycle_cut(258, 690, 712, vertical=False)
    # wdata_ready is a per-token status vector held for many cycles: no flop / line
    for cx, cy, e in ((QX + 42, er.b + 8, 20),):
        # err_r* / err_b*
        d.flop(cx, cy, horizontal_wire=False)
        d.cycle_cut(cy, cx, cx, vertical=False, ext=e)
    # per-configuration values
    d.param_table(190, OB + 16, [44, 150, 46, 60, 290], [
        ["S.No.", "Parameter", "LITE", "Default", "Description"],
        ["1", "Bus token width", "8", "6", "Width of s2q_token and the token fields"],
        ["2", "Bus tokens", "256", "64", "Token pool and order-queue depth"],
        ["3", "Issue FIFO width", "137", "135", "16 entries, writes only"],
    ])
    d.save(path)


def tq_entry(path):
    d = Diagram(500, 330)
    st = {}
    for name, cx, cy in [("IDLE", 90, 30), ("TRANSLATE", 90, 140), ("MEM_ACC", 380, 30),
                         ("WAIT_DEPEND", 90, 270), ("WAIT_DATA", 380, 270)]:
        st[name] = d.terminal(cx, cy, 124, 30, name, fill="#dbeef4")
    # IDLE -> TRANSLATE
    d.line([(90, 45), (90, 125)])
    d.label(96, 80, "request written", anchor="start", size=7.5)
    d.label(96, 90, "(s2q_valid & s2q_ready)", anchor="start", size=7.5)
    # TRANSLATE -> MEM_ACC
    d.line([(152, 132), (340, 132), (340, 45)])
    d.label(246, 110, "translate_ack_valid, no dependency,", size=7.5)
    d.label(246, 120, "read, or write with W data present", size=7.5)
    # TRANSLATE -> WAIT_DATA
    d.line([(152, 148), (360, 148), (360, 255)])
    d.label(246, 162, "translate_ack_valid, no dependency,", size=7.5)
    d.label(246, 172, "write, no W data yet", size=7.5)
    # TRANSLATE -> WAIT_DEPEND
    d.line([(90, 155), (90, 255)])
    d.label(96, 200, "translate_ack_valid,", size=7.5, anchor="start")
    d.label(96, 210, "older entry with", size=7.5, anchor="start")
    d.label(96, 220, "same ID and direction", size=7.5, anchor="start")
    # WAIT_DEPEND -> WAIT_DATA
    d.line([(152, 270), (318, 270)])
    d.label(235, 252, "dependency gone,", size=7.5)
    d.label(235, 262, "write, no W data yet", size=7.5)
    # WAIT_DEPEND -> MEM_ACC
    d.line([(90, 285), (90, 310), (470, 310), (470, 30), (442, 30)])
    d.label(280, 322, "dependency gone, read, or write with W data present", size=7.5)
    # WAIT_DATA -> MEM_ACC
    d.line([(410, 255), (410, 45)])
    d.label(416, 150, "W data", size=7.5, anchor="start")
    d.label(416, 160, "present", size=7.5, anchor="start")
    # MEM_ACC -> IDLE
    d.line([(318, 30), (152, 30)])
    d.label(235, 18, "issued (qout_valid & qout_ready)", size=7.5)
    # self loops are implicit: each state holds until its exit condition
    d.save(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    bus_handler(os.path.join(OUT, "fig-05-01-bus-handler.svg"))
    # fig-05-02 / fig-06-02 / fig-12-02 (state diagrams) are drawn by states.py

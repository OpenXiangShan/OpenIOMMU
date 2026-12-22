"""Flowcharts of chapter 6 and 7 (document chapters ch05 and ch06): the MRIF Agent write and the life of a
TLB Queue entry request. Same family as Figure 9-3 (Context Walk Flow) and Figure 14-1 (MSI Engine Flow):
green terminals, white action boxes, white diamonds with Y / N on the exits, pale outcome boxes, red
call-out numbers that match the numbered list of the chapter. Where a box is one state of the entry's
state machine, the state name is written small in italics at the top of the box (as in Figure 7-2).
"""
import os
from xml.sax.saxutils import escape

from svgdiag import Diagram, Box, LINE
from svgdiag_v2 import DiagramV2
import wirealign  # noqa: F401  (installs the visible arrowheads of rule 6.10 on the kit Diagram)

HERE = os.path.dirname(os.path.abspath(__file__))
OK = "#e6f2e5"       # terminals and good outcomes (as Figure 14-1)
ERR = "#fff3e6"      # error outcomes (as Figure 14-1)
Y, N = "Y", "N"


def sbox(d, cx, cy, w, h, text, state=None, fill="#ffffff", size=8, term=False, bold=False):
    """Action box (or rounded terminal with term=True); with `state`, the state name of the entry is
    written small in italics on the first line."""
    F = Diagram.FS
    lines = text.split("\n")
    ss = 7
    val = (f'<i><font style="font-size:{ss * F:.1f}px">{escape(state)}</font></i><br>' if state else "")
    val += "<br>".join((f"<b>{escape(l)}</b>" if bold else escape(l)) for l in lines)
    rx = h / 2 if term else 0
    st = d._box_style(fill, LINE, 0.75, rx, None, h) + f"fontSize={size};"
    d._cell(cx - w / 2, cy - h / 2, w, h, val, st)
    d._mute += 1
    d.rect(cx - w / 2, cy - h / 2, w, h, fill=fill, rx=rx)
    lh = size * F * 1.2
    sh = ss * F * 1.2 if state else 0
    tot = sh + lh * len(lines)
    y = cy - tot / 2
    if state:
        d._t(cx, y + ss * F * 0.95, state, size=ss, style="italic")
        y += sh
    for ln in lines:
        d._t(cx, y + size * F * 0.95, ln, size=size, weight="bold" if bold else "normal")
        y += lh
    d._mute -= 1
    return Box(cx - w / 2, cy - h / 2, w, h)


def lab(d, x, y, s, anchor="start", size=7.5):
    d.label(x, y, s, size=size, anchor=anchor)


def mrif_flow(path):
    d = DiagramV2(520, 452)
    A, B1, B2 = 180, 432, 392              # main column, fault box, store-error box
    t0 = sbox(d, A, 20, 190, 24, "MRIF write from the Issue FIFO", fill=OK, size=8.5, term=True, bold=True)
    q1 = d.decision(A, 84, 196, 60, "One 4-byte beat and\ninterrupt identity\nless than 2048?", size=8)
    a2 = sbox(d, A, 168, 236, 46, "Take the identity from the 32-bit word\nselected by address bits [4:2]: pending\nword = bits [10:6], bit = bits [5:0]")
    a3 = sbox(d, A, 230, 200, 34, "One 4-byte atomic SET store\nto the interrupt file")
    q4 = d.decision(A, 296, 150, 50, "B response of\nthe store OKAY?", size=8)
    a5 = sbox(d, A, 378, 236, 46, "Notice MSI: 4-byte write of the notice\nidentity to the notice page; its B\nresponse goes to the device")
    dn = sbox(d, A, 434, 196, 26, "Done to the Transaction Queue", fill=OK, size=8.5, term=True, bold=True)
    fb = sbox(d, B1, 84, 150, 46, "Sent on as faulted:\nError Responder returns\nB response DECERR", fill=ERR)
    eb = sbox(d, B2, 296, 128, 34, "Error B response of\nthe store to the device", fill=ERR)

    d.line([(A, t0.b), (A, q1.t)])
    d.line([(A, q1.b), (A, a2.t)]); lab(d, A + 6, q1.b + 11, Y)
    d.line([(A, a2.b), (A, a3.t)])
    d.line([(A, a3.b), (A, q4.t)])
    d.line([(A, q4.b), (A, a5.t)]); lab(d, A + 6, q4.b + 11, "Y: B response kept in the agent")
    d.line([(A, a5.b), (A, dn.t)])
    d.line([(q1.r, q1.cy), (fb.l, q1.cy)]); lab(d, (q1.r + fb.l) / 2, q1.cy - 5, N, anchor="middle")
    d.line([(q4.r, q4.cy), (eb.l, q4.cy)]); lab(d, (q4.r + eb.l) / 2, q4.cy - 5, N, anchor="middle")
    xf = fb.r - 22
    d.line([(xf, fb.b), (xf, dn.cy), (dn.r, dn.cy)])
    d.line([(B2, eb.b), (B2, dn.cy)], arrow=None)
    d.junction(B2, dn.cy)
    # call-outs: numbers of the list in the chapter
    for n, (x, y) in enumerate(((q1.l + 20, q1.cy - 22), (a2.l - 9, a2.cy), (a3.l - 9, a3.cy),
                                (q4.l + 14, q4.cy - 20), (a5.l - 9, a5.cy), (dn.l - 9, dn.cy)), start=1):
        d.callout(x, y, n)
    d.save(path)


def tlbq_flow(path):
    d = DiagramV2(600, 800)
    L, A, B, C = 74, 262, 462, 584          # loop lane, main column, right column, OUTPUT lane
    t0 = sbox(d, A, 22, 170, 32, "Request accepted", state="IDLE", fill=OK, size=8.5, term=True, bold=True)
    q1 = d.decision(A, 88, 196, 60, "Mode Off or Bare, or\ndevice ID too wide for\nthe directory mode?", size=8)
    a2 = sbox(d, A, 160, 170, 40, "Look up the Micro TLB;\non a miss, the Main TLB", state="LOOKUP")
    q3 = d.decision(A, 222, 92, 40, "Hit?", size=8)
    qd = d.decision(B, 222, 166, 64, "Write of a normal entry,\ncached D = 0, and\nSADE or GADE on?", size=7.5)
    ai = sbox(d, B, 300, 150, 40, "Invalidate the page in\nits own TLB", state="TRANSLATE")
    q4 = d.decision(A, 294, 150, 48, "Older identical\nrequest waiting?", size=8)
    wd = sbox(d, L, 294, 120, 40, "Wait until the older\nentries are done", state="WAIT_DEPEND")
    rl = sbox(d, L, 222, 120, 40, "Send the lookup\nagain", state="RELOOK")
    a5 = sbox(d, A, 366, 170, 40, "Send the walk request\nto the ATD", state="TRANSLATE")
    q6 = d.decision(A, 440, 170, 56, "Walk result (after own\ninvalidation, if any)?", size=8)
    up = sbox(d, B, 440, 150, 40, "Write the result into\nthe Main TLB", state="UPDATE")
    ua = sbox(d, B, 506, 150, 40, "Wait for the update\nacknowledgement", state="UPACK")
    q6b = d.decision(A, 516, 112, 44, "Read or\nwrite?", size=8)
    am = sbox(d, A, 584, 150, 40, "Wait for the\nMRIF credit", state="MRIF")
    a7 = sbox(d, A, 654, 210, 40, "Check the result; return the\nresponse to the Bus Handler", state="OUTPUT")
    q8 = d.decision(A, 724, 150, 48, "Fault found by\nthe entry?", size=8)
    a8 = sbox(d, L + 6, 724, 132, 52, "Send the fault report\nto the ATD (not sent\nif DTF is set)", state="FAULT_RPT", fill=ERR)
    te = sbox(d, A, 786, 110, 26, "IDLE", fill=OK, size=8.5, term=True, bold=True)

    # main column
    d.line([(A, t0.b), (A, q1.t)])
    d.line([(A, q1.b), (A, a2.t)]); lab(d, A + 6, q1.b + 11, N)
    d.line([(A, a2.b), (A, q3.t)])
    d.line([(A, q3.b), (A, q4.t)]); lab(d, A + 6, q3.b + 11, N)
    d.line([(A, q4.b), (A, a5.t)]); lab(d, A + 6, q4.b + 11, N)
    d.line([(A, a5.b), (A, q6.t)])
    d.line([(A, q6.b), (A, q6b.t)]); lab(d, A + 6, q6.b + 11, "MRIF")
    d.line([(A, q6b.b), (A, am.t)]); lab(d, A + 6, q6b.b + 11, "write")
    d.line([(A, am.b), (A, a7.t)])
    d.line([(A, a7.b), (A, q8.t)])
    d.line([(A, q8.b), (A, te.t)]); lab(d, A + 6, q8.b + 11, N)
    # (1) Off / Bare / too wide: straight to OUTPUT on the right lane
    d.line([(q1.r, q1.cy), (C, q1.cy), (C, a7.cy), (a7.r, a7.cy)])
    lab(d, (q1.r + C) / 2, q1.cy - 5, Y, anchor="middle")
    # (3) hit: D-bit check
    d.line([(q3.r, q3.cy), (qd.l, q3.cy)]); lab(d, (q3.r + qd.l) / 2, q3.cy - 5, Y, anchor="middle")
    d.line([(qd.r, qd.cy), (C, qd.cy)], arrow=None); lab(d, (qd.r + C) / 2, qd.cy - 5, N, anchor="middle")
    d.junction(C, qd.cy)
    d.line([(B, qd.b), (B, ai.t)]); lab(d, B + 6, qd.b + 11, Y)
    d.line([(B, ai.b), (B, a5.cy), (a5.r, a5.cy)])
    # (4) dependency loop on the left
    d.line([(q4.l, q4.cy), (wd.r, q4.cy)]); lab(d, (q4.l + wd.r) / 2, q4.cy - 5, Y, anchor="middle")
    d.line([(L, wd.t), (L, rl.b)])
    d.line([(L, rl.t), (L, a2.cy), (a2.l, a2.cy)])
    # (6) walk result
    d.line([(q6.r, q6.cy), (up.l, q6.cy)]); lab(d, (q6.r + up.l) / 2, q6.cy - 5, "other", anchor="middle")
    d.line([(B, up.b), (B, ua.t)])
    d.line([(B, ua.b), (B, a7.cy)], arrow=None)
    d.junction(B, a7.cy)
    XL = 24
    d.line([(q6.l, q6.cy), (XL, q6.cy), (XL, a7.cy), (a7.l, a7.cy)])
    lab(d, (q6.l + XL) / 2 + 4, q6.cy - 16, "failure or", anchor="middle")
    lab(d, (q6.l + XL) / 2 + 4, q6.cy - 5, "do-not-cache", anchor="middle")
    d.line([(q6b.l, q6b.cy), (XL, q6b.cy)], arrow=None); lab(d, (q6b.l + XL) / 2, q6b.cy - 5, "read", anchor="middle")
    d.junction(XL, q6b.cy)
    # (8) fault report
    d.line([(q8.l, q8.cy), (a8.r, q8.cy)]); lab(d, (q8.l + a8.r) / 2, q8.cy - 5, Y, anchor="middle")
    d.line([(a8.cx, a8.b), (a8.cx, te.cy), (te.l, te.cy)])
    # call-outs
    pts = ((q1.l + 22, q1.cy - 22), (a2.r + 9, a2.cy), (q3.l - 2, q3.cy - 14), (q4.l + 14, q4.cy - 20),
           (a5.l - 9, a5.cy), (q6.l + 18, q6.cy - 22), (a7.l - 9, a7.t - 2), (q8.r + 2, q8.cy - 16))
    for n, (x, y) in enumerate(pts, start=1):
        d.callout(x, y, n)
    d.save(path)


if __name__ == "__main__":
    for ch in ("ch05", "ch06"):
        os.makedirs(os.path.join(HERE, "..", ch), exist_ok=True)
    mrif_flow(os.path.join(HERE, "..", "ch05", "fig-05-03-mrif-flow.svg"))
    tlbq_flow(os.path.join(HERE, "..", "ch06", "fig-06-04-tlbq-flow.svg"))

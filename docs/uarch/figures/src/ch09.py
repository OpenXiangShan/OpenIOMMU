"""Chapter 9 figures: Page Table Walker."""
import os
from svgdiag import Diagram
import wirealign  # noqa: F401  (installs the visible arrowheads of rule 6.10 on the kit Diagram)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ch09")


def ptw_nested(path):
    """Two-Stage Walk Order. Red call-outs = the numbered steps of the two-stage walk in the chapter."""
    d = Diagram(356, 496)
    G1, G2 = "#dbeef4", "#fde9d9"     # first-stage steps, second-stage steps
    X, W = 108, 160                   # main column centre and box width (room on the left for call-outs)
    t0 = d.terminal(X, 15, 80, 22, "START")
    a1 = d.action(X, 51, W, 22, "Look up S1PTC", fill=G1)
    a2 = d.action(X, 92, W, 32, "Look up S2PTC with GPA of\nfirst-stage root PTE", fill=G2)
    a3 = d.action(X, 138, W, 32, "Walk second stage from S2PTC\nhit level or second-stage root", fill=G2)
    a4 = d.action(X, 184, W, 38, "Read first-stage PTE at the\nphysical address; write its\nline into S1PTC", fill=G1)
    q1 = d.decision(X, 240, 116, 44, "First-stage\nleaf?")
    a5 = d.action(278, 240, 128, 32, "Look up S2PTC with GPA\nof next first-stage PTE", fill=G2)
    ad1 = d.action(X, 298, W, 32, "Store with SADE: write the\nD bit of the first-stage leaf", fill=G1)
    a6 = d.action(X, 344, W, 32, "Form final GPA from leaf page\nnumber and IOVA offset", fill=G1)
    a7 = d.action(X, 390, W, 32, "Look up S2PTC; walk second\nstage for the final GPA", fill=G2)
    ad2 = d.action(X, 436, W, 32, "Store with GADE: write the\nD bit of the final leaf", fill=G2)
    t1 = d.terminal(X, 478, 150, 24, "Final physical address", fill="#c6e0b4", size=8.5)
    for a, b in ((t0, a1), (a1, a2), (a2, a3), (a3, a4), (a4, q1), (ad1, a6), (a6, a7), (a7, ad2), (ad2, t1)):
        d.line([(X, a.b), (X, b.t)])
    d.line([(q1.r, q1.cy), (a5.l, q1.cy)]); d.label((q1.r + a5.l) / 2, q1.cy - 4, "N")
    d.line([(a5.cx, a5.t), (a5.cx, a3.cy), (a3.r, a3.cy)])
    d.line([(X, q1.b), (X, ad1.t)]); d.label(X + 5, q1.b + 9, "Y", anchor="start")
    d.legend_box(226, 426, [(G1, "First-stage step"), (G2, "Second-stage step")])
    # call-outs: the step numbers of the list in the chapter (steps 1 and 5 have two boxes each)
    for n, box in ((1, a1), (1, a2), (2, a3), (3, a4), (4, a5), (5, a6), (5, a7)):
        if box is a5:
            d.callout(a5.cx, a5.b + 9, n)
        else:
            d.callout(box.l - 9, box.cy, n)
    d.save(path)


def _state(d, cx, cy, r, name, size, ghost=False):
    """A state circle whose italic name may take two lines (split at "\n"). ghost=True: dashed white circle,
    a state whose own transitions are drawn in the other PTW state figure."""
    from xml.sax.saxutils import escape
    f = size * Diagram.FS
    lines = name.split("\n")
    fill = "#ffffff" if ghost else d.FSM_FILL
    dash = "dashed=1;dashPattern=4 3;" if ghost else ""
    d._cell(cx - r, cy - r, 2 * r, 2 * r, "<br>".join(f"<i>{escape(l)}</i>" for l in lines),
            f"ellipse;whiteSpace=wrap;html=1;fillColor={fill};strokeColor={d.FSM_STROKE};strokeWidth=1;{dash}"
            f"fontSize={size};spacing=0;")
    d._mute += 1
    da = ' stroke-dasharray="4 3"' if ghost else ""
    d.items.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r:.1f}" fill="{fill}" '
                   f'stroke="{d.FSM_STROKE}" stroke-width="1"{da}/>')
    lh = 1.2 * f
    for i, l in enumerate(lines):
        d._t(cx, cy + 0.35 * f + (i - (len(lines) - 1) / 2) * lh, l, size=size, style="italic")
    d._mute -= 1
    return (cx, cy, r)


PTW_LABEL = {"PTW_LOOKUP_DELAY": "PTW_LOOKUP_\nDELAY", "PTW_LOOKUP_REQ": "PTW_LOOKUP_\nREQ",
             "PTW_LOOKUP_ACK": "PTW_LOOKUP_\nACK", "PTW_MSI_DELAY": "PTW_MSI_\nDELAY"}
NS, LS = 7.5, 6.8                              # state-name and condition sizes of the PTW state figures


def _ptw_radius():
    import math
    f = NS * Diagram.FS
    return round(1.08 * math.hypot(len("PTW_LOOKUP_") * f * 0.56 / 2 + 6, 1.2 * f), 1)


def _ghost_note(d, x, y, r):
    """Legend of the dashed circle."""
    rr = 7
    d.items.append(f'<circle cx="{x + rr:.1f}" cy="{y:.1f}" r="{rr}" fill="#ffffff" stroke="#000000" '
                   f'stroke-width="1" stroke-dasharray="4 3"/>')
    d._cell(x, y - rr, 2 * rr, 2 * rr, "", "ellipse;html=1;fillColor=#ffffff;strokeColor=#000000;dashed=1;dashPattern=4 3;")
    d._t(x + 2 * rr + 5, y + 0.35 * LS * Diagram.FS, "State drawn with its own transitions in the other PTW state figure",
         size=LS, anchor="start")


def ptw_lookup_states(path):
    """PTW states, part 1: lookup (iommu_atd_ptw.sv:556-640, 856-866). T1 .. T16."""
    d = Diagram(600, 650)
    r = _ptw_radius()
    C, Lx, Rx = 300, 100, 500
    P = {"IDLE": (C, 50), "ERROR": (Rx, 50), "PTW_END": (Lx, 185), "PTW_LOOKUP_DELAY": (C, 185),
         "PTW_LOOKUP_REQ": (C, 320), "PTW_MSI_DELAY": (Rx, 260), "PTW_LOOKUP_ACK": (C, 455)}
    G = {"S1_Lk_PTE": (Lx, 400), "S1_Lk_REQ": (Lx, 555), "S2_Lk_PTE": (Rx, 400), "S2_Lk_REQ": (Rx, 555)}
    S = {n: _state(d, x, y, r, PTW_LABEL.get(n, n), NS) for n, (x, y) in P.items()}
    S.update({n: _state(d, x, y, r, n, NS, ghost=True) for n, (x, y) in G.items()})
    d.fsm_start(S["IDLE"], ang=180, length=30)
    ex, ey, _ = S["ERROR"]
    d.line([(ex + r + 40, ey), (ex + r, ey)], sw=1)
    d._t(ex + r + 4, ey - 0.9 * LS * Diagram.FS, "T16: fault", size=LS, anchor="start")
    d._t(ex + r + 4, ey + 1.5 * LS * Diagram.FS, "in any state", size=LS, anchor="start")
    A = lambda a, b, lab, via, **k: d.fsm_arc(S[a], S[b], lab, via=via, size=LS, **k)
    A("IDLE", "PTW_LOOKUP_DELAY", "T1: request\nwaiting", (C + 14, 118))
    A("PTW_LOOKUP_DELAY", "PTW_END", "T2: both stages Bare, or\nrecord marked faulty by CDW", (200, 200), side=-1)
    A("PTW_LOOKUP_DELAY", "PTW_LOOKUP_REQ", "T3: otherwise", (C + 14, 253))
    A("PTW_LOOKUP_REQ", "PTW_LOOKUP_ACK", "T4: lookup\naccepted", (C + 18, 388))
    A("PTW_LOOKUP_REQ", "PTW_MSI_DELAY", "T5: MSI write,\nfirst stage Bare", (400, 272))
    A("PTW_LOOKUP_ACK", "PTW_LOOKUP_REQ", "T6: S1PTC answer,\nsecond stage on", (C - 18, 388), t=0.62)
    A("PTW_LOOKUP_ACK", "S1_Lk_PTE", "T7: S1PTC hit at\nlevel k = 3..1", (200, 418), ea=188)
    A("PTW_LOOKUP_ACK", "PTW_END", "T8: S1PTC hit\nat level 0", (175, 322), side=-1, t=0.5, ea=158)
    A("PTW_LOOKUP_ACK", "S1_Lk_REQ", "T9: S1PTC miss: k = 3\n(Sv48) or 2 (Sv39)", (200, 525), side=-1)
    A("PTW_LOOKUP_ACK", "S2_Lk_PTE", "T10: S2PTC hit\nat level k", (400, 448), side=-1, ea=2)
    A("PTW_LOOKUP_ACK", "S2_Lk_REQ", "T11: S2PTC miss: k = 3\n(Sv48x4) or 2 (Sv39x4)", (400, 525))
    A("PTW_LOOKUP_ACK", "PTW_MSI_DELAY", "T12: S1PTC hit,\nMSI address", (425, 362), t=0.55, side=-1, ea=32)
    A("PTW_MSI_DELAY", "S2_Lk_PTE", "T13: next\ncycle (k = 1)", (Rx + 16, 330))
    A("PTW_END", "IDLE", "T14: walk result\nwritten", (180, 95))
    A("ERROR", "IDLE", "T15: result written,\nFault Queue ready", (400, 36))
    _ghost_note(d, 40, 625, r)
    d.save(path)


def ptw_walk_states(path):
    """PTW states, part 2: level walk and D-bit write (iommu_atd_ptw.sv:670-855). T17 .. T34."""
    d = Diagram(640, 700)
    r = _ptw_radius()
    C, Lx, Rx = 300, 100, 500
    P = {"S1_Lk_PTE": (Lx, 185), "S2_Lk_PTE": (Rx, 185), "S1_Lk_REQ": (Lx, 330), "S2_Lk_REQ": (Rx, 330),
         "AW_REQ_S1": (Lx, 475), "AW_REQ": (C, 475), "B_RESP": (Rx, 475), "W_DATA": (C, 610)}
    # PTW_LOOKUP_REQ is shown twice, so that T33 stays short
    G = {"IDLE": (410, 50), "PTW_LOOKUP_REQ": (C, 185), "PTW_END": (C, 330), "REQ2": (Rx, 620)}
    S = {n: _state(d, x, y, r, PTW_LABEL.get(n, n), NS) for n, (x, y) in P.items()}
    S.update({n: _state(d, x, y, r, PTW_LABEL.get(n.replace("REQ2", "PTW_LOOKUP_REQ"), n.replace("REQ2", "PTW_LOOKUP_REQ")), NS, ghost=True)
              for n, (x, y) in G.items()})
    A = lambda a, b, lab, via, **k: d.fsm_arc(S[a], S[b], lab, via=via, size=LS, **k)
    A("S1_Lk_REQ", "S1_Lk_PTE", "T17: read\naccepted", (Lx + 18, 258))
    A("S1_Lk_PTE", "S1_Lk_REQ", "T18: non-leaf,\nsecond stage\noff: k - 1", (Lx - 18, 258))
    A("S1_Lk_PTE", "PTW_LOOKUP_REQ", "T19: second stage on,\nno D-bit write", (200, 170))
    A("S1_Lk_PTE", "AW_REQ_S1", "T20: second stage on, leaf needs D bit", (30, 330))
    A("S1_Lk_PTE", "AW_REQ", "T21: second stage off,\nleaf needs D bit", (262, 385), t=0.5, side=-1, ea=-24)
    A("S1_Lk_PTE", "PTW_END", "T22: second stage off,\nleaf, no D-bit write", (205, 245), t=0.6, ea=-8)
    A("S1_Lk_PTE", "S2_Lk_PTE", "T23: k = 0, MSI address (k = 1)", (C, 110), t=0.3)
    A("S2_Lk_REQ", "S2_Lk_PTE", "T24: read\naccepted", (Rx - 18, 258), t=0.3)
    A("S2_Lk_PTE", "S2_Lk_REQ", "T25: non-leaf, or\nMSI at k = 1:\nk - 1", (Rx + 18, 258))
    A("S2_Lk_PTE", "S1_Lk_REQ", "T26: leaf of a first-stage\ntable: counted level", (C, 268), t=0.3, side=-1)
    A("S2_Lk_PTE", "IDLE", "T27: leaf for a CDW\nprocess-directory pointer", (480, 100))
    A("S2_Lk_PTE", "AW_REQ", "T28: final leaf\nneeds D bit", (385, 345), t=0.42, side=-1)
    A("S2_Lk_PTE", "PTW_END", "T29: final leaf or MSI\nPTE, no D-bit write", (400, 250), t=0.62, side=-1)
    A("AW_REQ_S1", "W_DATA", "T30: address\naccepted", (175, 570))
    A("AW_REQ", "W_DATA", "T31: address\naccepted", (C + 16, 542))
    A("W_DATA", "B_RESP", "T32: data\naccepted", (425, 570))
    A("B_RESP", "PTW_END", "T34: OKAY, ID 6", (410, 420), t=0.3)
    A("B_RESP", "REQ2", "T33: OKAY,\nID 5", (Rx + 18, 548))
    _ghost_note(d, 40, 670, r)
    d.save(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ptw_nested(os.path.join(OUT, "fig-09-01-ptw-nested.svg"))
    ptw_lookup_states(os.path.join(OUT, "fig-09-02a-ptw-lookup-states.svg"))
    ptw_walk_states(os.path.join(OUT, "fig-09-02b-ptw-walk-states.svg"))

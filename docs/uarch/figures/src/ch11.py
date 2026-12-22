"""Chapter 12 figures (file ch11-invalidation): state machines of the invalidation entries.

Circle style (as states.py): each state a circle with its italic name only; curved transitions with the
condition along the curve; the reset state has an entry arrow. Names without the RTL prefix S_.
"""
import os

from svgdiag import Diagram
import wirealign  # noqa: F401  (installs the visible arrowheads of rule 6.10 on the kit Diagram)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ch11")


def acd_inv_entry(path):
    """ACD invalidation entry (iommu_acd_inv_entry.sv:94-141). One state machine serves INV_REQ and FENCE_REQ;
    S_WAIT_TLBQ is commented out in the RTL and is not drawn."""
    d = Diagram(560, 330)
    names = ["IDLE", "WAIT_RDY", "WAIT_ACK", "ACK", "WAIT_FENCE"]
    r = d.fsm_radius(names)
    P = {"IDLE": (70, 160), "WAIT_RDY": (215, 50), "WAIT_ACK": (380, 50), "ACK": (500, 160),
         "WAIT_FENCE": (285, 275)}
    S = {n: d.fsm_state(x, y, r, n) for n, (x, y) in P.items()}
    d.fsm_start(S["IDLE"], ang=180, length=24)
    d.fsm_arc(S["IDLE"], S["WAIT_RDY"], "INV_REQ written\ninto the entry", via=(118, 82))
    d.fsm_arc(S["WAIT_RDY"], S["WAIT_ACK"], "granted to the Main TLB", via=(297, 32))
    d.fsm_arc(S["WAIT_ACK"], S["ACK"], "TLBs done\n(acknowledged)", via=(468, 82))
    d.fsm_arc(S["IDLE"], S["WAIT_FENCE"], "FENCE_REQ written\ninto the entry", via=(150, 250), side=1)
    d.fsm_arc(S["WAIT_FENCE"], S["ACK"], "older commands and recorded\nbus transactions done", via=(420, 250))
    d.fsm_arc(S["ACK"], S["IDLE"], "INV_ACK or FENCE_ACK accepted", via=(285, 168))
    d.save(path)


def atd_inv_entry(path):
    """Entry of the ATD Invalidation Engine (iommu_atd_inv_entry.sv:62-96)."""
    d = Diagram(540, 330)
    names = ["IDLE", "WAIT_CACHE", "WAIT_ACK", "WAIT_FENCE"]
    r = d.fsm_radius(names)
    P = {"IDLE": (75, 165), "WAIT_CACHE": (270, 50), "WAIT_ACK": (465, 165), "WAIT_FENCE": (270, 280)}
    S = {n: d.fsm_state(x, y, r, n) for n, (x, y) in P.items()}
    d.fsm_start(S["IDLE"], ang=180, length=24)
    d.fsm_arc(S["IDLE"], S["WAIT_CACHE"], "command written\n(not IOFENCE.C)", via=(150, 85))
    d.fsm_arc(S["WAIT_CACHE"], S["WAIT_ACK"], "granted; all four\ncaches take it", via=(390, 85))
    d.fsm_arc(S["WAIT_ACK"], S["IDLE"], "all four caches acknowledged", via=(270, 140))
    d.fsm_arc(S["IDLE"], S["WAIT_FENCE"], "IOFENCE.C written", via=(150, 250), side=1)
    d.fsm_arc(S["WAIT_FENCE"], S["IDLE"], "entries in use at its\narrival are done", via=(190, 200))
    d.save(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    acd_inv_entry(os.path.join(OUT, "fig-11-02-acd-inv-entry-states.svg"))
    atd_inv_entry(os.path.join(OUT, "fig-11-03-atd-inv-entry-states.svg"))

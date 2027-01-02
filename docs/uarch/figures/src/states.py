"""State diagrams of the OpenIOMMU uArch specification, in the circle style:
each state is a circle holding only its name, transitions are curved
arrows with their condition written along the curve, and the reset state has an entry arrow."""
import os

from svgdiag import Diagram
import wirealign  # noqa: F401  (installs the visible arrowheads of rule 6.10 on the kit Diagram)

FIG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def tq_entry(path):
    """Transaction Queue entry (iommu_acd_bus_handler_trans_queue_entry.sv, 3-bit state)."""
    d = Diagram(600, 400)
    names = ["IDLE", "TRANSLATE", "WAIT_DEPEND", "WAIT_DATA", "MEM_ACC"]
    r = d.fsm_radius(names)
    S = {}
    for n, code, x, y in [("IDLE", "000", 105, 62), ("MEM_ACC", "111", 500, 62),
                          ("TRANSLATE", "001", 105, 335), ("WAIT_DATA", "100", 500, 335),
                          ("WAIT_DEPEND", "010", 385, 220)]:
        S[n] = d.fsm_state(x, y, r, n)
    d.fsm_start(S["IDLE"], ang=180)
    d.fsm_arc(S["MEM_ACC"], S["IDLE"], "issued (qout_valid & qout_ready)", bend=0.08)
    d.fsm_arc(S["IDLE"], S["TRANSLATE"], "request written\n(update_i)", bend=-0.1)
    d.fsm_arc(S["TRANSLATE"], S["MEM_ACC"], "translate_ack_valid, no dependency,\nread, or write with W data present",
              bend=0.06, t=0.4)
    d.fsm_arc(S["TRANSLATE"], S["WAIT_DEPEND"], "translate_ack_valid, older entry\nwith same ID and direction",
              bend=-0.06, t=0.45)
    d.fsm_arc(S["TRANSLATE"], S["WAIT_DATA"], "translate_ack_valid, no dependency,\nwrite, no W data yet", bend=-0.06)
    d.fsm_arc(S["WAIT_DEPEND"], S["MEM_ACC"], "dependency gone, read, or\nwrite with W data present",
              bend=-0.08, t=0.5)
    d.fsm_arc(S["WAIT_DEPEND"], S["WAIT_DATA"], "dependency gone,\nwrite, no W data yet", bend=-0.12)
    d.fsm_arc(S["WAIT_DATA"], S["MEM_ACC"], "W data\npresent", bend=-0.12)
    d.save(path)


def tlb_queue_entry(path):
    """TLB Queue entry (iommu_acd_tlb_queue_entry.sv, 4-bit state)."""
    d = Diagram(680, 620)
    names = ["IDLE", "LOOKUP", "WAIT_DEPEND", "RELOOK", "TRANSLATE", "MRIF", "UPDATE", "UPACK",
             "OUTPUT", "FAULT_RPT"]
    r = d.fsm_radius(names)
    P = {"IDLE": ("0000", 100, 300), "WAIT_DEPEND": ("0001", 120, 62), "RELOOK": ("0111", 400, 62),
         "LOOKUP": ("0010", 260, 215), "TRANSLATE": ("0011", 500, 215), "MRIF": ("1101", 470, 400),
         "UPDATE": ("0100", 625, 355), "UPACK": ("1100", 560, 560), "OUTPUT": ("0101", 340, 545),
         "FAULT_RPT": ("1111", 100, 545)}
    S = {n: d.fsm_state(x, y, r, n) for n, (c, x, y) in P.items()}
    d.fsm_start(S["IDLE"], ang=180, length=22)
    d.fsm_arc(S["IDLE"], S["LOOKUP"], "request accepted", via=(170, 240))
    d.fsm_arc(S["LOOKUP"], S["WAIT_DEPEND"], "miss, older\nidentical request", via=(170, 145))
    d.fsm_arc(S["WAIT_DEPEND"], S["RELOOK"], "older one done", via=(260, 40))
    d.fsm_arc(S["RELOOK"], S["LOOKUP"], "next cycle\n(lookup re-issued)", via=(350, 150))
    d.fsm_arc(S["LOOKUP"], S["TRANSLATE"], "miss, no dependency; or\nhit needing a D-bit update", via=(380, 225), side=-1)
    d.fsm_loop(S["TRANSLATE"], 70, "stays: walk result while own\nD-bit invalidation pends", spread=24, reach=0.9)
    d.fsm_arc(S["LOOKUP"], S["OUTPUT"], "hit", via=(295, 380), side=-1)
    d.fsm_arc(S["TRANSLATE"], S["OUTPUT"], "walk failed, do-not-cache,\nor MRIF read", via=(392, 380), side=-1)
    d.fsm_arc(S["TRANSLATE"], S["MRIF"], "MRIF write", via=(500, 305))
    d.fsm_arc(S["MRIF"], S["OUTPUT"], "credit granted", via=(420, 490))
    d.fsm_arc(S["TRANSLATE"], S["UPDATE"], "other result", via=(585, 265))
    d.fsm_arc(S["UPDATE"], S["UPACK"], "accepted", via=(615, 475))
    d.fsm_arc(S["UPACK"], S["OUTPUT"], "acknowledged", via=(450, 580))
    d.fsm_arc(S["IDLE"], S["OUTPUT"], "Off or Bare mode, or device ID\nwider than the DDT mode allows",
              via=(250, 395), side=-1, t=0.4)
    d.fsm_arc(S["OUTPUT"], S["IDLE"], "accepted, no fault", via=(190, 465))
    d.fsm_arc(S["OUTPUT"], S["FAULT_RPT"], "accepted, fault found", via=(220, 580))
    d.fsm_arc(S["FAULT_RPT"], S["IDLE"], "report accepted,\nor DTF set", via=(80, 425))
    d.save(path)


def cq_states(path):
    """Command Queue engine (iommu_atd_cq.sv, 3-bit state in declaration order)."""
    d = Diagram(680, 490)
    names = ["IDLE", "FETCH", "DECODE", "IOFENCE_END", "ERROR", "DVM_SYNC", "DVM_COMP"]
    r = d.fsm_radius(names)
    P = {"IDLE": ("000", 330, 92), "DVM_COMP": ("100", 95, 180), "DVM_SYNC": ("001", 110, 405),
         "FETCH": ("010", 250, 270), "DECODE": ("011", 370, 430), "ERROR": ("110", 490, 265),
         "IOFENCE_END": ("101", 610, 410)}
    S = {n: d.fsm_state(x, y, r, n) for n, (c, x, y) in P.items()}
    d.fsm_start(S["IDLE"], ang=90, length=22)
    d.fsm_arc(S["IDLE"], S["DVM_SYNC"], "DVM Sync message", via=(165, 268))
    d.fsm_arc(S["DVM_SYNC"], S["DVM_COMP"], "ATD and ACD\nsync done", via=(70, 292))
    d.fsm_arc(S["DVM_COMP"], S["IDLE"], "read accepted", via=(200, 100))
    d.fsm_arc(S["IDLE"], S["FETCH"], "CQ on and cqt \u2260\nmasked head", via=(275, 180), side=-1)
    d.fsm_arc(S["FETCH"], S["DECODE"], "read accepted (all three\ntargets have room)", via=(295, 360))
    d.fsm_arc(S["DECODE"], S["IDLE"], "IOTINVAL, IODIR, ATS:\ncommand written; head + 1", via=(370, 260))
    d.fsm_arc(S["DECODE"], S["ERROR"], "error response, illegal or\nunknown command; head + 1\nunless IOFENCE.C", via=(450, 360))
    d.fsm_arc(S["ERROR"], S["IDLE"], "software writes 1\nto an error flag", via=(430, 160))
    d.fsm_arc(S["DECODE"], S["IOFENCE_END"], "IOFENCE.C:\nfence requested", via=(490, 455), side=-1)
    d.fsm_arc(S["IOFENCE_END"], S["IDLE"], "ATD and ACD done (AV = 1:\nwrite queued); head + 1", via=(590, 200))
    d.save(path)


if __name__ == "__main__":
    tq_entry(os.path.join(FIG, "ch05", "fig-05-02-tq-entry.svg"))
    tlb_queue_entry(os.path.join(FIG, "ch06", "fig-06-02-tlb-queue-entry.svg"))
    cq_states(os.path.join(FIG, "ch12", "fig-12-02-cq-flow.svg"))

"""Pilot P2: Figure 18-1 Top-Level Wrapper, profile H7 (overview + variants).

Starts from docs/uarch/figures/src/ch14.py integration() and keeps every block position, wire name,
width, arrow direction and call-out number (1-11). Changes (see PILOT_NOTES.md):
  * identity colours aligned with Figure 4-1: ACD orange, ATD lilac, bypass responder teal, all test
    logic (Traffic Generator, Test Control Registers, AXI Monitor) gray, Identity Override cream;
  * dashed = select / enable only: the AXI Monitor taps become solid and leave their buses at junction
    dots; the selects of the two source / bypass muxes, the Identity Override enable and the
    responder enable become dashed; mux inputs carry their select value (0 / 1);
  * junction dots at every branch (iommu_sf_rstn, hw_bypass_en, bypass_slv_*);
  * "monitor_src_sel (not connected)" becomes a stub ending in NC;
  * the APB decoder gets its encoding legend (iommu_paddr_i[15:12], from iommu_wrap.sv).
RTL-review fixes (review/rtl_g5.md, section 3): device-side 1:2 bypass demultiplexer with the dashed
hw_bypass_en select; mmio_did_pid_en and the responder hw_bypass_en stub dashed (selects); wire 9 drawn as
a 2 x 94 bus; 2 x 46 widths; ACD-ATD nets named tc_c2t_r* / tc_t2c_t* (wrapper nets).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from svgdiag_v2 import DiagramV2, Diagram   # noqa: E402
from keypanel import KeyMixin, build        # noqa: E402
from keyfit import KeyFit                   # noqa: E402

OUT = os.path.join(HERE, "..")


class D(DiagramV2):
    """Buses (more than one bit) are drawn 2 px, control wires 1 px (as ch14.D)."""
    def wire(self, pts, name=None, width=None, *a, **k):
        # a width may be a string ("2 \u00d7 94": two channels of a bus): always a bus
        k.setdefault("bus", width is not None and (isinstance(width, str) or width > 1))
        return super().wire(pts, name, width, *a, **k)

    hops = ()     # (x, y) points where a horizontal segment jumps over a vertical wire (arc)

    def line(self, pts, arrow="end", color="#000000", sw=0.8, dash=None, jump=True):
        hs = [h for h in self.hops if any(abs(a[1] - h[1]) < 0.1 and abs(b[1] - h[1]) < 0.1 and
                                          min(a[0], b[0]) < h[0] < max(a[0], b[0])
                                          for a, b in zip(pts[:-1], pts[1:]))]
        if not hs:
            return super().line(pts, arrow, color, sw, dash, jump)
        if not self._mute:
            self._edge(pts, arrow, color, sw, dash, jump=jump)
        out = f"M{pts[0][0]:.1f},{pts[0][1]:.1f}"
        for a, b in zip(pts[:-1], pts[1:]):
            on = sorted([h for h in hs if abs(a[1] - h[1]) < 0.1 and abs(b[1] - h[1]) < 0.1 and
                         min(a[0], b[0]) < h[0] < max(a[0], b[0])], key=lambda h: h[0], reverse=b[0] < a[0])
            for h in on:
                s = 1 if b[0] > a[0] else -1
                out += f" L{h[0] - s * 4:.1f},{h[1]:.1f} A4,4 0 0 {1 if s > 0 else 0} {h[0] + s * 4:.1f},{h[1]:.1f}"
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
    def tw(name, num):
        k = d.k() if hasattr(d, "k") else 1.0       # text enlarged to print at 7 pt (keyfit.py)
        return len(name or "") * 7 * k * Diagram.FS * 0.52 + ((len(str(num)) * 5.0 * Diagram.FS + 3) if num else 0) + 3

    def hw(p, name, w, num, x0, seg=0, **k):
        (ax, _), (bx, _) = p[seg], p[seg + 1]
        d.wire(p, name, w, num=num, seg=seg, pos=(x0 + tw(name, num) / 2 - ax) / (bx - ax), **k)
    return hw


def integration(path):
    d = DK(1040, 584)
    hw = _labeller(d)
    # identity colours, as in Figure 4-1 (ACD orange, ATD lilac, responder teal, test logic gray)
    TEST = dict(fill="#f5f5f5", stroke="#666666")
    ID = dict(fill="#fff4c3", stroke="#d6b656")          # Identity Override: a colour no other block uses
    AC = dict(fill="#fff5eb", stroke="#d79b00")          # pale identity tints (Figure 4-1 colours, lightened)
    AT = dict(fill="#f3eef5", stroke="#9673a6")
    RS = dict(fill="#e6f6f7", stroke="#0e8088")
    d.region(36, 16, 954, 562, "IOMMU wrapper", at="left", outer=True)
    # unavoidable crossings, drawn as arc jumps on the horizontal wire: the monitor taps cross the
    # memory-side buses, and the monitor's register port crosses the walk and ATS port wires
    d.hops = [(870, 95), (800, 130), (842, 240), (975, 290), (975, 432), (975, 456)]
    # ---------------------------------------------------------------- ports
    d.portbar(4, 50, 22, 100, "DEVICE")
    d.portbar(1010, 46, 22, 100, "MEMORY")
    d.portbar(1010, 256, 22, 70, "WALK")
    d.portbar(1010, 410, 22, 70, "ATS")
    d.portbar(4, 486, 22, 70, "APB")
    # ---------------------------------------------------------------- device to memory path
    d.block(48, 116, 94, 40, "Traffic\nGenerator", size=8, weight="normal", **TEST)
    d.mux(254, 70, 24, 80, "", out="right", inputs=[(84, "0"), (136, "1")])
    # device-side bypass demultiplexer (iommu_wrap.sv: acd_slv_*valid = src_slv_*valid & ~hw_bypass_en,
    # bypass_slv_*valid = src_slv_*valid & hw_bypass_en; readies and responses back to src_slv_* selected
    # by hw_bypass_en): output 1 = bypass path, output 0 = Identity Override and ACD
    d.mux(362, 64, 24, 62, "", out="left", inputs=[(78, "1"), (110, "0")])
    d.block(473, 91, 62, 38, "Identity\nOverride", size=8, weight="normal", **ID)
    d.block(636, 80, 90, 64, "ACD", size=10, weight="normal", **AC)
    d.mux(830, 50, 24, 90, "", out="right", inputs=[(60, "1"), (130, "0")])
    with d.align("src", wend="right"):
        d.wire([(26, 84), (254, 84)], "iommu_slv_*", 256, num=1)
        d.wire([(142, 136), (254, 136)], "traffic_axi_*", 256, num=1)
    hw([(278, 110), (362, 110)], "src_slv_*", 256, None, 288, width_at=22)
    hw([(386, 110), (473, 110)], "acd_slv_*", 256, None, 390, width_at=22)
    hw([(535, 110), (636, 110)], "acd_slv_*", 256, 2, 545, width_at=22)
    hw([(726, 130), (830, 130)], "acd_mst_*", 256, 3, 730, width_at=22)
    hw([(854, 95), (1010, 95)], "iommu_mst_*", 256, 3, 898, width_at=24)
    hw([(386, 78), (400, 78), (400, 48), (810, 48), (810, 60), (830, 60)], "bypass_slv_*", 256, 4, 420, seg=2)
    # ---------------------------------------------------------------- AXI monitor and its taps (solid)
    d.block(850, 220, 100, 40, "AXI Monitor", size=9, weight="normal", **TEST)
    # RTL (iommu_wrap.sv, u2_axi_mon): slave side = src_slv_* (source mux output, before the bypass
    # demultiplexer) plus the identity fields acd_slv_aw/aruser[53:8] after the override;
    # master side = iommu_mst_* (after the bypass mux)
    d.wire([(284, 110), (284, 28), (870, 28), (870, 220)], "src_slv_*", 256, num=11, seg=2, pos=0.62, width_at=8)
    d.junction(284, 110)
    # drawn as two pieces so that its width sits on the vertical run, clear of the arc jump at x 812
    d.wire([(539, 110), (539, 70), (800, 70), (800, 240)], "acd_slv_aw/aruser[53:8]", "2 \u00d7 46",
           num=11, seg=1, pos=0.5, width_at=30, arrow=None)
    d.wire([(800, 240), (850, 240)], None, None)
    d.junction(539, 110)
    d.wire([(892, 95), (892, 220)], "iommu_mst_*", 256, num=11, pos=0.44, width_at=26)
    d.junction(892, 95)
    # ---------------------------------------------------------------- ATD, responder and their ports
    d.block(636, 250, 90, 80, "ATD", size=10, weight="normal", **AT)
    d.block(636, 410, 100, 50, "ATS Bypass\nResponder", size=8, weight="normal", **RS)
    with d.align("link"):
        d.wire([(650, 144), (650, 250)], "tc_c2t_r*", 64, num=5)
        d.wire([(700, 250), (700, 144)], "tc_t2c_t*", 64, num=5)
    hw([(726, 290), (1010, 290)], "iommu_ds_*", 256, 6, 736, width_at=60)
    # (wirealign finds no common place for this short pair; kept as drawn)
    d.wire([(655, 330), (655, 410)], "atd_t2r_t*", 64, num=7, width_at=10)
    d.wire([(705, 410), (705, 330)], "atd_r2t_r*", 64, num=7, width_at=10)
    with d.align("tr", wend="right", start=852):
        d.wire([(1010, 432), (736, 432)], "iommu_tr_r*", 64, num=7)
        d.wire([(736, 456), (1010, 456)], "iommu_tr_t*", 64, num=7)
    # ---------------------------------------------------------------- test control registers and control nets
    d.block(290, 440, 220, 60, "Test Control\nRegisters", sub="test registers 0x000 to 0x13C (flops)",
            size=8, **TEST)
    d.wire([(290, 452), (266, 452), (266, 146)], "device_dma_or_trafficgen", 1, num=8, seg=1, sel=True)
    # identity-window compare inputs: aw/araddr (40) and aw/aruser (54) of both channels
    d.wire([(298, 110), (298, 440)], "src_slv_aw/araddr, aw/aruser", "2 \u00d7 94", num=9, width_at=18)
    d.junction(298, 110)
    # hardware bypass enable to the select of the device-side demultiplexer
    d.wire([(374, 440), (374, 122)], "hw_bypass_en", 1, num=8, sel=True, width_at=10)
    d.wire([(486, 440), (486, 129)], "mmio_did_pid_en", 1, num=8, sel=True)
    d.wire([(506, 440), (506, 129)], "aw_mmio_*, ar_mmio_*", "2 \u00d7 46", num=9)
    d.wire([(510, 446), (545, 446), (545, 270), (636, 270)], "iommu_sf_rstn", 1, num=8, seg=1, width_at=8)
    d.wire([(545, 446), (636, 446)], None, 1, width_at=8)
    d.wire([(545, 270), (545, 136), (636, 136)], None, 1, width_at=8)
    d.junction(545, 446)
    d.junction(545, 270)
    hw([(510, 480), (842, 480), (842, 136)], "hw_bypass_en", 1, 8, 730, sel=True)
    d.wire([(680, 480), (680, 460)], None, 1, width_at=8, sel=True)
    d.junction(680, 480)
    d.nc(400, 500, "down", length=10)
    d.label(405, 508, "monitor_src_sel", size=7, anchor="start")
    # ---------------------------------------------------------------- APB decode
    d.mux(132, 476, 24, 100, "", out="left")
    d.wire([(26, 520), (132, 520)], "iommu_p*", 32, num=10, pos=0.43, width_at=15)
    d.wire([(138, 480), (138, 156)], "traffic_p*", 32, num=10)
    d.wire([(156, 494), (290, 494)], "gen_p*", 32, num=10)
    hw([(156, 530), (560, 530), (560, 310), (636, 310)], "iommu_inst_p*", 32, 10, 180)
    hw([(156, 566), (975, 566), (975, 240), (950, 240)], "axi_mon_p*", 32, 10, 630)
    # encoding legend of the APB decoder (v2 D27), RTL: iommu_wrap.sv
    d.legend(153, 398, ["iommu_paddr_i[15:12]", "0x0  iommu_inst_p*", "0x1  gen_p*, traffic_p*",
                        "0xF  axi_mon_p*", "other  PREADY 0"], size=6.5, bold_first=True)
    # one-line entries (rule 6.7.5); the facts that dropped out are in the chapter text
    d.key([
        (1, "Device sources", "Device port and Traffic Generator."),
        (2, "Identity override", "Device source to the ACD."),
        (3, "Translation path", "ACD output to the memory port."),
        (4, "Bypass path", "Device source to the memory port."),
        (5, "ACD\u2013ATD Link", "Two 64-bit stream channels."),
        (6, "Table-walk port", "Memory port of the ATD."),
        (7, "ATS path", "To the ATD or the ATS Bypass Responder."),
        (8, "Control nets", "From the Test Control Registers."),
        (9, "Identity windows", "Address and user fields in, identity out."),
        (10, "Register accesses", "APB, decoded to four pages."),
        (11, "Monitoring", "Device source, identity, memory port."),
    ], side="bottom", cols=3, pt=7.5, max_lines=2, balance="lines")
    d.save(path)


if __name__ == "__main__":
    # optional argument: output .svg path (the .drawio is written next to it), e.g.
    # docs/uarch/figures/chNN/fig-NN-MM-name.svg; default: the pilot folder
    _out = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(OUT, "P2_integration.svg")
    os.makedirs(os.path.dirname(_out), exist_ok=True)
    build(integration, _out, landscape=True)

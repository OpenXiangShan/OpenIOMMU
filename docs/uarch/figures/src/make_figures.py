"""Generate every figure of the OpenIOMMU uArch specification.

Each figure is written twice, from the same drawing calls:
  figures/chNN/<name>.svg     used by the document
  figures/chNN/<name>.drawio  editable source (open in draw.io / diagrams.net)
"""
import glob
import os
import runpy

HERE = os.path.dirname(os.path.abspath(__file__))

for script in sorted(glob.glob(os.path.join(HERE, "ch[0-9][0-9].py"))):
    print("running", os.path.basename(script))
    runpy.run_path(script, run_name="__main__")

# Cache Architecture chapter: bank pipeline, lookup cabin, compare paths, Write stage, operation paths, PLRU tree
print("running cache_pipe.py")
runpy.run_path(os.path.join(HERE, "cache_pipe.py"), run_name="__main__")

# flowcharts of the MRIF Agent write and the TLB Queue entry
print("running flows.py")
runpy.run_path(os.path.join(HERE, "flows.py"), run_name="__main__")

# state diagrams (circle style) last, so they are the ones written
print("running states.py")
runpy.run_path(os.path.join(HERE, "states.py"), run_name="__main__")

# figures redrawn with the v2 rules (kit extension svgdiag_v2.py); run last so they are the ones written
for script, out in (("p1_bus_handler.py", "ch05/fig-05-01-bus-handler.svg"),
                    ("p2_integration.py", "ch17/fig-17-01-integration.svg"),
                    ("p3_interrupt_logic.py", "ch13"),   # writes fig-13-02a and fig-13-02b
                    ("ch04_blocks.py", "ch04/fig-04-04-blocks.svg")):
    print("running", script)
    import sys
    sys.argv = [script, os.path.join(HERE, "..", out)]
    runpy.run_path(os.path.join(HERE, script), run_name="__main__")

# waveforms (timing diagrams) from figures/chNN/wave-*.json
print("running waves.py")
runpy.run_path(os.path.join(HERE, "waves.py"), run_name="__main__")

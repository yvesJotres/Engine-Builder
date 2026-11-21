"""Similarity of K45R sim idle renders to the owner's Cbr and Cbr2 idle (percent), using similarity.py's measures.
  python tools/diagnostics/audio_lab/k45r_similarity.py label=render.wav [label=render.wav ...]
Real windows: Cbr 16.9-22.2 s, Cbr2 41.8-47.0 s. Sim window 0.5-5.5 s. The ceiling is Cbr against Cbr2 (two real takes of the same bike)."""
import sys
src = open("tools/diagnostics/audio_lab/similarity.py").read().split("def main()")[0]
exec(src)
REAL = "reference_sounds/my_recordings/"
CBR = (REAL + "Cbr.m4a_mpeg_mono44100.wav", 16.9, 22.2)
CBR2 = (REAL + "Cbr2.m4a_mpeg_mono44100.wav", 41.8, 47.0)
print("%-34s %s" % ("", " ".join("%7s" % c.replace("texture ", "tex ") for c in COLS[:5] + COLS[7:8])))
for name, real in (("vs Cbr", CBR), ("vs Cbr2", CBR2)):
    r = load(*real)
    print(name)
    m = compare(r, load(*(CBR2 if real is CBR else CBR)), False)
    print("  %-32s %s" % ("ceiling: the other real take", " ".join("%7.0f" % (100 * m[c]) for c in COLS[:5] + COLS[7:8] if c in m)))
    for a in sys.argv[1:]:
        label, path = a.split("=")
        m = compare(r, load(path, 0.5, 5.5), False)
        print("  %-32s %s" % (label, " ".join("%7.0f" % (100 * m[c]) for c in COLS[:5] + COLS[7:8] if c in m)))

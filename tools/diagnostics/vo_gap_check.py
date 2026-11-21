"""Print which VOICE_TEXT keys have recordings and which are subtitle-only."""
import re
from pathlib import Path

GAME = Path("D:/Projects/Engine Builder")
src = (GAME / "scripts/tutorial/tutorial.gd").read_text(encoding="utf-8")
block = src[src.index("const VOICE_TEXT := {"):]
block = block[:block.index("\n}\n")]
all_keys = set(re.findall(r'^\t"([a-z0-9_]+)":', block, re.M))
recorded = {p.stem for p in (GAME / "assets/tutorial/vo_draft").glob("*.wav")}

print("=== ALL VOICE_TEXT KEYS (%d) ===" % len(all_keys))
for k in sorted(all_keys):
    status = "RECORDED" if k in recorded else "subtitle only"
    print("  %-32s  %s" % (k, status))

print()
print("=== RECORDED but NOT in VOICE_TEXT ===")
orphans = sorted(recorded - all_keys)
for r in orphans:
    print("  " + r)

print()
print("=== TOTAL: %d keys, %d recorded, %d subtitle-only ===" % (
    len(all_keys), len(all_keys & recorded), len(all_keys - recorded)))

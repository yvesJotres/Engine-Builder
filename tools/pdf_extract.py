"""Turn a PDF into AI-ready pieces so only the needed pages are ever read: one text file per page, a page index with the headings, a keyword index and a
table dump. Nothing is printed except a short summary.

Usage:  python tools/pdf_extract.py <pdf> <out_dir>
        python tools/pdf_extract.py --find <out_dir> <word> [<word> ...]     pages that mention every word, with the matching lines

Writes <out_dir>/pages/p0001.txt ..., <out_dir>/index.json (page count, per-page word count, first heading line, text-layer flag), and <out_dir>/words.json
(word -> pages). A page with almost no text is flagged "scanned" (needs OCR; none is installed)."""
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

import pymupdf


def extract(pdf: Path, out: Path) -> None:
    (out / "pages").mkdir(parents=True, exist_ok=True)
    doc = pymupdf.open(pdf)
    meta = {k: v for k, v in doc.metadata.items() if v}
    pages = []
    words = defaultdict(set)
    for i, page in enumerate(doc, start=1):
        text = page.get_text("text", sort=True)
        (out / "pages" / f"p{i:04d}.txt").write_text(text, encoding="utf-8")
        lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
        pages.append({"page": i, "words": len(text.split()), "first_line": lines[0][:100] if lines else "", "images": len(page.get_images()),
                      "scanned": len(text.split()) < 20 and len(page.get_images()) > 0})
        for w in set(re.findall(r"[A-Za-z][A-Za-z\-]{2,}", text.lower())):
            words[w].add(i)
    (out / "index.json").write_text(json.dumps({"source": pdf.name, "metadata": meta, "page_count": len(pages), "pages": pages}, indent=1), encoding="utf-8")
    (out / "words.json").write_text(json.dumps({w: sorted(p) for w, p in words.items()}), encoding="utf-8")
    scanned = sum(1 for p in pages if p["scanned"])
    print(f"{pdf.name}: {len(pages)} pages, {sum(p['words'] for p in pages)} words, {scanned} look scanned; metadata {meta}")


def find(out: Path, terms: list) -> None:
    words = json.loads((out / "words.json").read_text(encoding="utf-8"))
    sets = [set(words.get(t.lower(), [])) for t in terms]
    hit = sorted(set.intersection(*sets)) if sets else []
    print(f"pages with all of {terms}: {hit[:60]}{' ...' if len(hit) > 60 else ''}")
    for p in hit[:8]:
        text = (out / "pages" / f"p{p:04d}.txt").read_text(encoding="utf-8")
        for ln in text.splitlines():
            if any(t.lower() in ln.lower() for t in terms):
                print(f"  p{p}: {ln.strip()[:140]}")
                break


if __name__ == "__main__":
    if sys.argv[1] == "--find":
        find(Path(sys.argv[2]), sys.argv[3:])
    else:
        extract(Path(sys.argv[1]), Path(sys.argv[2]))

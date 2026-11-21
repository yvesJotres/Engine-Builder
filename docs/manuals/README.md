# Service manuals

`Honda-CBR250RR-Service-Manual-EN.pdf` is the Honda **CBR250R,RR service manual for model code MC14**, a 249.1 cc inline FOUR (45 PS at 14,500 rpm), 471 pages, a 2003 scan with an
OCR text layer (27 pages have no text). It is NOT the 2017+ MC51 twin the `honda_cbr250rr*` presets model. The preset built from it is `honda_cbr250rr_mc14`.

Read it through the extracted pages, not the PDF:

    python tools/pdf_extract.py docs/manuals/Honda-CBR250RR-Service-Manual-EN.pdf docs/manuals/cbr250rr_extracted   # once; PyMuPDF
    python tools/pdf_extract.py --find docs/manuals/cbr250rr_extracted clutch spring                                # pages with every word, plus a matching line

`cbr250rr_extracted/pages/pNNNN.txt` is one page of text each (PDF page numbers), `index.json` lists each page's first line and whether it looks scanned, `words.json` maps words to pages.
Useful pages: 4 and 5 (specifications, gear ratios, valve timing), 6 (35 degree inclination), 115 (valve and cam standards), 157 (clutch standards).

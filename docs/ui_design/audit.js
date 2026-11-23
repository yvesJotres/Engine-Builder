// Audit for engine_builder_ui.html. Paste into the page and run (the page must be open in a browser).
// Reports in design pixels, per screen: overlapping elements, elements outside their frame, elements crossing the border of the plate they sit in (a segmented track wider than its card), clipped text, type under 12 px, contrast under 4.5:1 (3:1 large).
// Inside each cluster's SVG: text over text, text outside the viewBox, lamp text wider than its lamp, and text under the swept needle.
// Runs twice for each cluster style (dial, bar, twin) with the worst-case values painted: engine off (gear "-") and the limiter (speed 118, rpm 15 000).
await (async () => {
  const rep = { overlaps: new Set(), outside: new Set(), contain: new Set(), clipped: new Set(), small: new Set(), contrast: new Set(), svg: new Set() };
  const parse = c => { const m = c.match(/rgba?\(([^)]+)\)/); if (!m) { const h = c.match(/^#([0-9a-f]{6})$/i); if (h) return { r: parseInt(h[1].slice(0, 2), 16), g: parseInt(h[1].slice(2, 4), 16), b: parseInt(h[1].slice(4), 16), a: 1 }; return null; } const p = m[1].split(",").map(parseFloat); return { r: p[0], g: p[1], b: p[2], a: p.length > 3 ? p[3] : 1 }; };
  const lum = ({ r, g, b }) => { const f = v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }; return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b); };
  const ratio = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
  const bgOf = el => { const layers = []; let e = el; while (e && e !== document.documentElement) { const cs = getComputedStyle(e), c = parse(cs.backgroundColor); if (c && c.a > 0) { layers.push(c); if (c.a >= 0.99) break; } e = e.parentElement; } let base = { r: 11, g: 13, b: 18 }; for (let i = layers.length - 1; i >= 0; i--) { const c = layers[i]; base = { r: c.r * c.a + base.r * (1 - c.a), g: c.g * c.a + base.g * (1 - c.a), b: c.b * c.a + base.b * (1 - c.a) }; } return base; };
  const label = el => (el.className && typeof el.className === "string" ? "." + el.className.split(" ").join(".") : el.tagName.toLowerCase()) + (el.textContent.trim() ? ` "${el.textContent.trim().slice(0, 22)}"` : "");
  const inflate = (b, d) => ({ x: b.x - d, y: b.y - d, w: b.width + 2 * d, h: b.height + 2 * d });
  const hit = (a, b) => Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x) > 0.5 && Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y) > 0.5;
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const worst = { A: { on: true, rpm: 15000, thr: 100, neutral: false, gear: 6, speed: 118, fuelLow: true, fuel: 0.08, oilC: 138, econ: 88.8, avg: 88.8, range: 888, coolantC: 105, tripKm: 9999.9 }, B: { on: false, rpm: 0, thr: 0, neutral: false, gear: 0, speed: 0, fuelLow: false, fuel: 0.62, oilC: 25, econ: null, avg: 24.0, range: 142, coolantC: 22, tripKm: 0 } };

  let clusterCount = 0, textCount = 0;
  function svgChecks(c, tag) {
    clusterCount++;
    const svg = c.querySelector("svg"), vb = svg.viewBox.baseVal, texts = [...svg.querySelectorAll("text")];
    const boxes = texts.map(t => ({ t, b: t.getBBox() })); textCount += boxes.length;
    boxes.forEach(({ t, b }) => { if (b.x < -0.5 || b.y < -0.5 || b.x + b.width > vb.width + 0.5 || b.y + b.height > vb.height + 0.5) rep.svg.add(`${tag}: ${label(t)} outside the drawing`); });
    for (let i = 0; i < boxes.length; i++) for (let j = i + 1; j < boxes.length; j++) {
      if (boxes[i].t.closest(".lamp") && boxes[i].t.closest(".lamp") === boxes[j].t.closest(".lamp")) continue;
      if (hit(inflate(boxes[i].b, -1), inflate(boxes[j].b, -1))) rep.svg.add(`${tag}: ${label(boxes[i].t)} over ${label(boxes[j].t)}`);
    }
    svg.querySelectorAll(".lamp").forEach(l => { const r = l.querySelector("rect").getBBox(), tb = l.querySelector("text").getBBox(); if (tb.width > r.width - 2) rep.svg.add(`${tag}: lamp "${l.textContent.trim()}" text ${tb.width.toFixed(0)} wider than lamp ${r.width.toFixed(0)}`); });
    svg.querySelectorAll(".needle").forEach(needle => { // sweep each needle over its whole 240 degrees and look for text underneath, tick numerals excepted (printed under the needle on a real dial)
      const poly = needle.querySelector("polygon").points, hx = poly[0].x + 4, hy = (poly[0].y + poly[3].y) / 2, len = poly[1].x - hx;
      for (let a = 150; a <= 390; a += 2) for (let r = 12; r <= len; r += 4) {
        const px = hx + r * Math.cos(a * Math.PI / 180), py = hy + r * Math.sin(a * Math.PI / 180);
        for (const { t, b } of boxes) if (!t.classList.contains("tk") && px > b.x && px < b.x + b.width && py > b.y && py < b.y + b.height) rep.svg.add(`${tag}: needle sweeps over ${label(t)}`);
      }
    });
  }

  async function pass(mode, state, page) {
    setStyle(mode); infoPage = page;
    Object.assign(sim, { on: worst[state].on, thr: worst[state].thr, neutral: false }); await sleep(page === 0 ? 2200 : 300);
    document.querySelectorAll(".cluster").forEach(c => { if (!clusters.includes(c)) paint(c, worst[state], 0, page); });
    for (const sec of document.querySelectorAll("section.screen")) {
      document.querySelector(`#nav a[data-id="${sec.id}"]`).click(); await sleep(50);
      for (const box of sec.querySelectorAll(".screen-box")) {
        const br = box.getBoundingClientRect(), k = br.width / box.offsetWidth, W = box.offsetWidth, H = box.offsetHeight, tag = `${mode}/${state}/p${page} ${sec.id}/${box.parentElement.id || "tile"}`;
        const rel = el => { const r = el.getBoundingClientRect(); return { x: (r.left - br.left) / k, y: (r.top - br.top) / k, w: r.width / k, h: r.height / k }; };
        const kids = [...box.children].filter(c => !c.classList.contains("plate") && !c.classList.contains("modal-bg")), R = kids.map(rel);
        for (let i = 0; i < kids.length; i++) for (let j = i + 1; j < kids.length; j++) { const a = R[i], b = R[j], w = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x), h = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y); if (w > 2 && h > 2) rep.overlaps.add(`${tag}: ${label(kids[i])} x ${label(kids[j])} (${Math.round(w)}x${Math.round(h)} px)`); }
        [...kids, ...box.querySelectorAll(".dialog")].forEach(e => { const r = rel(e); if (r.x < -1 || r.y < -1 || r.x + r.w > W + 1 || r.y + r.h > H + 1) rep.outside.add(`${tag}: ${label(e)} at ${Math.round(r.x)},${Math.round(r.y)} size ${Math.round(r.w)}x${Math.round(r.h)} in ${W}x${H}`); });
        // card containment (t_81014e98, R2): a control must not cross the border of the plate it lives in. The
        // frame-level `outside` pass above cannot see this — a segmented track whose min-content is wider than
        // its flex parent grows past the card while staying inside the screen. Sideways is always checked;
        // downwards is only excused when an ancestor really clips (a ScrollContainer mock: overflow-y != visible).
        const CARDS = ".plate-card, .panel, .chart, .cluster, .pad, .dialog";
        const CLIPPED_X = e => { let p = e; while (p && p !== box) { const cs = getComputedStyle(p); if (cs.overflowX === "auto" || cs.overflowX === "scroll") return true; if (p.matches(CARDS)) break; p = p.parentElement; } return false; };
        const CLIPPED_Y = e => { let p = e; while (p && p !== box) { const cs = getComputedStyle(p); if (cs.overflowY === "auto" || cs.overflowY === "scroll" || cs.overflowY === "hidden") return true; if (p.matches(CARDS)) break; p = p.parentElement; } return false; };
        for (const e of box.querySelectorAll(".seg, .btn, .kv, .spin, .tabs, table")) {
          if (e.closest("svg") || !e.offsetParent) continue;
          const card = e.closest(CARDS); if (!card || !box.contains(card)) continue;
          const r = rel(e), c = rel(card);
          const side = `${Math.round(r.x)}..${Math.round(r.x + r.w)} vs ${label(card)} ${Math.round(c.x)}..${Math.round(c.x + c.w)}`;
          if (!CLIPPED_X(e) && (r.x < c.x - 0.5 || r.x + r.w > c.x + c.w + 0.5)) rep.contain.add(`${tag}: ${label(e)} crosses the card sideways (${side})`);
          if (!CLIPPED_Y(e) && (r.y < c.y - 0.5 || r.y + r.h > c.y + c.h + 0.5)) rep.contain.add(`${tag}: ${label(e)} crosses the card downwards (${Math.round(r.y)}..${Math.round(r.y + r.h)} vs ${Math.round(c.y)}..${Math.round(c.y + c.h)})`);
        }
        box.querySelectorAll(".cluster").forEach(c => svgChecks(c, `${tag} [${c.dataset.style}]`));
        for (const e of box.querySelectorAll("*")) {
          if (e.closest("svg") && e.tagName !== "text" && e.tagName !== "tspan") continue;
          const cs = getComputedStyle(e), own = [...e.childNodes].some(n => n.nodeType === 3 && n.textContent.trim()); if (!own) continue;
          if (!e.closest("svg") && (cs.overflowX === "visible" || cs.overflowX === "hidden") && e.scrollWidth > e.clientWidth + 1 && e.clientWidth > 0 && cs.display !== "inline") rep.clipped.add(`${tag}: ${label(e)} needs ${e.scrollWidth}px, has ${e.clientWidth}px`);
          let fs = parseFloat(cs.fontSize); const svg = e.closest("svg"); if (svg) fs *= svg.getBoundingClientRect().width / k / svg.viewBox.baseVal.width;
          if (fs < 11.95 && !(cs.textTransform === "uppercase" && fs >= 11)) rep.small.add(`${label(e)} ${fs.toFixed(1)}px in ${tag}`);
          if (e.matches(":disabled")) continue;
          const lampRect = svg && e.closest(".lamp") ? e.closest(".lamp").querySelector("rect") : null, fg = parse(svg ? cs.fill : cs.color), bg = lampRect ? parse(lampRect.getAttribute("fill")) : bgOf(e); // a lamp is an SVG rect, not a CSS background
          if (fg) { const a = fg.a, mix = { r: fg.r * a + bg.r * (1 - a), g: fg.g * a + bg.g * (1 - a), b: fg.b * a + bg.b * (1 - a) }, cr = ratio(mix, bg), large = fs >= 24 || (fs >= 18.66 && +cs.fontWeight >= 700); if (cr < (large ? 3 : 4.5)) rep.contrast.add(`${label(e)} ${cr.toFixed(2)}:1 (${fs.toFixed(0)}px) in ${tag}`); }
        }
      }
    }
  }
  for (const mode of ["dial", "bar", "twin"]) for (const state of ["A", "B"]) for (let page = 0; page < 5; page++) await pass(mode, state, page);
  setStyle("dial"); infoPage = 0; Object.assign(sim, { on: true, thr: 0, neutral: false }); document.querySelector('#nav a[data-id="play"]').click();
  return JSON.stringify({ checked: `${clusterCount} cluster drawings and ${textCount} SVG texts, 30 passes (dial, bar, twin x engine off, limiter x 5 info pages)`, ...Object.fromEntries(Object.entries(rep).map(([k, v]) => [k, [...v]])) });
})()

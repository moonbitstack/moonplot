// Copyright 2026 Leo Cheng. SPDX-License-Identifier: Apache-2.0

// The plate is compiled, not authored: every mark below comes from the MoonBit
// module in src/examples/browser, built to docs/engine/moonplot.js. This file
// measures the sheet, asks the engine for a frame at that size, and wires the
// cursor, the readout bus and the drill drawer to the numbers it returns.

const ENGINE = new URL("../engine/moonplot.js", import.meta.url).href;

const state = {
  dataset: "edge",
  grain: "month",
  layers: ["area", "target", "prior"],
  dark: false,
  deck: null,
  sizes: { hero: [640, 420], panel: [480, 300] },
};

let engine = null;
const plots = new Map();

/* --------------------------------------------------------------- utilities */

const el = (tag, cls, text) => {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text != null) node.textContent = text;
  return node;
};

const num = (value) => {
  if (!Number.isFinite(value)) return "—";
  const abs = Math.abs(value);
  if (abs >= 1000) return String(Math.round(value));
  if (abs >= 100) return value.toFixed(0);
  if (abs >= 10) return value.toFixed(1);
  return value.toFixed(2);
};

const nf = new Intl.NumberFormat("en-US");

const decodeAnsiGrid = (raw, cols, rows) => {
  const grid = Array.from({ length: rows }, () => Array(cols).fill(" "));
  let row = 0;
  let col = 0;
  let i = 0;
  const text = String(raw || "");
  while (i < text.length) {
    if (text.charCodeAt(i) === 27 && text[i + 1] === "[") {
      const match = text.slice(i).match(/^\x1b\[([0-9;?]*)([A-Za-z])/);
      if (match) {
        if (match[2] === "H" || match[2] === "f") {
          const parts = match[1].split(";");
          row = Math.max(0, Math.min(rows - 1, (parseInt(parts[0] || "1", 10) || 1) - 1));
          col = Math.max(0, Math.min(cols - 1, (parseInt(parts[1] || "1", 10) || 1) - 1));
        } else if (match[2] === "J") {
          for (const line of grid) line.fill(" ");
        }
        i += match[0].length;
        continue;
      }
    }
    const ch = text[i];
    i += 1;
    if (ch === "\n") {
      row = Math.min(rows - 1, row + 1);
      col = 0;
    } else if (ch !== "\r") {
      if (row < rows && col < cols) grid[row][col] = ch;
      col += 1;
    }
  }
  return grid
    .map((line) => line.join("").replace(/\s+$/, ""))
    .join("\n")
    .replace(/^\n+|\n+$/g, "");
};

/* ---------------------------------------------------------------- plotting */

const measure = (node) => {
  const rect = node.getBoundingClientRect();
  return [Math.max(220, Math.round(rect.width)), Math.max(180, Math.round(rect.height))];
};

// The frame carries a semantic node that moonsurf paints as an annotation
// ("12 series") for hosts with no DOM. This page supplies the accessible name
// itself, so the painted duplicate is dropped before it reaches the sheet.
const cleanSvg = (svg) =>
  String(svg || "").replace(/<text\b[^>]*>[^<]*\bseries\b[^<]*<\/text>/, "");

const paint = (plot, view) => {
  const stage = plot.querySelector("[data-stage]");
  if (!stage) return;
  stage.innerHTML = cleanSvg(view.svg);
  plots.set(plot, view);
};

/* crosshair ---------------------------------------------------------------- */

const cursorSvg = (plot, view) => {
  const svg = plot.querySelector("[data-cursor]");
  const rect = view.frame;
  svg.setAttribute("viewBox", `0 0 ${rect.l + rect.w + 22} ${rect.t + rect.h + 36}`);
  return svg;
};

const mapX = (frame, x) => frame.l + ((x - frame.x0) / (frame.x1 - frame.x0)) * frame.w;
const mapY = (frame, y) => frame.t + frame.h - ((y - frame.y0) / (frame.y1 - frame.y0)) * frame.h;

const tagWidth = (text) => text.length * 5.9 + 10;

const drawTag = (svg, x, y, text, anchor) => {
  const w = tagWidth(text);
  const h = 14;
  let left = x - w / 2;
  if (anchor === "left") left = x - w - 4;
  if (anchor === "right") left = x + 4;
  const rect = document.createElementNS("http://www.w3.org/2000/svg", "rect");
  rect.setAttribute("x", left.toFixed(1));
  rect.setAttribute("y", (y - h / 2).toFixed(1));
  rect.setAttribute("width", w.toFixed(1));
  rect.setAttribute("height", h);
  svg.appendChild(rect);
  const label = document.createElementNS("http://www.w3.org/2000/svg", "text");
  label.setAttribute("class", "tag-text");
  label.setAttribute("x", (left + w / 2).toFixed(1));
  label.setAttribute("y", (y + 3.2).toFixed(1));
  label.setAttribute("text-anchor", "middle");
  label.textContent = text;
  svg.appendChild(label);
};

const nearestIndex = (view, px) => {
  const frame = view.frame;
  const x = frame.x0 + ((px - frame.l) / frame.w) * (frame.x1 - frame.x0);
  let best = 0;
  let bestGap = Infinity;
  view.xs.forEach((value, index) => {
    const gap = Math.abs(value - x);
    if (gap < bestGap) {
      bestGap = gap;
      best = index;
    }
  });
  return best;
};

const channelDefs = [
  ["current", "Current"],
  ["plan", "Plan"],
  ["prior", "Prior"],
  ["change", "Change"],
  ["segment", "Segment"],
  ["load", "Load"],
  ["response", "Response"],
];

const bus = {
  node: null,
  cells: new Map(),
  init() {
    this.node = document.getElementById("bus-channels");
    if (!this.node) return;
    channelDefs.forEach(([key, label]) => {
      const cell = el("span", "channel");
      cell.appendChild(el("i", null, label));
      const value = el("b", null, "—");
      cell.appendChild(value);
      this.node.appendChild(cell);
      this.cells.set(key, { cell, value });
    });
  },
  show(patch) {
    channelDefs.forEach(([key]) => {
      const entry = this.cells.get(key);
      if (!entry) return;
      const value = patch && patch[key];
      const live = value != null;
      entry.cell.classList.toggle("is-live", live);
      entry.value.textContent = live ? value : "—";
    });
    const hint = document.getElementById("bus-hint");
    if (hint) {
      hint.textContent = patch ? hint.dataset.live || "live" : "move the pointer";
    }
  },
};

/* hooking one plot --------------------------------------------------------- */

const hookPlot = (plot, kind) => {
  if (plot.dataset.hooked) return;
  plot.dataset.hooked = "1";

  const move = (event) => {
    const view = plots.get(plot);
    if (!view) return;
    const box = plot.getBoundingClientRect();
    const px = event.clientX - box.left;
    const py = event.clientY - box.top;
    const frame = view.frame;
    if (px < frame.l - 6 || px > frame.l + frame.w + 6) return;
    const index = nearestIndex(view, px);
    const x = view.xs[index];
    const cx = mapX(frame, x);

    const svg = cursorSvg(plot, view);
    svg.textContent = "";
    plot.classList.add("is-live");

    const line = document.createElementNS("http://www.w3.org/2000/svg", "line");
    line.setAttribute("x1", cx.toFixed(1));
    line.setAttribute("x2", cx.toFixed(1));
    line.setAttribute("y1", frame.t);
    line.setAttribute("y2", frame.t + frame.h);
    svg.appendChild(line);

    const patch = {};
    const label =
      view.labels && view.labels[index]
        ? view.labels[index]
        : kind === "scatter"
          ? num(view.xs[index])
          : String(index + 1);

    if (kind === "bar" || kind === "delta") {
      const step = frame.w / Math.max(1, view.xs.length);
      const band = document.createElementNS("http://www.w3.org/2000/svg", "rect");
      band.setAttribute("x", (cx - step / 2).toFixed(1));
      band.setAttribute("y", frame.t);
      band.setAttribute("width", step.toFixed(1));
      band.setAttribute("height", frame.h);
      band.setAttribute("fill", "currentColor");
      band.setAttribute("opacity", "0.06");
      svg.insertBefore(band, line);
      const value = view.values[index];
      drawTag(svg, cx, frame.t + frame.h + 10, `${label} · ${num(value)}`, "middle");
      if (kind === "delta") {
        patch.change = `${num(value)}`;
      } else {
        const share = (value / view.values.reduce((a, b) => a + b, 0)) * 100;
        patch.segment = `${num(value)} / ${share.toFixed(1)}%`;
      }
    } else {
      const series = view.series || [];
      let primary = null;
      series.forEach((entry, i) => {
        const y = entry.ys[index];
        if (y == null) return;
        const cy = mapY(frame, y);
        const dot = document.createElementNS("http://www.w3.org/2000/svg", "circle");
        dot.setAttribute("cx", cx.toFixed(1));
        dot.setAttribute("cy", cy.toFixed(1));
        dot.setAttribute("r", "3");
        dot.style.stroke = entry.hex;
        svg.appendChild(dot);
        if (i === 0) primary = cy;
      });
      if (primary != null) {
        const hline = document.createElementNS("http://www.w3.org/2000/svg", "line");
        hline.setAttribute("x1", frame.l);
        hline.setAttribute("x2", frame.l + frame.w);
        hline.setAttribute("y1", primary.toFixed(1));
        hline.setAttribute("y2", primary.toFixed(1));
        hline.setAttribute("class", "is-axis");
        svg.insertBefore(hline, svg.firstChild);
        drawTag(svg, frame.l + 6, primary, num(series[0].ys[index]), "right");
      }
      drawTag(svg, cx, frame.t + frame.h + 10, label, "middle");

      if (kind === "hero") {
        patch.current = num(series[0] && series[0].ys[index]);
        const plan = series.find((s) => s.name === "Plan");
        const prior = series.find((s) => s.name === "Prior");
        if (plan) patch.plan = num(plan.ys[index]);
        if (prior) patch.prior = num(prior.ys[index]);
        const hud = plot.querySelectorAll("[data-hud-x], [data-hud-y], [data-hud-p]");
        if (hud.length === 3) {
          hud[0].textContent = label;
          hud[1].textContent = patch.current;
          hud[2].textContent = patch.plan || "—";
        }
      }
      if (view.id === "scatter") {
        patch.load = num(view.load[index]);
        patch.response = num(view.values[index]);
      }
    }
    bus.show(patch);
  };

  plot.addEventListener("pointermove", move);
  plot.addEventListener("pointerleave", () => {
    plot.classList.remove("is-live");
    const svg = plot.querySelector("[data-cursor]");
    if (svg) svg.textContent = "";
    bus.show(null);
    const hud = plot.querySelectorAll("[data-hud-x], [data-hud-y], [data-hud-p]");
    if (hud.length === 3) {
      hud[0].textContent = "—";
      hud[1].textContent = "—";
      hud[2].textContent = "—";
    }
  });
};

/* ------------------------------------------------------------------ render */

const heroPlot = () => document.getElementById("hero-plot");

const renderHero = (deck) => {
  const plot = heroPlot();
  if (!plot) return;
  paint(plot, deck.hero);
  hookPlot(plot, "hero");
  const legend = plot.querySelectorAll("[data-legend-value]");
  const values = { area: deck.hero.last, target: deck.hero.plan, prior: deck.hero.prior };
  legend.forEach((node, i) => {
    const key = ["area", "target", "prior"][i];
    node.textContent = values[key] ? `${values[key]}` : "—";
  });
};

const renderPanels = (deck) => {
  document.querySelectorAll("[data-panel]").forEach((plot) => {
    const view = (deck.panels || []).find((p) => p.id === plot.dataset.panel);
    if (!view) return;
    if (view.svg) {
      paint(plot, view);
      if (view.kind === "bar") hookPlot(plot, view.id === "delta" ? "delta" : "bar");
      else if (view.kind === "scatter") hookPlot(plot, "scatter");
    }
  });
  const surface = document.querySelector('[data-plot="surface"]');
  const surfaceView = (deck.panels || []).find((p) => p.id === "surface");
  if (surface && surfaceView) paint(surface, surfaceView);
};

const renderMeasures = (deck) => {
  const wrap = document.getElementById("measures");
  if (!wrap) return;
  wrap.textContent = "";
  (deck.measures || []).forEach((measure, index) => {
    const cell = el("article", "measure");
    const top = el("div", "measure__top");
    top.appendChild(el("span", "measure__id", measure.id));
    top.appendChild(el("span", "measure__label", measure.label));
    cell.appendChild(top);

    const value = el("div", "measure__value");
    value.appendChild(el("b", null, measure.value));
    value.appendChild(el("span", null, measure.unit));
    cell.appendChild(value);

    const delta = el("div", `measure__delta is-${measure.tone === "bad" ? "bad" : "good"}`);
    delta.innerHTML =
      measure.tone === "bad"
        ? '<svg viewBox="0 0 7 8" aria-hidden="true"><path d="M3.5 0 7 8H0Z" fill="currentColor"/></svg>'
        : '<svg viewBox="0 0 7 8" aria-hidden="true"><path d="M3.5 8 0 0h7Z" fill="currentColor"/></svg>';
    delta.appendChild(el("span", null, measure.delta));
    cell.appendChild(delta);

    const spark = el("div", "measure__spark");
    spark.innerHTML = cleanSvg((deck.sparks && deck.sparks[index]) || "");
    cell.appendChild(spark);

    cell.appendChild(el("p", "measure__note", measure.note));
    wrap.appendChild(cell);
  });
};

const renderTerminal = (deck) => {
  const pre = document.getElementById("term-pre");
  if (!pre) return;
  pre.textContent = decodeAnsiGrid(deck.tty, 64, 18);
};

const renderMeta = (deck, sizes) => {
  const size = document.getElementById("slice-size");
  if (size) size.textContent = `${sizes.hero[0]} × ${sizes.hero[1]}`;
  const grainNote = document.getElementById("slice-grain-note");
  if (grainNote) {
    const count = deck.hero && deck.hero.xs ? deck.hero.xs.length : 0;
    grainNote.textContent = `${count} PT`;
  }
  const datasetNote = document.getElementById("slice-dataset-note");
  if (datasetNote) datasetNote.textContent = deck.meta || "";
  const heroNote = document.getElementById("hero-note");
  if (heroNote) heroNote.textContent = `PLOTSPEC → SVG · ${sizes.hero[0]} × ${sizes.hero[1]}`;
};

const stats = { runs: 0 };

const compile = () => {
  if (!engine) return;
  const hero = heroPlot();
  const panel = document.querySelector('[data-panel="delta"]');
  if (hero) state.sizes.hero = measure(hero);
  if (panel) state.sizes.panel = measure(panel);
  const started = performance.now();
  const payload = engine.render_deck(
    state.dataset,
    state.dark,
    state.grain,
    state.layers.join(","),
    state.sizes.hero[0],
    state.sizes.hero[1],
    state.sizes.panel[0],
    state.sizes.panel[1]
  );
  const elapsed = performance.now() - started;
  stats.runs += 1;
  const ms = document.getElementById("ff-ms");
  if (ms) ms.textContent = `${elapsed.toFixed(1)} ms`;
  const runs = document.getElementById("ff-count");
  if (runs) {
    const lang = document.documentElement.dataset.lang || "en";
    runs.textContent = lang === "zh" ? `${stats.runs} 次编译` : `${stats.runs} compilation${stats.runs === 1 ? "" : "s"}`;
  }
  const frame = document.getElementById("ff-size");
  if (frame) frame.textContent = `${state.sizes.hero[0]} × ${state.sizes.hero[1]}`;
  state.deck = JSON.parse(payload);
  renderHero(state.deck);
  renderPanels(state.deck);
  renderMeasures(state.deck);
  renderTerminal(state.deck);
  renderMeta(state.deck, state.sizes);
  sweep(hero);
};

const sweep = (plot) => {
  if (!plot) return;
  let mark = plot.querySelector(".sweep");
  if (!mark) {
    mark = el("span", "sweep");
    plot.appendChild(mark);
  }
  mark.classList.remove("is-running");
  void mark.offsetWidth;
  mark.classList.add("is-running");
  mark.addEventListener("animationend", () => mark.classList.remove("is-running"), {
    once: true,
  });
};

/* ------------------------------------------------------------------- drill */

const panels = {
  open(id) {
    const node = document.getElementById(id);
    if (!node) return;
    node.classList.add("is-open");
    node.setAttribute("aria-hidden", "false");
    document.getElementById("scrim").classList.add("is-open");
  },
  closeAll() {
    document.querySelectorAll(".drawer.is-open").forEach((node) => {
      node.classList.remove("is-open");
      node.setAttribute("aria-hidden", "true");
    });
    const scrim = document.getElementById("scrim");
    if (scrim) scrim.classList.remove("is-open");
  },
};

const drawer = {
  node: null,
  open(index) {
    if (!this.node || !engine) return;
    const box = this.node.querySelector(".drawer__plot");
    const rect = box.getBoundingClientRect();
    const width = Math.max(240, Math.round(rect.width));
    const height = Math.max(160, Math.round(rect.height || 220));
    const view = JSON.parse(
      engine.render_drill(state.dataset, index, state.dark, width, height)
    );
    const stage = box.querySelector("[data-stage]");
    stage.innerHTML = view.svg;
    document.getElementById("drawer-segment").textContent = view.segment;

    const stats = document.getElementById("drawer-stats");
    stats.textContent = "";
    const rows = [
      ["Share of plate", view.share, "%"],
      ["Peak", view.peak, view.unit],
      ["Mean", view.mean, view.unit],
      ["Latest", view.latest, view.unit],
      ["Drift", view.drift, "%"],
      ["Rank", view.rank, ""],
    ];
    rows.forEach(([label, value, unit]) => {
      const cell = el("div");
      cell.appendChild(el("em", null, label));
      const b = el("b", null, value);
      if (unit) b.appendChild(el("small", null, unit));
      cell.appendChild(b);
      stats.appendChild(cell);
    });

    const list = document.getElementById("drawer-rows");
    list.textContent = "";
    const deck = state.deck;
    const max = Math.max(...deck.segments.map((s) => parseFloat(s.value.replace(/,/g, ""))));
    deck.segments.forEach((segment, i) => {
      const row = el("div", "row");
      row.appendChild(el("i", null, String(i + 1).padStart(2, "0")));
      const bar = el("span");
      const line = el("span", "bar");
      line.style.width = `${(parseFloat(segment.value.replace(/,/g, "")) / max) * 100}%`;
      bar.appendChild(line);
      row.appendChild(bar);
      const b = el("b", null, `${segment.value} · ${segment.share}%`);
      row.appendChild(b);
      row.addEventListener("click", () => this.open(i));
      list.appendChild(row);
    });

    panels.open("drawer");
  },
  close() {
    panels.closeAll();
  },
};

/* -------------------------------------------------------------------- boot */

const wireControls = () => {
  document.querySelectorAll("[data-dataset]").forEach((button) => {
    button.addEventListener("click", () => {
      state.dataset = button.dataset.dataset;
      document.querySelectorAll("[data-dataset]").forEach((b) => {
        b.setAttribute("aria-pressed", b === button ? "true" : "false");
      });
      compile();
    });
  });

  document.querySelectorAll("[data-grain]").forEach((button) => {
    button.addEventListener("click", () => {
      state.grain = button.dataset.grain;
      document.querySelectorAll("[data-grain]").forEach((b) => {
        b.setAttribute("aria-pressed", b === button ? "true" : "false");
      });
      compile();
    });
  });

  document.querySelectorAll("[data-layer]").forEach((button) => {
    button.addEventListener("click", () => {
      const key = button.dataset.layer;
      const on = button.getAttribute("aria-pressed") === "true";
      if (on && state.layers.length === 1) return;
      const next = on ? state.layers.filter((k) => k !== key) : [...state.layers, key];
      const order = ["area", "target", "prior"];
      state.layers = order.filter((k) => next.includes(k));
      button.setAttribute("aria-pressed", on ? "false" : "true");
      compile();
    });
  });

  const segmentsPlot = document.querySelector('[data-panel="segments"]');
  if (segmentsPlot) {
    segmentsPlot.addEventListener("click", (event) => {
      const view = plots.get(segmentsPlot);
      if (!view) return;
      const box = segmentsPlot.getBoundingClientRect();
      const px = event.clientX - box.left;
      if (px < view.frame.l || px > view.frame.l + view.frame.w) return;
      drawer.open(nearestIndex(view, px));
    });
  }

  const term = document.getElementById("term");
  const toggle = document.getElementById("term-toggle");
  if (term && toggle) {
    const firstLook = new IntersectionObserver(
      (entries) => {
        if (!entries.some((e) => e.isIntersecting)) return;
        firstLook.disconnect();
        setTimeout(() => {
          if (term.classList.contains("is-open")) return;
          term.classList.add("is-instant");
          toggle.click();
          setTimeout(() => term.classList.remove("is-instant"), 60);
        }, 380);
      },
      { threshold: 0.4 }
    );
    firstLook.observe(term);
    toggle.addEventListener("click", () => {
      const open = term.classList.toggle("is-open");
      toggle.setAttribute("aria-expanded", open ? "true" : "false");
      const label = toggle.querySelector("[data-en]");
      if (label) {
        const lang = document.documentElement.dataset.lang || "en";
        label.textContent = open
          ? lang === "zh" ? label.dataset.zhClose || "收起" : "Close"
          : lang === "zh" ? "展开" : "Open";
      }
    });
  }

  document.querySelectorAll("[data-close]").forEach((button) => {
    button.addEventListener("click", () => panels.closeAll());
  });
  const scrim = document.getElementById("scrim");
  if (scrim) scrim.addEventListener("click", () => panels.closeAll());
  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape") panels.closeAll();
  });

  document.querySelectorAll("[data-action]").forEach((button) => {
    button.addEventListener("click", () => {
      if (button.dataset.action === "export") exportFigure();
      if (button.dataset.action === "spec") openSpec();
    });
  });
  const copySpec = document.querySelector("[data-copy-spec]");
  if (copySpec) {
    copySpec.addEventListener("click", async () => {
      const pre = document.getElementById("spec-json");
      if (!pre) return;
      try {
        await navigator.clipboard.writeText(pre.textContent);
        const old = copySpec.textContent;
        copySpec.textContent = document.documentElement.dataset.lang === "zh" ? "已复制" : "Copied";
        setTimeout(() => {
          copySpec.textContent = old;
        }, 1100);
      } catch {
        /* the clipboard is optional */
      }
    });
  }

  let timer = 0;
  window.addEventListener("resize", () => {
    clearTimeout(timer);
    timer = setTimeout(compile, 180);
  });

  document.addEventListener("plate:theme", (event) => {
    state.dark = event.detail.dark;
    compile();
  });
};

/* ------------------------------------------------------------------- tools */

const escapeLite = (text) =>
  text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

// arrays of scalars read as one line, the way a spec sheet is printed
const compactArrays = (text) =>
  text.replace(/\[\s*\n([^\[\]{}]*?)\n\s*\]/g, (all, inner) => {
    const parts = inner.split("\n").map((line) => line.trim().replace(/,$/, "")).filter(Boolean);
    return `[${parts.join(", ")}]`;
  });

const jsonHtml = (value) => {
  const body = escapeLite(compactArrays(JSON.stringify(value, null, 2)));
  return body
    .replace(/("(?:\\.|[^"\\])*")(\s*:)?/g, (all, text, colon) =>
      colon
        ? `<span class="j-key">${text}</span><span class="j-punc">${colon}</span>`
        : `<span class="j-str">${text}</span>`
    )
    .replace(/(:\s*)(-?\d+(?:\.\d+)?)/g, (all, lead, number) =>
      `${lead}<span class="j-num">${number}</span>`
    );
};

const exportFigure = () => {
  const stage = document.querySelector("#hero-plot [data-stage]");
  if (!stage) return;
  const svg = stage.querySelector("svg");
  if (!svg) return;
  const clone = svg.cloneNode(true);
  clone.setAttribute("xmlns", "http://www.w3.org/2000/svg");
  const text = `<?xml version="1.0" encoding="UTF-8"?>\n${new XMLSerializer().serializeToString(clone)}`;
  const blob = new Blob([text], { type: "image/svg+xml" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = `moonplot-${state.dataset}-${state.grain}.svg`;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(link.href), 2000);
};

const openSpec = () => {
  if (!engine) return;
  const spec = JSON.parse(engine.render_spec(state.dataset, state.grain, state.layers.join(",")));
  const name = document.getElementById("spec-name");
  if (name) name.textContent = `${spec.data} / ${state.grain}`;
  const pre = document.getElementById("spec-json");
  if (pre) pre.innerHTML = jsonHtml(spec);

  const rows = document.getElementById("spec-rows");
  const meta = document.getElementById("spec-rows-meta");
  if (rows) {
    rows.textContent = "";
    const series = spec.series || [];
    series.forEach((entry) => {
      const head = el("div", "row");
      head.appendChild(el("i", null, String(entry.ys.length).padStart(2, "0")));
      head.appendChild(el("span", null, `${entry.name} · ${entry.kind}`));
      const b = el("b", null, `Σ ${num(entry.ys.reduce((a, c) => a + c, 0) / entry.ys.length)}`);
      head.appendChild(b);
      rows.appendChild(head);
    });
    (spec.labels || []).forEach((label, index) => {
      const row = el("div", "row");
      row.appendChild(el("i", null, label));
      const cells = series.map((entry) => num(entry.ys[index])).join("   ");
      row.appendChild(el("span", null, cells));
      row.appendChild(el("b", null, ""));
      rows.appendChild(row);
    });
    if (meta) meta.textContent = `${spec.labels.length} × ${series.length}`;
  }
  panels.open("spec-drawer");
};

const boot = async () => {
  drawer.node = document.getElementById("drawer");
  bus.init();
  wireControls();
  try {
    engine = await import(ENGINE);
  } catch (error) {
    document.querySelectorAll("[data-stage]").forEach((stage) => {
      stage.innerHTML = "";
      stage.appendChild(
        el(
          "p",
          "notice",
          "This plate draws itself with MoonBit compiled to JavaScript. Build the engine with `moon build --target js --release src/examples/browser` and place it at docs/engine/moonplot.js."
        )
      );
    });
    return;
  }
  state.dark = document.documentElement.dataset.resolvedTheme === "dark";
  // One compile, after the webfont has settled, so the boxes are measured at
  // their final size and the read-out counts a single run.
  let started = false;
  const start = () => {
    if (started) return;
    started = true;
    requestAnimationFrame(compile);
  };
  if (document.fonts && document.fonts.ready) {
    document.fonts.ready.then(start);
    setTimeout(start, 600);
  } else {
    start();
  }
};

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", boot);
} else {
  boot();
}

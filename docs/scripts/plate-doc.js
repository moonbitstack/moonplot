// Copyright 2026 Leo Cheng. SPDX-License-Identifier: Apache-2.0

// Document sheets: the playbook's listings and figures, and the catalog's
// dimension filter. Every figure is compiled by the same MoonBit engine the
// library ships; nothing here draws a chart of its own.

const ENGINE = new URL("../engine/moonplot.js", import.meta.url).href;

let engine = null;

/* ------------------------------------------------------------ highlighting */

const KEYWORDS = new Set([
  "let", "mut", "fn", "test", "if", "else", "match", "for", "in", "while",
  "return", "true", "false", "pub", "priv", "struct", "enum", "impl", "raise",
  "try", "catch", "guard", "typealias", "const", "async", "derive", "with",
  "init", "else", "break", "continue", "noraise", "extern", "trait", "type",
]);

const TOKEN =
  /(\/\/[^\n]*)|("(?:[^"\\]|\\.)*")|(\b\d+(?:\.\d+)?\b)|(@[A-Za-z_][A-Za-z0-9_]*(?:::[A-Za-z_][A-Za-z0-9_]*)?)|([A-Za-z_][A-Za-z0-9_]*)|(\s+)|([^\s])/g;

const escapeHtml = (text) =>
  text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

const highlight = (code) => {
  let out = "";
  let match;
  TOKEN.lastIndex = 0;
  while ((match = TOKEN.exec(code))) {
    const [raw, comment, str, number, pkg, word] = match;
    if (comment) out += `<span class="c">${escapeHtml(raw)}</span>`;
    else if (str) out += `<span class="s">${escapeHtml(raw)}</span>`;
    else if (number) out += `<span class="n">${raw}</span>`;
    else if (pkg) out += `<span class="p">${escapeHtml(raw)}</span>`;
    else if (word) {
      if (KEYWORDS.has(word)) out += `<span class="k">${word}</span>`;
      else if (/^[A-Z]/.test(word)) out += `<span class="t">${word}</span>`;
      else out += escapeHtml(word);
    } else out += escapeHtml(raw);
  }
  return out;
};

const decorateListings = () => {
  document.querySelectorAll("pre[data-lang]").forEach((pre) => {
    if (pre.dataset.decorated) return;
    pre.dataset.decorated = "1";
    const raw = pre.textContent.replace(/\n$/, "");
    if (pre.dataset.lang === "bash") {
      pre.innerHTML = raw
        .split("\n")
        .map((line) => `<span class="line">${escapeHtml(line)}</span>`)
        .join("");
      return;
    }
    pre.innerHTML = raw
      .split("\n")
      .map((line) => `<span class="line">${highlight(line)}</span>`)
      .join("");
  });
};

/* ----------------------------------------------------------------- figures */

const cleanSvg = (svg) =>
  String(svg || "").replace(/<text\b[^>]*>[^<]*\bseries\b[^<]*<\/text>/, "");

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

const drawRecipes = () => {
  if (!engine) return;
  // Snippets call `@moonplot.plot()` with no theme, so the printed figure is the
  // library's default plate: it stays the same on a light or a dark sheet.
  const dark = true;
  document.querySelectorAll("[data-recipe]").forEach((slot) => {
    const box = slot.getBoundingClientRect();
    const width = Math.max(240, Math.round(box.width));
    const height = Math.max(180, Math.round(box.height || 220));
    const view = JSON.parse(engine.render_recipe(slot.dataset.recipe, dark, width, height));
    slot.innerHTML = cleanSvg(view.svg);
    const cells = slot.closest(".out");
    if (cells) {
      const pre = cells.querySelector("[data-cells]");
      if (pre && view.tty) pre.textContent = decodeAnsiGrid(view.tty, 48, 12);
    }
  });
};

/* ----------------------------------------------------------------- catalog */

const wireCatalog = () => {
  const bar = document.getElementById("catalog-filter");
  if (!bar) return;
  const input = document.getElementById("catalog-query");
  const count = document.getElementById("catalog-count");
  const chips = Array.from(document.querySelectorAll("[data-pkg-filter]"));
  const sections = Array.from(document.querySelectorAll("[data-pkg]"));
  const state = { pkg: "all", query: "" };

  const apply = () => {
    let shown = 0;
    sections.forEach((section) => {
      const inPkg = state.pkg === "all" || section.dataset.pkg === state.pkg;
      let visible = 0;
      section.querySelectorAll("[data-decl]").forEach((decl) => {
        const hit =
          inPkg &&
          (!state.query ||
            decl.dataset.decl.toLowerCase().includes(state.query) ||
            decl.textContent.toLowerCase().includes(state.query));
        decl.hidden = !hit;
        if (hit) visible += 1;
      });
      section.hidden = visible === 0;
      shown += visible;
    });
    if (count) count.textContent = String(shown);
  };

  if (input) {
    input.addEventListener("input", () => {
      state.query = input.value.trim().toLowerCase();
      apply();
    });
  }
  document.querySelectorAll("[data-copy-sig]").forEach((button) => {
    button.addEventListener("click", async (event) => {
      event.stopPropagation();
      const decl = button.closest(".decl");
      const sig = decl && decl.querySelector(".decl__sig");
      if (!sig) return;
      try {
        await navigator.clipboard.writeText(sig.textContent.trim());
        const old = button.textContent;
        button.textContent = "Copied";
        setTimeout(() => {
          button.textContent = old;
        }, 1100);
      } catch {
        /* the clipboard is optional */
      }
    });
  });

  chips.forEach((chip) => {
    chip.addEventListener("click", () => {
      state.pkg = chip.dataset.pkgFilter;
      chips.forEach((other) => {
        other.setAttribute("aria-pressed", other === chip ? "true" : "false");
      });
      apply();
    });
  });
  apply();
};

/* -------------------------------------------------------------------- boot */

const boot = async () => {
  decorateListings();
  wireCatalog();
  try {
    engine = await import(ENGINE);
  } catch (error) {
    document.querySelectorAll("[data-recipe]").forEach((slot) => {
      slot.innerHTML = "";
      const note = document.createElement("p");
      note.className = "notice";
      note.textContent =
        "This figure is compiled in the browser. Build docs/engine/moonplot.js with `moon build --target js --release src/examples/browser` to see it.";
      slot.appendChild(note);
    });
    return;
  }
  requestAnimationFrame(() => {
    drawRecipes();
    requestAnimationFrame(drawRecipes);
  });
};

document.addEventListener("plate:theme", () => drawRecipes());

let timer = 0;
window.addEventListener("resize", () => {
  clearTimeout(timer);
  timer = setTimeout(drawRecipes, 200);
});

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", boot);
} else {
  boot();
}

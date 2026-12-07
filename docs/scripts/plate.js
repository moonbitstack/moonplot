// Copyright 2026 Leo Cheng. SPDX-License-Identifier: Apache-2.0

// The plate shell: display mode, language, the fixed sheet furniture, and the
// guards that keep a plotted sheet from behaving like a text document.
(() => {
  const root = document.documentElement;
  const THEME_KEY = "moonplot_plate_theme";
  const TZ_KEY = "moonplot_plate_tz";
  const LANG_KEY = "moonplot_plate_lang";
  const THEME_MODES = ["system", "light", "dark", "scheduled"];

  /* ------------------------------------------------------------ the ruler */

  const drawTicks = () => {
    document.querySelectorAll("[data-ticks]").forEach((box) => {
      if (box.childElementCount) return;
      const step = 24;
      const n = Math.ceil(window.innerHeight / step);
      let html = "";
      for (let i = 0; i < n; i += 1) html += `<i style="top:${i * step}px"></i>`;
      box.innerHTML = html;
    });
  };

  /* ------------------------------------------------------------- language */

  const detectLang = () => {
    const saved = sessionStorage.getItem(LANG_KEY);
    if (saved === "zh" || saved === "en") return saved;
    const primary = String(
      (navigator.languages && navigator.languages[0]) || navigator.language || ""
    ).toLowerCase();
    if (primary.startsWith("zh")) return "zh";
    if (primary.startsWith("en")) return "en";
    return "en";
  };

  const applyLang = (lang, persist) => {
    if (persist) sessionStorage.setItem(LANG_KEY, lang);
    root.dataset.lang = lang;
    root.lang = lang === "zh" ? "zh-CN" : "en";
    document.querySelectorAll("[data-en][data-zh]").forEach((el) => {
      const next = lang === "zh" ? el.dataset.zh : el.dataset.en;
      if (next && el.textContent !== next) el.textContent = next;
    });
    document.querySelectorAll("[data-placeholder-en][data-placeholder-zh]").forEach((el) => {
      el.placeholder = lang === "zh" ? el.dataset.placeholderZh : el.dataset.placeholderEn;
    });
    const toggle = document.getElementById("lang-toggle");
    if (toggle) toggle.textContent = lang === "zh" ? "EN" : "中文";
    document.dispatchEvent(new CustomEvent("plate:lang", { detail: { lang } }));
  };

  /* ---------------------------------------------------------------- theme */

  const defaultTz = () => {
    try {
      return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
    } catch {
      return "UTC";
    }
  };

  const hourIn = (tz) => {
    try {
      const parts = new Intl.DateTimeFormat("en-GB", {
        hour: "numeric",
        hour12: false,
        timeZone: tz,
      }).formatToParts(new Date());
      const hour = parts.find((p) => p.type === "hour");
      return hour ? Number(hour.value) % 24 : new Date().getHours();
    } catch {
      return new Date().getHours();
    }
  };

  const resolve = (mode, tz) => {
    if (mode === "light" || mode === "dark") return mode;
    if (mode === "scheduled") {
      const h = hourIn(tz);
      return h >= 7 && h < 19 ? "light" : "dark";
    }
    return window.matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
  };

  const applyTheme = (mode, persist) => {
    if (persist) sessionStorage.setItem(THEME_KEY, mode);
    const tz = sessionStorage.getItem(TZ_KEY) || defaultTz();
    const before = root.dataset.resolvedTheme;
    const after = resolve(mode, tz);
    root.dataset.themeMode = mode;
    root.dataset.resolvedTheme = after;
    document.querySelectorAll("[data-theme-opt]").forEach((b) => {
      const on = b.dataset.themeOpt === mode;
      b.setAttribute("aria-pressed", on ? "true" : "false");
    });
    const glider = document.querySelector("[data-glider]");
    if (glider) glider.style.translate = `${Math.max(0, THEME_MODES.indexOf(mode)) * 100}% 0`;
    const cycle = document.getElementById("cycle-label");
    if (cycle) {
      cycle.textContent = { system: "AU", light: "DY", dark: "NT", scheduled: "TM" }[mode] || "AU";
    }
    const label = document.getElementById("tz-label");
    if (label) {
      const tzName = (sessionStorage.getItem(TZ_KEY) || defaultTz()).split("/").pop();
      label.textContent = tzName.replace(/_/g, " ").slice(0, 10).toUpperCase();
    }
    if (before !== after) {
      document.dispatchEvent(
        new CustomEvent("plate:theme", { detail: { dark: after === "dark" } })
      );
    }
  };

  /* ----------------------------------------------------------- page setup */

  const tzSelect = () => {
    const select = document.getElementById("tz-select");
    if (!select || select.options.length) return;
    const current = sessionStorage.getItem(TZ_KEY) || defaultTz();
    const zones = [
      current,
      "UTC",
      "Asia/Shanghai",
      "Asia/Tokyo",
      "Europe/London",
      "Europe/Berlin",
      "America/New_York",
      "America/Los_Angeles",
    ].filter((v, i, a) => v && a.indexOf(v) === i);
    select.innerHTML = zones
      .map((z) => `<option value="${z}">${z.replace(/_/g, " ")}</option>`)
      .join("");
    select.value = current;
    select.addEventListener("change", () => {
      sessionStorage.setItem(TZ_KEY, select.value);
      applyTheme(root.dataset.themeMode || "system", false);
    });
  };

  const setupMenu = () => {
    const trigger = document.getElementById("setup-trigger");
    const pop = document.getElementById("setup");
    if (!trigger || !pop) return;
    trigger.addEventListener("click", (event) => {
      event.stopPropagation();
      const open = pop.classList.toggle("is-open");
      trigger.setAttribute("aria-expanded", open ? "true" : "false");
    });
    document.addEventListener("click", (event) => {
      if (!pop.contains(event.target) && event.target !== trigger) {
        pop.classList.remove("is-open");
        trigger.setAttribute("aria-expanded", "false");
      }
    });
  };

  /* ------------------------------------------------------------- scrollbar */

  const onScroll = () => {
    root.classList.toggle("at-top", window.scrollY === 0);
    const mast = document.getElementById("mast");
    if (mast) mast.classList.toggle("is-condensed", window.scrollY > 42);
  };

  /* --------------------------------------------------------------- reveal */

  const reveal = () => {
    const items = document.querySelectorAll(".reveal");
    if (!items.length) return;
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-in");
            io.unobserve(entry.target);
          }
        });
      },
      { rootMargin: "0px 0px -8% 0px", threshold: 0.05 }
    );
    items.forEach((el) => io.observe(el));
  };

  /* --------------------------------------------------------------- guards */

  const guard = () => {
    document.addEventListener("dragstart", (event) => {
      if (!event.target.closest("[draggable='true']")) event.preventDefault();
    });
    document.addEventListener("keydown", (event) => {
      if (!(event.ctrlKey || event.metaKey) || event.altKey || event.shiftKey) return;
      if (String(event.key).toLowerCase() !== "a") return;
      const t = event.target;
      if (t && (t.tagName === "INPUT" || t.tagName === "TEXTAREA" || t.isContentEditable)) {
        return;
      }
      const selection = window.getSelection();
      const anchor = selection && selection.anchorNode
        ? selection.anchorNode.nodeType === 1
          ? selection.anchorNode
          : selection.anchorNode.parentElement
        : null;
      const pre = anchor && anchor.closest ? anchor.closest("pre") : null;
      event.preventDefault();
      if (pre && selection && !selection.isCollapsed) {
        const range = document.createRange();
        range.selectNodeContents(pre);
        selection.removeAllRanges();
        selection.addRange(range);
      }
    });
  };

  /* ---------------------------------------------------------------- wiring */

  const boot = () => {
    drawTicks();
    tzSelect();
    setupMenu();

    const params = new URLSearchParams(location.search);
    const asked = params.get("theme");
    const mode = THEME_MODES.includes(asked)
      ? asked
      : sessionStorage.getItem(THEME_KEY) || "system";
    applyTheme(mode, false);
    const wanted = params.get("lang");
    applyLang(wanted === "zh" || wanted === "en" ? wanted : detectLang(), false);

    document.querySelectorAll("[data-theme-opt]").forEach((b) => {
      b.addEventListener("click", () => applyTheme(b.dataset.themeOpt, true));
    });
    const cycleButton = document.getElementById("theme-cycle");
    if (cycleButton) {
      cycleButton.addEventListener("click", () => {
        const now = root.dataset.themeMode || "system";
        const next = THEME_MODES[(THEME_MODES.indexOf(now) + 1) % THEME_MODES.length];
        applyTheme(next, true);
      });
    }
    const langToggle = document.getElementById("lang-toggle");
    if (langToggle) {
      langToggle.addEventListener("click", () =>
        applyLang(root.dataset.lang === "zh" ? "en" : "zh", true)
      );
    }
    window
      .matchMedia("(prefers-color-scheme: dark)")
      .addEventListener("change", () => {
        if ((root.dataset.themeMode || "system") === "system") applyTheme("system", false);
      });

    document.querySelectorAll("[data-copy]").forEach((button) => {
      button.addEventListener("click", async () => {
        const target = document.querySelector(button.dataset.copy);
        if (!target) return;
        try {
          await navigator.clipboard.writeText(target.textContent.trim());
          const old = button.textContent;
          button.textContent = root.dataset.lang === "zh" ? "已复制" : "Copied";
          setTimeout(() => {
            button.textContent = old;
          }, 1200);
        } catch {
          /* the clipboard is optional */
        }
      });
    });

    onScroll();
    window.addEventListener("scroll", onScroll, { passive: true });
    window.addEventListener("resize", drawTicks, { passive: true });
    reveal();
    guard();
  };

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", boot);
  } else {
    boot();
  }
})();

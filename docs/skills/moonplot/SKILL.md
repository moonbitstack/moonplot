---
name: moonplot
description: "Grammar-of-graphics 2D and 3D data visualization for MoonBit on moonsurf: fluent Plot builder, moondata DataFrame integration, nice ticks, SVG/TTY export, and Pass3D surfaces."
---

# moonplot

Build 2D and 3D charts using `Plot` and render them to any `moonsurf` backend.

```bash
moon add moonbitstack/moonplot
```

```moonbit
let p = @moonplot.plot()
  .title("Metrics")
  .geom_bar(["a", "b", "c"], [4.0, 7.0, 5.0])
assert_true(@moonplot.svg(p).contains("Metrics"))
assert_true(@moonplot.tty(p, cols=40, rows=12).length() > 0)
```

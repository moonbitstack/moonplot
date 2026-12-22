---
name: moonplot
description: "Grammar-of-graphics 2D and 3D data visualization for MoonBit on moonsurf: scales, Oklab palettes, Vega-Lite JSON, Aes grouping, stat geoms, facets, ML/OTel diag charts, interact hit-test/brush/zoom, 3D isosurfaces/streamlines, and SVG/PDF/PNG/TTY export."
---

# moonplot

Build 2D and 3D charts using `Plot` and render them to SVG, PDF 1.4, PNG, Canvas 2D JSON, ANSI terminal cells, or `Pass3D`.

```bash
moon add moonbitstack/moonplot
```

```moonbit
let p = @moonplot.plot()
  .title("Metrics")
  .scales(y=@spec.Scale::Symlog(0.5))
  .geom_bar(["a", "b", "c"], [4.0, 7.0, 5.0])
assert_true(@moonplot.svg(p).contains("Metrics"))
assert_true(@moonplot.tty(p, cols=40, rows=12).length() > 0)
assert_true(@moonplot.pdf(p).length() > 100)
assert_true(@moonplot.png(p, width=160, height=100).length() > 100)
```

## Diagnostics, JSON, interaction, and 3D

```moonbit
let y = @moonvec.array([1.0, 4.0, 9.0])
let p2 = @grammar.Plot::new()
  .from_ndarray(y, name="signal")
  .geom_hist_ndarray(y, bins=3, name="hist")
let rt = @moonplot.from_json(@moonplot.to_json(p2))
assert_eq(rt.series.length(), 2)

let pareto = @diag.plot_pareto([1.0, 2.0, 3.0], [3.0, 2.0, 1.0])
assert_true(@render.to_svg(pareto).contains("<svg"))

let spans = [@diag.SpanRecord::new("root", 10.0, 5.0)]
assert_eq(@moonplot.span_waterfall(spans).series[0].kind, @spec.GeomKind::Segment)

let surf = @plot3d.Surface3D::from_ndarray(@moonvec.matrix([[0.0, 0.5], [0.4, 0.9]]))
assert_eq(surf.to_mesh().triangle_count(), 2)
assert_eq(surf.to_pass3d().scene_tag, "moonplot/surface3d")

let traj = @plot3d.Trajectory3D::new([0.0, 0.5, 1.0], [0.0, 0.2, 0.0], [0.0, 0.1, 0.4])
assert_eq(traj.to_pass3d().scene_tag, "moonplot/trajectory3d")
```

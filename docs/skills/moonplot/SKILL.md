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

## NDArray and 3D scenes

Bind `@moonvec.NDArray` tensors directly with `Plot::from_ndarray` / `Plot::geom_hist_ndarray`,
and build 3D meshes, scenes, and `Pass3D` frames with `Surface3D` and `PointCloud3D`:

```moonbit
let y = @moonvec.array([1.0, 4.0, 9.0])
let p2 = @grammar.Plot::new()
  .from_ndarray(y, name="signal")
  .geom_hist_ndarray(y, bins=3, name="hist")
assert_true(@moonplot.svg(p2).contains("<svg"))

let surf = @plot3d.Surface3D::from_ndarray(@moonvec.matrix([[0.0, 0.5], [0.4, 0.9]]))
assert_eq(surf.to_mesh().triangle_count(), 2)
assert_eq(surf.to_pass3d().scene_tag, "moonplot/surface3d")

let cloud = @plot3d.PointCloud3D::from_ndarray(@moonvec.matrix([[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]]))
assert_eq(cloud.to_scene().nodes.length(), 2)
```

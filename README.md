<p align="center">
  <img src="docs/assets/logo.svg" width="96" height="96" alt="" />
</p>

<h1 align="center">moonplot</h1>

<p align="center">A grammar of graphics for MoonBit.<br />
One <code>PlotSpec</code> compiles to SVG, ANSI cells, Canvas, DOM and a GPU pass through <code>moonsurf</code>.</p>

<p align="center">
  <a href="https://moonbitstack.github.io/moonplot/"><b>OVERVIEW</b></a> &middot;
  <a href="https://moonbitstack.github.io/moonplot/guide.html"><b>PLAYBOOK</b></a> &middot;
  <a href="https://moonbitstack.github.io/moonplot/api.html"><b>CATALOG</b></a> &middot;
  <a href="https://mooncakes.io/docs/moonbitstack/moonplot"><b>MOONCAKES</b></a>
</p>

```bash
moon add moonbitstack/moonplot
```

```moonbit
let p = @moonplot.plot()
  .title("Signal")
  .geom_area([0.0, 1.0, 2.0], [1.0, 3.0, 2.0], name="Load")
  .geom_line([0.0, 1.0, 2.0], [0.5, 2.0, 3.0], name="Plan")
assert_true(@moonplot.svg(p, width=480.0, height=260.0).contains("<svg"))
assert_true(@moonplot.tty(p, cols=48, rows=12).length() > 0)
```

## What it does

Declare a figure once, then present it on every surface a `moonsurf` frame can reach:
vector SVG, ANSI terminal cells, an HTML canvas, the DOM, or a native GPU pass.

- **Scales and ticks** — linear, log and ordinal domains with `nice_ticks` rounding, and a
  `PlotTheme` that carries the palette, grid and axis inks.
- **Geoms** — `geom_line`, `geom_area`, `geom_bar`, `geom_scatter`, `geom_hist`, layerable in call order.
- **Data** — bind columns of a `moondata` `DataFrame` by name with `Plot::from_df`, or bind `@moonvec.NDArray` tensors directly with `Plot::from_ndarray` and `Plot::geom_hist_ndarray`.
- **Surfaces & 3D** — `Surface3D::from_ndarray` and `PointCloud3D::from_ndarray` build `moon3d` meshes (`to_mesh`), scenes (`to_scene`), and `Pass3D` render passes (`to_pass3d`) alongside isometric fallback quads.

```moonbit
let y = @moonvec.array([1.0, 4.0, 9.0])
let p2 = @grammar.Plot::new()
  .from_ndarray(y, name="signal")
  .geom_hist_ndarray(y, bins=3, name="hist")
assert_true(@moonplot.svg(p2).contains("<svg"))

let grid = @moonvec.matrix([[0.0, 0.5], [0.4, 0.9]])
let surf = @plot3d.Surface3D::from_ndarray(grid, title="Height")
assert_eq(surf.to_mesh().triangle_count(), 2)
assert_eq(surf.to_scene().nodes.length(), 1)
assert_eq(surf.to_pass3d().scene_tag, "moonplot/surface3d")

let cloud = @plot3d.PointCloud3D::from_ndarray(@moonvec.matrix([[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]]))
assert_eq(cloud.to_scene().nodes.length(), 2)
```

## Packages

| Package | Role |
|:--|:--|
| `moonplot/spec` | Scales, `nice_ticks`, themes, series and `PlotSpec` |
| `moonplot/grammar` | The fluent `Plot` builder and `Plot::from_df` |
| `moonplot/render` | `PlotSpec` to `moonsurf.Frame`, SVG and ANSI cells |
| `moonplot/plot3d` | `Surface3D` emitting `Pass3D` and isometric quads |
| `moonplot` | The entry points: `plot`, `svg`, `tty`, `surface3d` |

## Conformance

- Grammar builders, SVG/HTML renderers, and `moondata`/`moonvec` adapters verified across all 4 targets (`wasm`, `wasm-gc`, `js`, `native`) on CI.

## License

Apache-2.0.

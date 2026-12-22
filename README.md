<p align="center">
  <img src="docs/assets/logo.svg" width="96" height="96" alt="" />
</p>

<h1 align="center">moonplot</h1>

<p align="center">A grammar of graphics for MoonBit.<br />
One <code>PlotSpec</code> compiles to SVG, PDF, PNG, Canvas, ANSI cells, DOM and GPU passes through <code>moonsurf</code>.</p>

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
assert_true(@moonplot.pdf(p, width=480.0, height=260.0).length() > 100)
assert_true(@moonplot.png(p, width=240, height=130).length() > 100)
```

## What it does

Declare a figure once, then present it on every surface a `moonsurf` frame can reach:
vector SVG, vector PDF 1.4, standalone RGBA PNG, Canvas 2D JSON commands, ANSI terminal cells,
or a native GPU pass.

- **Scales, palettes & JSON** — `Linear`, `Log10`, `Symlog`, `Sqrt`, `Time`, and `Band` scales with exact inverse mapping, Wilkinson `nice_ticks`, Oklab-interpolated `Viridis`/`Magma`/`Inferno`/`Cividis`/`Coolwarm`/`Tab10` palettes with `Colorbar`, and lossless Vega-Lite v5 compatible JSON (`to_json`/`from_json`).
- **Grammar & statistical geoms** — `geom_line`, `geom_area`, `geom_bar`, `geom_scatter`, `geom_hist`, `geom_boxplot`, `geom_violin`, `geom_density`, `geom_ecdf`, `geom_ribbon`, `geom_errorbar`, `geom_smooth` (OLS & LOESS), `geom_heatmap`, `geom_contour` (Marching Squares), `geom_segment`, and `geom_text`, plus multi-channel `Aes` grouping via `from_df_aes`.
- **Facets & composition** — `facet_wrap`, `facet_grid`, `coord_flip`, `coord_polar`, and `ChartGrid` (`beside`, `above`, `grid_layout`).
- **ML & observability diagnostics (`moonplot/diag`)** — `plot_roc_pr`, `plot_confusion`, `plot_calibration`, `plot_survival`, `plot_feature_importance`, `plot_waterfall`, `plot_beeswarm`, `plot_pdp`, `plot_parallel_coords`, `plot_pareto`, `plot_training_curves`, and `plot_span_waterfall`.
- **Interactive geometry (`moonplot/interact`)** — pure `data_to_screen`, `screen_to_data`, `hit_test`, `brush_select`, and anchor-preserving `zoom_pan`.
- **Surfaces & 3D (`moonplot/plot3d`)** — `Surface3D`, `PointCloud3D`, `Isosurface3D` (crack-free Marching Tetrahedra with parabolic edge interpolation), `VectorField3D` (RK4 streamlines), and `Trajectory3D` tubular meshes exporting to `moon3d` scenes and `Pass3D`.

```moonbit
let y = @moonvec.array([1.0, 4.0, 9.0])
let p2 = @grammar.Plot::new()
  .from_ndarray(y, name="signal")
  .geom_hist_ndarray(y, bins=3, name="hist")
assert_true(@moonplot.svg(p2).contains("<svg"))

let wf = @diag.plot_waterfall(0.5, [
  @diag.WaterfallItem::new("age", 0.25),
  @diag.WaterfallItem::new("score", -0.1),
])
assert_true(@render.to_svg(wf).contains("<svg"))

let grid = @moonvec.matrix([[0.0, 0.5], [0.4, 0.9]])
let surf = @plot3d.Surface3D::from_ndarray(grid, title="Height")
assert_eq(surf.to_mesh().triangle_count(), 2)
assert_eq(surf.to_scene().nodes.length(), 1)
assert_eq(surf.to_pass3d().scene_tag, "moonplot/surface3d")

let cloud = @plot3d.PointCloud3D::from_ndarray(@moonvec.matrix([[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]]))
assert_eq(cloud.to_scene().nodes.length(), 2)

let traj = @plot3d.Trajectory3D::new([0.0, 0.5, 1.0], [0.0, 0.2, 0.0], [0.0, 0.1, 0.4])
assert_eq(traj.to_pass3d().scene_tag, "moonplot/trajectory3d")
```

## Packages

| Package | Role |
|:--:|:--:|
| `moonplot/spec` | Scales, inverse transforms, Oklab palettes, `Colorbar`, `PlotTheme`, `PlotSpec` & Vega-Lite JSON |
| `moonplot/grammar` | Fluent `Plot` builder, `Aes` DataFrame grouping, `stat` geoms, `facet_wrap`/`facet_grid`, `ChartGrid` |
| `moonplot/diag` | Supervised, attribution, HPO Pareto/parallel-coords, training, and OTel span waterfall charts |
| `moonplot/interact` | Screen/data inverse projection, `hit_test`, `brush_select`, and `zoom_pan` |
| `moonplot/plot3d` | `Surface3D`, `PointCloud3D`, `Isosurface3D`, `VectorField3D`, and `Trajectory3D` |
| `moonplot/render` | `render_frame`, `render_grid_frame`, SVG, ANSI TTY, Canvas JSON, PDF 1.4, RGBA, and PNG |
| `moonplot/laws` | Formally verified bounds via `moon prove` |
| `moonplot` | Entry points: `plot`, `frame`, `svg`, `grid_svg`, `tty`, `pdf`, `png`, JSON, interact, and 3D helpers |

## Conformance

- Grammar builders, Vega-Lite JSON round-trip, Oklab palettes, diagnostic charts, 3D isosurfaces/streamlines, interactive hit-testing, and SVG/PDF/PNG/TTY renderers verified across all 4 targets (`wasm`, `wasm-gc`, `js`, `native`) on CI.
- `moon prove src/laws` verifies viewport, tick-count, facet-grid capacity, and channel-clamp invariants.

## License

Apache-2.0.

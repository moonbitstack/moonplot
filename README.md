# moonplot

Grammar-of-graphics 2D and 3D data visualization for MoonBit, rendering to
`moonsurf` frames (SVG, TTY, Canvas, DOM, and native).

```bash
moon add moonbitstack/moonplot
```

```moonbit
let p = @moonplot.plot()
  .title("Signal")
  .geom_line([0.0, 1.0, 2.0], [1.0, 3.0, 2.0])
assert_true(@moonplot.svg(p).contains("<svg"))
```

## Packages

| Package | Role |
|:--|:--|
| `moonplot/spec` | Scales, `nice_ticks`, themes, series, `PlotSpec` |
| `moonplot/grammar` | Fluent `Plot` builder and `from_df` (`moondata`) |
| `moonplot/render` | Compiles `PlotSpec` to `moonsurf.Frame`, SVG, and TTY |
| `moonplot/plot3d` | `Surface3D` emitting `moonsurf.Pass3D` + isometric fallback |

## License

Apache-2.0.

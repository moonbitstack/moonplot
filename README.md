<p align="center">
  <img src="docs/assets/logo.svg" width="88" height="88" alt="moonplot logo" />
</p>

# moonplot

Grammar-of-graphics 2D and 3D data visualization for MoonBit, compiling typed series and `moondata` DataFrames to `moonsurf` frames across SVG, ANSI TTY, HTML5 Canvas, DOM, and native GPU surfaces.

Documentation & live BI observatory: **https://moonbitstack.github.io/moonplot/**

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
|:--:|:--:|
| `moonplot/spec` | Scales, `nice_ticks`, themes, series, and `PlotSpec` |
| `moonplot/grammar` | Fluent `Plot` builder and `Plot::from_df` (`moondata`) |
| `moonplot/render` | Compiles `PlotSpec` to `moonsurf.Frame`, SVG, and ANSI TTY |
| `moonplot/plot3d` | `Surface3D` emitting `moonsurf.Pass3D` and isometric vector quads |

## License

Apache-2.0.

///|
fn bi_theme(dark : Bool) -> @spec.PlotTheme {
  if dark {
    {
      background: @moonrgba.Color::rgb(16, 22, 34),
      panel: @moonrgba.Color::rgb(12, 17, 27),
      grid: @moonrgba.Color::rgb(30, 41, 59),
      axis: @moonrgba.Color::rgb(148, 163, 184),
      text: @moonrgba.Color::rgb(241, 245, 249),
      palette: [
        @moonrgba.Color::rgb(56, 189, 248),
        @moonrgba.Color::rgb(45, 212, 191),
        @moonrgba.Color::rgb(251, 191, 36),
        @moonrgba.Color::rgb(251, 113, 133),
      ],
    }
  } else {
    {
      background: @moonrgba.Color::rgb(255, 255, 255),
      panel: @moonrgba.Color::rgb(248, 250, 252),
      grid: @moonrgba.Color::rgb(226, 232, 240),
      axis: @moonrgba.Color::rgb(100, 116, 139),
      text: @moonrgba.Color::rgb(15, 23, 42),
      palette: [
        @moonrgba.Color::rgb(37, 99, 235),
        @moonrgba.Color::rgb(13, 148, 136),
        @moonrgba.Color::rgb(217, 119, 6),
        @moonrgba.Color::rgb(225, 29, 72),
      ],
    }
  }
}

///|
#export_name("render_bi_deck")
pub fn render_bi_deck(cohort : String, dark : Bool) -> String {
  let th = bi_theme(dark)
  let xs = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
  let (
    ys_actual,
    ys_target,
    bars_lbl,
    bars_val,
    scat_x,
    scat_y,
    kpi_peak,
    kpi_delta,
    kpi_vol,
    kpi_ridge,
    ridge_scale,
  ) = match cohort {
    "quant" =>
      (
        [112.0, 128.0, 124.0, 149.0, 163.0, 158.0, 184.0, 206.0],
        [105.0, 115.0, 126.0, 136.0, 148.0, 160.0, 172.0, 185.0],
        ["Equities", "Rates", "FX", "Vol", "Credit"],
        [84.5, 68.2, 53.0, 91.4, 47.8],
        [12.0, 18.0, 25.0, 31.0, 39.0, 46.0, 55.0, 64.0, 72.0],
        [1.42, 1.68, 1.55, 1.94, 2.18, 2.09, 2.46, 2.71, 2.89],
        "206.0 bps",
        "+21.8%",
        "$3.45B",
        "2.89 Sharpe",
        1.35,
      )
    "fab" =>
      (
        [88.4, 90.1, 91.6, 92.8, 94.0, 95.3, 96.8, 97.9],
        [87.0, 88.5, 90.0, 91.5, 93.0, 94.0, 95.0, 96.0],
        ["N3E", "N3P", "N5", "CoWoS", "EUV"],
        [97.9, 95.4, 99.1, 93.8, 96.2],
        [180.0, 200.0, 220.0, 240.0, 260.0, 280.0, 300.0, 320.0, 340.0],
        [98.8, 98.4, 97.9, 97.5, 96.9, 96.1, 95.8, 95.0, 94.4],
        "99.1%",
        "+2.4 pp",
        "48,200 wfr",
        "0.042 d/cm2",
        0.92,
      )
    _ =>
      (
        [240.0, 275.0, 310.0, 298.0, 364.0, 412.0, 458.0, 518.0],
        [220.0, 250.0, 280.0, 310.0, 345.0, 380.0, 415.0, 450.0],
        ["APAC", "EMEA", "US-East", "US-West", "Edge"],
        [164.0, 138.0, 196.0, 152.0, 118.0],
        [18.0, 26.0, 35.0, 44.0, 53.0, 62.0, 71.0, 82.0, 91.0],
        [4.2, 4.8, 5.4, 6.1, 7.0, 8.4, 10.2, 13.5, 17.8],
        "518k rps",
        "+18.4%",
        "2.88B req",
        "17.8 ms p99",
        1.0,
      )
  }

  let p_trend = @moonplot.plot(theme=th)
    .title("Horizon Throughput vs. Baseline")
    .subtitle("geom_area + geom_line")
    .geom_area(xs, ys_actual, name="Actual")
    .geom_line(xs, ys_target, name="Target", width=2.0)

  let p_bar = @moonplot.plot(theme=th)
    .title("Segment Contribution")
    .subtitle("geom_bar ordinal scale")
    .geom_bar(bars_lbl, bars_val, name="Volume")

  let p_scatter = @moonplot.plot(theme=th)
    .title("Load vs. Response Dispersion")
    .subtitle("geom_scatter + envelope")
    .geom_scatter(scat_x, scat_y, name="Samples", radius=4.5)
    .geom_line(scat_x, scat_y, name="Envelope", width=1.4)

  let rows : Int32 = 9
  let cols : Int32 = 9
  let heights : Array[Double] = []
  for r in 0..<9 {
    for c in 0..<9 {
      let dr = (r.to_double() - 4.0) * 0.55
      let dc = (c.to_double() - 4.0) * 0.55
      let d2 = dr * dr + dc * dc
      let z = (1.0 / (1.0 + d2) * 14.0 + (r + c).to_double() * 0.45) *
        ridge_scale
      heights.push(z)
    }
  }
  let surf = @plot3d.Surface3D::new(
    rows,
    cols,
    heights,
    title="3D Response Topology (moonsurf Pass3D)",
    theme=th,
  )
  let svg_trend = @moonplot.svg(p_trend, width=540.0, height=256.0)
  let svg_bar = @moonplot.svg(p_bar, width=540.0, height=256.0)
  let svg_scatter = @moonplot.svg(p_scatter, width=540.0, height=256.0)
  let svg_3d = @svg.render(surf.to_frame(width=540.0, height=256.0))
  let tty_raw = @moonplot.tty(p_trend, cols=62, rows=12)

  let j : Json = {
    "trendSvg": Json::string(svg_trend),
    "barSvg": Json::string(svg_bar),
    "scatterSvg": Json::string(svg_scatter),
    "surf3dSvg": Json::string(svg_3d),
    "tty": Json::string(tty_raw),
    "kpiPeak": Json::string(kpi_peak),
    "kpiDelta": Json::string(kpi_delta),
    "kpiVol": Json::string(kpi_vol),
    "kpiRidge": Json::string(kpi_ridge),
  }
  j.stringify()
}

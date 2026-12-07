// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// One headline measure of the plate: identity, formatted value, movement.
priv struct Measure {
  id : String
  label : String
  value : String
  unit : String
  delta : String
  tone : String
  note : String
}

///|
/// The three datasets the plate can slice through. Weekly observations are the
/// source of truth; monthly and quarterly views are rollups of the same series,
/// so switching the grain never changes the total.
priv struct Deck {
  key : String
  name : String
  meta : String
  unit : String
  actual : Array[Double]
  target : Array[Double]
  prior : Array[Double]
  segments : Array[String]
  segment_values : Array[Double]
  load : Array[Double]
  response : Array[Double]
  surface : Array[Double]
  measures : Array[Measure]
}

///|
fn rollup(xs : Array[Double], group : Int32) -> Array[Double] {
  let out : Array[Double] = []
  let n = group
  if n <= 1 {
    for x in xs {
      out.push(x)
    }
    return out
  }
  let mut i = 0
  while i < xs.length() {
    let mut sum = 0.0
    let mut used = 0
    let mut j = 0
    while j < n && i + j < xs.length() {
      sum = sum + xs[i + j]
      used = used + 1
      j = j + 1
    }
    out.push(sum / used.to_double())
    i = i + n
  }
  out
}

///|
/// Weekly, monthly and quarterly labels for a slice.
fn grain_labels(grain : String) -> Array[String] {
  let weeks : Array[String] = []
  let months = [
    "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV",
    "DEC",
  ]
  let quarters = ["Q1", "Q2", "Q3", "Q4"]
  if grain == "week" {
    for i in 0..<24 {
      let n = i + 1
      weeks.push(if n < 10 { "W0\{n}" } else { "W\{n}" })
    }
    return weeks
  }
  if grain == "quarter" {
    return quarters
  }
  let out : Array[String] = []
  for m in months {
    out.push(m)
  }
  out
}

///|
fn grain_group(grain : String) -> Int32 {
  if grain == "week" {
    1
  } else if grain == "quarter" {
    6
  } else {
    2
  }
}

///|
fn surface_of(key : String) -> Array[Double] {
  let rows = 11
  let cols = 11
  let out : Array[Double] = []
  for r in 0..<rows {
    for c in 0..<cols {
      let dr = r.to_double() - 5.0
      let dc = c.to_double() - 5.0
      let z = if key == "quant" {
        // Two ridges crossing: a fast sleeve and a slow one.
        9.0 / (1.0 + 0.34 * ((dr + 1.6) * (dr + 1.6))) +
        7.0 / (1.0 + 0.52 * ((dc - 1.4) * (dc - 1.4))) +
        0.55 * dc
      } else if key == "yield" {
        // A bowl: yield falls off toward the wafer rim.
        8.0 + 7.0 / (1.0 + 0.30 * (dr * dr + dc * dc)) - 0.42 * r.to_double()
      } else {
        // One dome with a shoulder, rising toward the back of the shard map.
        16.0 / (1.0 + 0.12 * (dr * dr + 0.8 * dc * dc)) + 0.42 * r.to_double()
      }
      out.push(z)
    }
  }
  out
}

///|
fn deck_of(key : String) -> Deck {
  let ed = "edge"
  let (actual, target, prior, segments, segment_values, load, response, measures
  ) = if key == "quant" {
    (
      [
        96.0, 102.0, 99.0, 108.0, 113.0, 110.0, 118.0, 124.0, 121.0, 129.0, 134.0,
        131.0, 139.0, 145.0, 141.0, 148.0, 155.0, 151.0, 159.0, 164.0, 160.0, 167.0,
        175.0, 184.0,
      ],
      [
        90.0, 94.0, 98.0, 102.0, 106.0, 110.0, 114.0, 118.0, 122.0, 126.0, 130.0,
        134.0, 138.0, 142.0, 146.0, 150.0, 154.0, 158.0, 162.0, 166.0, 170.0, 174.0,
        178.0, 182.0,
      ],
      [
        84.0, 86.0, 88.0, 91.0, 94.0, 93.0, 97.0, 100.0, 99.0, 103.0, 106.0, 105.0,
        109.0, 112.0, 111.0, 115.0, 119.0, 117.0, 121.0, 124.0, 123.0, 127.0, 131.0,
        136.0,
      ],
      ["EQ", "RATES", "FX", "VOL", "CREDIT"],
      [84.5, 68.2, 53.0, 91.4, 47.8],
      [12.0, 18.0, 24.0, 30.0, 37.0, 44.0, 51.0, 58.0, 66.0, 74.0, 83.0, 91.0],
      [1.42, 1.55, 1.61, 1.74, 1.82, 1.79, 1.94, 2.06, 2.11, 2.28, 2.41, 2.68],
      [
        {
          id: "M-01",
          label: "Alpha",
          value: "184",
          unit: "bps",
          delta: "+21.8%",
          tone: "good",
          note: "vs. prior 24 weeks",
        },
        {
          id: "M-02",
          label: "Gross exposure",
          value: "3.45",
          unit: "B USD",
          delta: "+6.2%",
          tone: "good",
          note: "five desks, net of hedge",
        },
        {
          id: "M-03",
          label: "Sharpe",
          value: "2.68",
          unit: "ratio",
          delta: "+0.41",
          tone: "good",
          note: "trailing 24-week window",
        },
        {
          id: "M-04",
          label: "Drawdown",
          value: "3.1",
          unit: "%",
          delta: "-0.4 pp",
          tone: "good",
          note: "peak to trough, daily marks",
        },
      ],
    )
  } else if key == "yield" {
    (
      [
        92.1, 92.4, 92.8, 93.0, 93.4, 93.2, 93.9, 94.1, 94.0, 94.4, 94.8, 94.6, 95.0,
        95.3, 95.1, 95.5, 95.8, 95.6, 96.0, 96.2, 96.1, 96.4, 96.7, 97.0,
      ],
      [
        92.0, 92.4, 92.8, 93.2, 93.6, 94.0, 94.4, 94.8, 95.2, 95.6, 96.0, 96.4, 96.8,
        97.2, 97.6, 98.0, 98.4, 98.8, 99.0, 99.0, 99.0, 99.0, 99.0, 99.0,
      ],
      [
        91.4, 91.6, 91.7, 91.9, 92.2, 92.0, 92.5, 92.7, 92.6, 92.9, 93.2, 93.1, 93.4,
        93.6, 93.5, 93.8, 94.0, 93.9, 94.2, 94.4, 94.3, 94.5, 94.7, 94.9,
      ],
      ["N3E", "N3P", "N5", "CoWoS", "EUV"],
      [97.9, 95.4, 99.1, 93.8, 96.2],
      [
        180.0, 196.0, 210.0, 224.0, 238.0, 252.0, 266.0, 280.0, 294.0, 308.0, 322.0,
        336.0,
      ],
      [98.8, 98.5, 98.2, 97.9, 97.6, 97.2, 96.9, 96.5, 96.1, 95.7, 95.2, 94.6],
      [
        {
          id: "M-01",
          label: "Wafer yield",
          value: "97.0",
          unit: "%",
          delta: "+2.4 pp",
          tone: "good",
          note: "300 mm line, 24-week mean",
        },
        {
          id: "M-02",
          label: "Wafers out",
          value: "48,200",
          unit: "wfr",
          delta: "+3.1%",
          tone: "good",
          note: "good die released to test",
        },
        {
          id: "M-03",
          label: "Defect density",
          value: "0.042",
          unit: "per cm²",
          delta: "-0.009",
          tone: "good",
          note: "inline inspection, all layers",
        },
        {
          id: "M-04",
          label: "Line uptime",
          value: "99.3",
          unit: "%",
          delta: "+0.2 pp",
          tone: "good",
          note: "excluding scheduled PM",
        },
      ],
    )
  } else {
    (
      [
        232.0, 241.0, 238.0, 249.0, 256.0, 251.0, 262.0, 271.0, 266.0, 278.0, 289.0,
        284.0, 296.0, 305.0, 298.0, 312.0, 324.0, 318.0, 331.0, 342.0, 337.0, 350.0,
        361.0, 372.0,
      ],
      [
        226.0, 232.0, 238.0, 244.0, 250.0, 256.0, 262.0, 268.0, 274.0, 280.0, 286.0,
        292.0, 298.0, 304.0, 310.0, 316.0, 322.0, 328.0, 334.0, 340.0, 346.0, 352.0,
        358.0, 364.0,
      ],
      [
        214.0, 218.0, 221.0, 225.0, 231.0, 228.0, 236.0, 240.0, 238.0, 244.0, 249.0,
        246.0, 252.0, 256.0, 251.0, 258.0, 263.0, 259.0, 266.0, 271.0, 268.0, 275.0,
        281.0, 286.0,
      ],
      ["APAC", "EMEA", "US-EAST", "US-WEST", "LATAM", "EDGE"],
      [164.0, 138.0, 196.0, 152.0, 71.0, 118.0],
      [18.0, 26.0, 33.0, 41.0, 48.0, 55.0, 62.0, 69.0, 76.0, 83.0, 90.0, 96.0],
      [4.2, 4.6, 5.1, 5.7, 6.3, 6.9, 7.6, 8.4, 9.3, 10.6, 12.9, 17.8],
      [
        {
          id: "M-01",
          label: "Peak throughput",
          value: "372",
          unit: "k rps",
          delta: "+18.4%",
          tone: "good",
          note: "vs. prior 24-week cycle",
        },
        {
          id: "M-02",
          label: "Requests served",
          value: "6.42",
          unit: "B",
          delta: "+9.7%",
          tone: "good",
          note: "six regions, rolling 24 weeks",
        },
        {
          id: "M-03",
          label: "P99 response",
          value: "17.8",
          unit: "ms",
          delta: "+2.6 ms",
          tone: "bad",
          note: "saturation at the far edge",
        },
        {
          id: "M-04",
          label: "Edge dispersion",
          value: "2.9",
          unit: "sigma",
          delta: "-0.3",
          tone: "good",
          note: "spread across regions",
        },
      ],
    )
  }
  {
    key: if key == "quant" || key == "yield" {
      key
    } else {
      ed
    },
    name: if key == "quant" {
      "Multi-Desk Quant Alpha"
    } else if key == "yield" {
      "Semiconductor Wafer Yield"
    } else {
      "Cloud Edge Telemetry"
    },
    meta: if key == "quant" {
      "FIVE DESKS · 24 WEEKS"
    } else if key == "yield" {
      "300 MM LINE · 24 WEEKS"
    } else {
      "SIX REGIONS · 24 WEEKS"
    },
    unit: if key == "quant" {
      "bps"
    } else if key == "yield" {
      "%"
    } else {
      "k rps"
    },
    actual,
    target,
    prior,
    segments,
    segment_values,
    load,
    response,
    surface: surface_of(key),
    measures,
  }
}

///|
fn fmt_int(v : Double) -> String {
  let n = v.round().to_int()
  "\{n}"
}

///|
fn fmt_one(v : Double) -> String {
  let scaled = (v * 10.0).round().to_int()
  let whole = scaled / 10
  let frac = scaled % 10
  let sign = if scaled < 0 { "-" } else { "" }
  let a = if whole < 0 { -whole } else { whole }
  let f = if frac < 0 { -frac } else { frac }
  "\{sign}\{a}.\{f}"
}

///|
fn fmt_two(v : Double) -> String {
  let scaled = (v * 100.0).round().to_int()
  let whole = scaled / 100
  let frac = scaled % 100
  let sign = if scaled < 0 { "-" } else { "" }
  let a = if whole < 0 { -whole } else { whole }
  let f = if frac < 0 { -frac } else { frac }
  let pad = if f < 10 { "0" } else { "" }
  "\{sign}\{a}.\{pad}\{f}"
}

// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "rollup keeps the weekly mean at every grain" {
  let weekly = [1.0, 3.0, 5.0, 7.0, 9.0, 11.0]
  let monthly = rollup(weekly, 2)
  assert_eq(monthly.length(), 3)
  let mut week_sum = 0.0
  for v in weekly {
    week_sum = week_sum + v
  }
  let mut month_sum = 0.0
  for v in monthly {
    month_sum = month_sum + v * 2.0
  }
  assert_true((week_sum - month_sum).abs() < 1.0e-9)
  let quarterly = rollup(weekly, 6)
  assert_eq(quarterly.length(), 1)
  assert_true((quarterly[0] - 6.0).abs() < 1.0e-9)
}

///|
test "geom_for pads an ordinal bar domain and drops the floor to zero" {
  let g = geom_for(600.0, 300.0, [0.0, 1.0, 2.0], [12.0, 15.0, 9.0], true)
  assert_true((g.x0 + 0.65).abs() < 1.0e-9)
  assert_true((g.x1 - 2.65).abs() < 1.0e-9)
  assert_eq(g.y0, 0.0)
  assert_true(g.y1 > 16.4 && g.y1 < 16.6)
  assert_eq(g.l, 56.0)
  assert_eq(g.t, 20.0)
}

///|
test "geom_for rejects an empty domain instead of dividing by it" {
  let g = geom_for(400.0, 200.0, [0.0], [4.0], false)
  assert_true(g.x1 > g.x0)
  assert_true(g.y1 > g.y0)
}

///|
test "the overlay frame is the plot rectangle the svg draws" {
  let xs = [0.0, 1.0, 2.0, 3.0]
  let ys = [4.0, 9.0, 6.0, 12.0]
  let svg = svg_of(@moonplot.plot().geom_line(xs, ys, name="s"), 640.0, 320.0)
  let g = geom_for(640.0, 320.0, xs, ys, false)
  // render_frame reserves 56 on the left and 78 in total, 20 on top and 56 in total.
  assert_eq(g.w, 562.0)
  assert_eq(g.h, 264.0)
  assert_true(svg.contains("width=\"562\""))
  assert_true(svg.contains("height=\"264\""))
}

///|
test "the quadratic fit recovers a known curve" {
  let xs : Array[Double] = [-2.0, -1.0, 0.0, 1.0, 2.0, 3.0]
  let ys : Array[Double] = []
  for x in xs {
    ys.push(2.0 + 3.0 * x + 4.0 * x * x)
  }
  let (a, b, c) = fit_quadratic(xs, ys)
  assert_true((a - 2.0).abs() < 1.0e-9)
  assert_true((b - 3.0).abs() < 1.0e-9)
  assert_true((c - 4.0).abs() < 1.0e-9)
}

///|
test "fit_samples spans the cloud and brackets the curve" {
  let xs : Array[Double] = [0.0, 1.0, 2.0, 3.0, 4.0]
  let ys : Array[Double] = [1.0, 2.0, 5.0, 10.0, 17.0]
  let (fx, fy, up, dn) = fit_samples(xs, ys, 12)
  assert_eq(fx.length(), 12)
  assert_eq(fy.length(), 12)
  assert_true(fx[0] == 0.0 && fx[11] == 4.0)
  for i in 0..<12 {
    assert_true(up[i] >= fy[i])
    assert_true(dn[i] <= fy[i])
  }
}

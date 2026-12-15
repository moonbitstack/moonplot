///|
test "Plot::from_ndarray and geom_hist_ndarray bind moonvec.NDArray" {
  let y = @moonvec.array([1.0, 4.0, 9.0])
  let x = @moonvec.array([1.0, 2.0, 3.0])
  let p = @grammar.Plot::new()
    .from_ndarray(y, name="auto_x")
    .from_ndarray(y, x~, kind=@spec.GeomKind::Scatter, name="xy")
    .geom_hist_ndarray(y, bins=3, name="h")
  let s = p.spec()
  assert_eq(s.series.length(), 3)
  assert_eq(s.series[0].xs, [0.0, 1.0, 2.0])
  assert_eq(s.series[0].ys, [1.0, 4.0, 9.0])
  assert_eq(s.series[1].xs, [1.0, 2.0, 3.0])
  assert_eq(s.series[1].kind, @spec.GeomKind::Scatter)
  assert_eq(s.series[2].kind, @spec.GeomKind::Histogram)
}

///|
test "Plot::from_ndarray validates 1-D rank and matching x/y lengths" {
  let y2d = @moonvec.matrix([[1.0, 2.0], [3.0, 4.0]])
  let r1 : Result[@grammar.Plot, @moonvec.Refused] = Ok(
    @grammar.Plot::new().from_ndarray(y2d),
  ) catch {
    e => Err(e)
  }
  assert_true(r1 is Err(Domain(_)))

  let y = @moonvec.array([1.0, 2.0, 3.0])
  let x_bad = @moonvec.array([1.0, 2.0])
  let r2 : Result[@grammar.Plot, @moonvec.Refused] = Ok(
    @grammar.Plot::new().from_ndarray(y, x=x_bad),
  ) catch {
    e => Err(e)
  }
  assert_true(r2 is Err(ShapeMismatch(_)))
}

// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "Isosurface3D extracts sphere x^2+y^2+z^2=R^2 with vertex error < 1e-5" {
  let n = 11
  let r_target = 0.8
  let level = r_target * r_target
  let vals : Array[Double] = Array(capacity=n * n * n)
  for i in 0..<n {
    let x = -1.2 + 2.4 * i.to_double() / (n - 1).to_double()
    for j in 0..<n {
      let y = -1.2 + 2.4 * j.to_double() / (n - 1).to_double()
      for k in 0..<n {
        let z = -1.2 + 2.4 * k.to_double() / (n - 1).to_double()
        vals.push(x * x + y * y + z * z)
      }
    }
  }
  let iso = @plot3d.Isosurface3D::new(
    n,
    n,
    n,
    vals,
    level~,
    x_min=-1.2,
    x_max=1.2,
    y_min=-1.2,
    y_max=1.2,
    z_min=-1.2,
    z_max=1.2,
  )
  let mesh = iso.to_mesh()
  assert_true(mesh.triangle_count() > 200)
  for v in mesh.vertices {
    let x = v.position.x.to_double()
    let y = v.position.y.to_double()
    let z = v.position.z.to_double()
    let dist = (x * x + y * y + z * z).sqrt()
    assert_true((dist - r_target).abs() < 1.0e-5)
  }
  for idx in mesh.indices {
    assert_true(idx.to_int() < mesh.vertices.length())
  }
  assert_eq(iso.to_pass3d().scene_tag, "moonplot/isosurface3d")
}

///|
test "VectorField3D RK4 streamline preserves radius on rotational field" {
  let pts = @plot3d.trace_streamline_rk4(
    fn(x, y, _z) { (-y, x, 0.0) },
    (1.0, 0.0, 0.0),
    step_size=0.05,
    steps=100,
  )
  assert_eq(pts.length(), 101)
  for p in pts {
    let r = (p.0 * p.0 + p.1 * p.1).sqrt()
    assert_true((r - 1.0).abs() < 1.0e-4)
  }
  let vf = @plot3d.VectorField3D::new(
    [0.0, 1.0],
    [0.0, 0.0],
    [0.0, 0.0],
    [1.0, 0.0],
    [0.0, 1.0],
    [0.0, 0.0],
  )
  assert_true(vf.trace_streamline((0.2, 0.0, 0.0), steps=5).length() == 6)
  assert_eq(vf.to_pass3d().scene_tag, "moonplot/vectorfield3d")
}

///|
test "Trajectory3D builds valid tubular mesh from NDArray" {
  let arr = @moonvec.matrix([[0.0, 0.0, 0.0], [0.5, 0.2, 0.1], [1.0, 0.0, 0.4]])
  let traj = @plot3d.Trajectory3D::from_ndarray(arr, radius=0.04, sides=6)
  let mesh = traj.to_mesh()
  assert_eq(mesh.vertices.length(), 18)
  assert_eq(mesh.triangle_count(), 24)
  assert_eq(traj.to_pass3d().scene_tag, "moonplot/trajectory3d")
}

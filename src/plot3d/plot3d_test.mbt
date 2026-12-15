// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "Surface3D emits Pass3D and isometric fallback DrawCmds" {
  let surf = @plot3d.Surface3D::new(3, 3, [
    0.0, 0.5, 1.0, 0.4, 0.9, 0.6, 0.1, 0.3, 0.2,
  ])
  let frame = surf.to_frame()
  assert_eq(frame.passes_3d.length(), 1)
  assert_eq(frame.draw.length(), 5)
}

///|
test "Surface3D::from_ndarray builds moon3d Mesh, Scene, and Pass3D" {
  let grid = @moonvec.matrix([[0.0, 0.5, 1.0], [0.4, 0.9, 0.6], [0.1, 0.3, 0.2]])
  let surf = @plot3d.Surface3D::from_ndarray(grid, title="ND Grid")
  assert_eq(surf.rows, 3)
  assert_eq(surf.cols, 3)
  let mesh = surf.to_mesh()
  assert_eq(mesh.vertices.length(), 9)
  assert_eq(mesh.triangle_count(), 8)
  let scene = surf.to_scene()
  assert_eq(scene.nodes.length(), 1)
  assert_true(scene.materials.get("surface") is Some(_))
  let pass = surf.to_pass3d()
  assert_eq(pass.scene_tag, "moonplot/surface3d")
}

///|
test "PointCloud3D::from_ndarray builds moon3d Scene, Pass3D, and validates shape" {
  let pts = @moonvec.matrix([[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]])
  let cloud = @plot3d.PointCloud3D::from_ndarray(pts, title="Pts")
  let scene = cloud.to_scene()
  assert_eq(scene.nodes.length(), 2)
  assert_true(scene.materials.get("point") is Some(_))
  let frame = cloud.to_frame()
  assert_eq(frame.passes_3d.length(), 1)
  assert_eq(frame.passes_3d[0].scene_tag, "moonplot/pointcloud3d")

  let bad = @moonvec.matrix([[1.0, 2.0]])
  let err : Result[@plot3d.PointCloud3D, @moonvec.Refused] = Ok(
    @plot3d.PointCloud3D::from_ndarray(bad),
  ) catch {
    e => Err(e)
  }
  assert_true(err is Err(ShapeMismatch(_)))
}

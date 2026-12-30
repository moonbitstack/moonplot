// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "project_cloud_svg and project_surface_svg emit painter-sorted WAI-ARIA SVG" {
  let cloud = @plot3d.PointCloud3D::new(
    [0.0, 0.5, -0.5],
    [0.0, 0.5, -0.5],
    [0.0, 0.2, 0.8],
    title="Embed",
  )
  let c_svg = @plot3d.project_cloud_svg(cloud, width=320.0, height=240.0)
  assert_true(c_svg.contains("role=\"graphics-document\""))
  assert_true(c_svg.contains("<circle"))

  let surf = @plot3d.Surface3D::new(
    3,
    3,
    [0.0, 0.5, 1.0, 0.5, 1.0, 0.5, 1.0, 0.5, 0.0],
    title="Height",
  )
  let s_svg = @plot3d.project_surface_svg(surf, width=320.0, height=240.0)
  assert_true(s_svg.contains("role=\"graphics-document\""))
  assert_true(s_svg.contains("<polygon"))
}

///|
test "Surface3D::to_svg and PointCloud3D::to_svg escape XML titles" {
  let cloud = @plot3d.PointCloud3D::new(
    [0.0, 0.5],
    [0.0, 0.5],
    [0.0, 0.2],
    title="A & <B>",
  )
  let c_svg = cloud.to_svg(width=200.0, height=150.0)
  assert_true(c_svg.contains("A &amp; &lt;B&gt;"))

  let surf = @plot3d.Surface3D::new(2, 2, [0.0, 1.0, 1.0, 0.0], title="S \"1\"")
  let s_svg = surf.to_svg(width=200.0, height=150.0)
  assert_true(s_svg.contains("S &quot;1&quot;"))
}

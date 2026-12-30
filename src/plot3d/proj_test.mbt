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

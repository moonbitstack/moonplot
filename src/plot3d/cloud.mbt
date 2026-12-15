// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 3D point cloud specification rendered to `moon3d` scenes and `moonsurf.Pass3D`.
pub(all) struct PointCloud3D {
  title : String
  xs : Array[Double]
  ys : Array[Double]
  zs : Array[Double]
  theme : @spec.PlotTheme
  marker_radius : Float
}

///|
/// Create a `PointCloud3D` from parallel coordinate arrays.
pub fn PointCloud3D::new(
  xs : Array[Double],
  ys : Array[Double],
  zs : Array[Double],
  title~ : String = "Point Cloud 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
  marker_radius~ : Float = 0.04,
) -> PointCloud3D {
  { title, xs, ys, zs, theme, marker_radius, }
}

///|
/// Build a `PointCloud3D` from a 2-D `[N, 3]` `@moonvec.NDArray`.
pub fn PointCloud3D::from_ndarray(
  points : @moonvec.NDArray,
  title~ : String = "Point Cloud 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
  marker_radius~ : Float = 0.04,
) -> PointCloud3D raise @moonvec.Refused {
  if points.ndim() != 2 {
    raise @moonvec.Refused::Domain(
      message="PointCloud3D::from_ndarray expects 2-D [N, 3] array",
    )
  }
  let shape = points.shape()
  if shape[1] != 3 {
    raise @moonvec.Refused::ShapeMismatch(want=[shape[0], 3], got=shape)
  }
  let flat = points.to_doubles()
  let n = shape[0]
  let xs : Array[Double] = Array::makei(n, fn(i) { flat[i * 3] })
  let ys : Array[Double] = Array::makei(n, fn(i) { flat[i * 3 + 1] })
  let zs : Array[Double] = Array::makei(n, fn(i) { flat[i * 3 + 2] })
  PointCloud3D::new(xs, ys, zs, title~, theme~, marker_radius~)
}

///|
/// Build a `@scene.Scene` (`moon3d`) with one marker node per 3D point.
pub fn PointCloud3D::to_scene(
  self : PointCloud3D,
  material_name~ : String = "point",
) -> @scene.Scene {
  let scene = @scene.Scene::new()
  let albedo = self.theme.palette[0]
  scene.materials.register(
    material_name,
    @material.PbrMaterial::new(albedo~, metallic=0.05, roughness=0.5),
  )
  let count = [self.xs.length(), self.ys.length(), self.zs.length()].fold(
    init=self.xs.length(),
    fn(acc, v) { if v < acc { v } else { acc } },
  )
  let marker = @scene.Mesh::cube(size=self.marker_radius * 2.0)
  for i in 0..<count {
    let pos = @moonmath.Vec3::new(
      Float::from_double(self.xs[i]),
      Float::from_double(self.ys[i]),
      Float::from_double(self.zs[i]),
    )
    ignore(
      scene.add_node(
        "pt_\{i}",
        transform=@scene.Transform::from_translation(pos),
        mesh=Some(marker),
        material_name~,
      ),
    )
  }
  scene
}

///|
/// Export this point cloud as a `@surf.Pass3D` via `moon3d` scene projection.
pub fn PointCloud3D::to_pass3d(
  self : PointCloud3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  camera? : @camera.Camera,
) -> @surf.Pass3D {
  let box_w = if width > 48.0 { width - 48.0 } else { width }
  let box_h = if height > 48.0 { height - 48.0 } else { height }
  let box = @moonmath.Rect::new(
    @moonmath.Vec2::new(Float::from_double(24.0), Float::from_double(24.0)),
    @moonmath.Vec2::new(Float::from_double(box_w), Float::from_double(box_h)),
  )
  let aspect = Float::from_double(if box_h > 0.0 { box_w / box_h } else { 1.6 })
  let cam = camera.unwrap_or(
    @camera.Camera::new(
      position=@moonmath.Vec3::new(2.4, 1.8, 2.4),
      target=@moonmath.Vec3::new(0.0, 0.0, 0.0),
      aspect~,
    ),
  )
  self
  .to_scene()
  .to_pass3d(
    "pointcloud3d",
    box,
    cam,
    clear_color=self.theme.background,
    scene_tag="moonplot/pointcloud3d",
  )
}

///|
/// Render this point cloud to a `moonsurf.Frame` carrying its `Pass3D`.
pub fn PointCloud3D::to_frame(
  self : PointCloud3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @surf.Frame {
  let vp = @surf.Viewport::new(width, height)
  let pass = self.to_pass3d(width~, height~)
  @surf.Frame::new(
    vp,
    background=self.theme.background,
    title=self.title,
    draw=[],
    passes_3d=[pass],
  )
}

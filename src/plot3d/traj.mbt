// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 3D tubular trajectory rendered to `moon3d` scenes and `moonsurf.Pass3D`.
pub(all) struct Trajectory3D {
  title : String
  xs : Array[Double]
  ys : Array[Double]
  zs : Array[Double]
  radius : Double
  sides : Int32
  theme : @spec.PlotTheme
}

///|
/// Create a `Trajectory3D` from parallel `(xs, ys, zs)` path arrays.
pub fn Trajectory3D::new(
  xs : Array[Double],
  ys : Array[Double],
  zs : Array[Double],
  radius~ : Double = 0.03,
  sides~ : Int32 = 6,
  title~ : String = "Trajectory 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> Trajectory3D {
  { title, xs, ys, zs, radius, sides, theme, }
}

///|
/// Build a `Trajectory3D` from a 2-D `[N, 3]` `@moonvec.NDArray`.
pub fn Trajectory3D::from_ndarray(
  points : @moonvec.NDArray,
  radius~ : Double = 0.03,
  sides~ : Int32 = 6,
  title~ : String = "Trajectory 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> Trajectory3D raise @moonvec.Refused {
  if points.ndim() != 2 {
    raise @moonvec.Refused::Domain(
      message="Trajectory3D::from_ndarray expects 2-D [N, 3] array",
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
  Trajectory3D::new(xs, ys, zs, radius~, sides~, title~, theme~)
}

///|
/// Build the tubular `@scene.Mesh` for this trajectory.
pub fn Trajectory3D::to_mesh(self : Trajectory3D) -> @scene.Mesh {
  tube_mesh_along(self.xs, self.ys, self.zs, self.radius, self.sides)
}

///|
/// Build a `moon3d` `Scene` containing this trajectory tube.
pub fn Trajectory3D::to_scene(
  self : Trajectory3D,
  material_name~ : String = "trajectory",
) -> @scene.Scene {
  let scene = @scene.Scene::new()
  scene.materials.register(
    material_name,
    @material.PbrMaterial::new(
      albedo=self.theme.palette[2],
      metallic=0.15,
      roughness=0.35,
    ),
  )
  ignore(scene.add_node("trajectory", mesh=self.to_mesh(), material_name~))
  scene
}

///|
/// Export this trajectory as a `moonsurf.Pass3D`.
pub fn Trajectory3D::to_pass3d(
  self : Trajectory3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  camera? : @camera.Camera,
) -> @surf.Pass3D {
  let box_w = if width > 48.0 { width - 48.0 } else { width }
  let box_h = if height > 48.0 { height - 48.0 } else { height }
  let box = @moonmath.Rect::new(
    @moonmath.Vec2::new(24.0, 24.0),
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
    "trajectory3d",
    box,
    cam,
    clear_color=self.theme.background,
    scene_tag="moonplot/trajectory3d",
  )
}

///|
/// Render this trajectory to a `moonsurf.Frame`.
pub fn Trajectory3D::to_frame(
  self : Trajectory3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @surf.Frame {
  @surf.Frame::new(
    @surf.Viewport::new(width, height),
    background=self.theme.background,
    title=self.title,
    draw=[],
    passes_3d=[self.to_pass3d(width~, height~)],
  )
}

///|
/// Pure-software orthographic/perspective camera projection for GPU-free vector SVG output.
pub(all) struct CameraProj {
  /// Azimuth rotation angle around the vertical axis in radians.
  azimuth : Double
  /// Elevation tilt angle in radians.
  elevation : Double
  /// Perspective distance (use `0.0` for pure orthographic projection).
  perspective : Double
}

///|
/// Default isometric-like 3D vector projection camera.
pub fn CameraProj::default() -> CameraProj {
  { azimuth: 0.72, elevation: 0.48, perspective: 4.0, }
}

///|
/// Project a 3D point `(x, y, z)` to `(screen_x, screen_y, depth)` where larger depth is farther.
pub fn CameraProj::project(
  self : CameraProj,
  x : Double,
  y : Double,
  z : Double,
  cx : Double,
  cy : Double,
  scale : Double,
) -> (Double, Double, Double) {
  let ca = @math.cos(self.azimuth)
  let sa = @math.sin(self.azimuth)
  let ce = @math.cos(self.elevation)
  let se = @math.sin(self.elevation)
  let rx = x * ca - z * sa
  let rz = x * sa + z * ca
  let ry = y * ce - rz * se
  let depth = y * se + rz * ce
  let factor = if self.perspective > 0.0 {
    let d = self.perspective + depth
    if d > 0.25 {
      self.perspective / d
    } else {
      self.perspective / 0.25
    }
  } else {
    1.0
  }
  (cx + rx * scale * factor, cy - ry * scale * factor, depth)
}

///|
fn svg_escape(s : String) -> String {
  let out = StringBuilder()
  for ch in s {
    match ch {
      '&' => out.write_string("&amp;")
      '<' => out.write_string("&lt;")
      '>' => out.write_string("&gt;")
      '"' => out.write_string("&quot;")
      c => out.write_char(c)
    }
  }
  out.to_string()
}

///|
/// Project a `PointCloud3D` directly to standalone painter-sorted vector SVG with zero GPU dependency.
pub fn project_cloud_svg(
  cloud : PointCloud3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  proj~ : CameraProj = CameraProj::default(),
  point_radius~ : Double = 3.5,
) -> String {
  let n = [cloud.xs.length(), cloud.ys.length(), cloud.zs.length()].fold(
    init=cloud.xs.length(),
    fn(acc, v) { if v < acc { v } else { acc } },
  )
  let items : Array[(Double, Double, Double, @moonrgba.Color)] = Array(
    capacity=n,
  )
  let scale = (if width < height { width } else { height }) * 0.28
  let cx = width * 0.5
  let cy = height * 0.5
  let pal = @spec.ColorPalette::Viridis
  for i in 0..<n {
    let (sx, sy, depth) = proj.project(
      cloud.xs[i],
      cloud.ys[i],
      cloud.zs[i],
      cx,
      cy,
      scale,
    )
    let t = if n > 1 { i.to_double() / (n - 1).to_double() } else { 0.5 }
    items.push((depth, sx, sy, pal.sample(t)))
  }
  items.sort_by(fn(a, b) {
    if b.0 > a.0 {
      1
    } else if b.0 < a.0 {
      -1
    } else {
      0
    }
  })
  let bg = cloud.theme.background.encode(format=@moonrgba.Format::Hex)
  let esc_title = svg_escape(cloud.title)
  let buf = StringBuilder()
  buf.write_string(
    "<svg xmlns=\"http://www.w3.org/2000/svg\" role=\"graphics-document\" aria-label=\"\{esc_title}\" width=\"\{width}\" height=\"\{height}\" viewBox=\"0 0 \{width} \{height}\">",
  )
  buf.write_string("<title>\{esc_title}</title>")
  buf.write_string("<rect width=\"100%\" height=\"100%\" fill=\"\{bg}\"/>")
  for it in items {
    let col = it.3.encode(format=@moonrgba.Format::Hex)
    buf.write_string(
      "<circle cx=\"\{it.1}\" cy=\"\{it.2}\" r=\"\{point_radius}\" fill=\"\{col}\"/>",
    )
  }
  buf.write_string("</svg>")
  buf.to_string()
}

///|
/// Project a `Surface3D` heightfield directly to painter-sorted vector SVG quads with zero GPU dependency.
pub fn project_surface_svg(
  surf : Surface3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  proj~ : CameraProj = CameraProj::default(),
  palette~ : @spec.ColorPalette = @spec.ColorPalette::Viridis,
) -> String {
  let rows = surf.rows
  let cols = surf.cols
  let bg = surf.theme.background.encode(format=@moonrgba.Format::Hex)
  let esc_title = svg_escape(surf.title)
  let buf = StringBuilder()
  buf.write_string(
    "<svg xmlns=\"http://www.w3.org/2000/svg\" role=\"graphics-document\" aria-label=\"\{esc_title}\" width=\"\{width}\" height=\"\{height}\" viewBox=\"0 0 \{width} \{height}\">",
  )
  buf.write_string("<title>\{esc_title}</title>")
  buf.write_string("<rect width=\"100%\" height=\"100%\" fill=\"\{bg}\"/>")
  if rows >= 2 && cols >= 2 && surf.heights.length() >= rows * cols {
    let mut h_lo = surf.heights[0]
    let mut h_hi = surf.heights[0]
    for h in surf.heights {
      if h < h_lo {
        h_lo = h
      }
      if h > h_hi {
        h_hi = h
      }
    }
    let h_span = if h_hi > h_lo { h_hi - h_lo } else { 1.0 }
    let scale = (if width < height { width } else { height }) * 0.34
    let cx = width * 0.5
    let cy = height * 0.54
    let quads : Array[(Double, String, String)] = []
    let pt = fn(r : Int32, c : Int32) -> (Double, Double, Double) {
      let x = c.to_double() / (cols - 1).to_double() * 2.0 - 1.0
      let z = r.to_double() / (rows - 1).to_double() * 2.0 - 1.0
      let y = (surf.heights[r * cols + c] - h_lo) / h_span * 1.1 - 0.55
      proj.project(x, y, z, cx, cy, scale)
    }
    for r in 0..<(rows - 1) {
      for c in 0..<(cols - 1) {
        let p00 = pt(r, c)
        let p10 = pt(r, c + 1)
        let p11 = pt(r + 1, c + 1)
        let p01 = pt(r + 1, c)
        let avg_d = (p00.2 + p10.2 + p11.2 + p01.2) * 0.25
        let avg_h = (
            surf.heights[r * cols + c] +
            surf.heights[r * cols + c + 1] +
            surf.heights[(r + 1) * cols + c + 1] +
            surf.heights[(r + 1) * cols + c]
          ) *
          0.25
        let t = (avg_h - h_lo) / h_span
        let fill = palette.sample(t).encode(format=@moonrgba.Format::Hex)
        let pts = "\{p00.0},\{p00.1} \{p10.0},\{p10.1} \{p11.0},\{p11.1} \{p01.0},\{p01.1}"
        quads.push((avg_d, pts, fill))
      }
    }
    quads.sort_by(fn(a, b) {
      if b.0 > a.0 {
        1
      } else if b.0 < a.0 {
        -1
      } else {
        0
      }
    })
    let stroke = surf.theme.grid.encode(format=@moonrgba.Format::Hex)
    for q in quads {
      buf.write_string(
        "<polygon points=\"\{q.1}\" fill=\"\{q.2}\" stroke=\"\{stroke}\" stroke-width=\"0.6\"/>",
      )
    }
  }
  buf.write_string("</svg>")
  buf.to_string()
}

///|
/// Convenience method to project a `PointCloud3D` directly to vector SVG.
pub fn PointCloud3D::to_svg(
  self : PointCloud3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  proj~ : CameraProj = CameraProj::default(),
  point_radius~ : Double = 3.5,
) -> String {
  project_cloud_svg(self, width~, height~, proj~, point_radius~)
}

///|
/// Convenience method to project a `Surface3D` directly to vector SVG.
pub fn Surface3D::to_svg(
  self : Surface3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  proj~ : CameraProj = CameraProj::default(),
  palette~ : @spec.ColorPalette = @spec.ColorPalette::Viridis,
) -> String {
  project_surface_svg(self, width~, height~, proj~, palette~)
}

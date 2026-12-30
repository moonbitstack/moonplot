// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Build a tubular triangle mesh along a 3D polyline.
fn tube_mesh_along(
  xs : Array[Double],
  ys : Array[Double],
  zs : Array[Double],
  radius : Double,
  sides : Int32,
) -> @scene.Mesh {
  let n = [xs.length(), ys.length(), zs.length()].fold(init=xs.length(), fn(
    acc,
    v,
  ) {
    if v < acc {
      v
    } else {
      acc
    }
  })
  let k = if sides < 3 { 3 } else { sides }
  if n < 2 {
    return @scene.Mesh::new([], [])
  }
  let vertices : Array[@scene.Vertex3D] = []
  let indices : Array[UInt16] = []
  for i in 0..<n {
    let prev = if i > 0 { i - 1 } else { i }
    let next = if i + 1 < n { i + 1 } else { i }
    let tx = xs[next] - xs[prev]
    let ty = ys[next] - ys[prev]
    let tz = zs[next] - zs[prev]
    let tlen = (tx * tx + ty * ty + tz * tz).sqrt()
    let (dx, dy, dz) = if tlen > 1.0e-12 {
      (tx / tlen, ty / tlen, tz / tlen)
    } else {
      (0.0, 1.0, 0.0)
    }
    let (rx, ry, rz) = if dx.abs() < 0.9 {
      (1.0, 0.0, 0.0)
    } else {
      (0.0, 1.0, 0.0)
    }
    let ux0 = dy * rz - dz * ry
    let uy0 = dz * rx - dx * rz
    let uz0 = dx * ry - dy * rx
    let ulen = (ux0 * ux0 + uy0 * uy0 + uz0 * uz0).sqrt()
    let (ux, uy, uz) = if ulen > 1.0e-12 {
      (ux0 / ulen, uy0 / ulen, uz0 / ulen)
    } else {
      (1.0, 0.0, 0.0)
    }
    let vx = dy * uz - dz * uy
    let vy = dz * ux - dx * uz
    let vz = dx * uy - dy * ux
    for s in 0..<k {
      let ang = 2.0 * @math.PI * s.to_double() / k.to_double()
      let ca = @math.cos(ang)
      let sa = @math.sin(ang)
      let nx = ux * ca + vx * sa
      let ny = uy * ca + vy * sa
      let nz = uz * ca + vz * sa
      vertices.push(
        @scene.Vertex3D::new(
          @moonmath.Vec3::new(
            Float::from_double(xs[i] + radius * nx),
            Float::from_double(ys[i] + radius * ny),
            Float::from_double(zs[i] + radius * nz),
          ),
          @moonmath.Vec3::new(
            Float::from_double(nx),
            Float::from_double(ny),
            Float::from_double(nz),
          ),
          @moonmath.Vec2::new(
            Float::from_double(i.to_double() / (n - 1).to_double()),
            Float::from_double(s.to_double() / k.to_double()),
          ),
        ),
      )
    }
  }
  for i in 0..<(n - 1) {
    for s in 0..<k {
      let s_next = (s + 1) % k
      let a = (i * k + s).to_uint16()
      let b = (i * k + s_next).to_uint16()
      let c = ((i + 1) * k + s_next).to_uint16()
      let d = ((i + 1) * k + s).to_uint16()
      indices.push(a)
      indices.push(b)
      indices.push(c)
      indices.push(a)
      indices.push(c)
      indices.push(d)
    }
  }
  @scene.Mesh::new(vertices, indices)
}

///|
/// 3D discrete vector field supporting inverse-distance sampling and RK4 streamline tracing.
pub(all) struct VectorField3D {
  title : String
  xs : Array[Double]
  ys : Array[Double]
  zs : Array[Double]
  u : Array[Double]
  v : Array[Double]
  w : Array[Double]
  theme : @spec.PlotTheme
}

///|
/// Create a `VectorField3D` from parallel sample positions `(xs, ys, zs)` and vectors `(u, v, w)`.
pub fn VectorField3D::new(
  xs : Array[Double],
  ys : Array[Double],
  zs : Array[Double],
  u : Array[Double],
  v : Array[Double],
  w : Array[Double],
  title~ : String = "Vector Field 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> VectorField3D {
  { title, xs, ys, zs, u, v, w, theme, }
}

///|
/// Sample the field velocity at `(x, y, z)` using inverse-distance weighting.
pub fn VectorField3D::sample(
  self : VectorField3D,
  x : Double,
  y : Double,
  z : Double,
) -> (Double, Double, Double) {
  let n = [
    self.xs.length(),
    self.ys.length(),
    self.zs.length(),
    self.u.length(),
    self.v.length(),
    self.w.length(),
  ].fold(init=self.xs.length(), fn(acc, val) {
    if val < acc {
      val
    } else {
      acc
    }
  })
  if n == 0 {
    return (0.0, 0.0, 0.0)
  }
  let mut sw = 0.0
  let mut su = 0.0
  let mut sv = 0.0
  let mut swc = 0.0
  for i in 0..<n {
    let dx = x - self.xs[i]
    let dy = y - self.ys[i]
    let dz = z - self.zs[i]
    let d2 = dx * dx + dy * dy + dz * dz
    if d2 < 1.0e-18 {
      return (self.u[i], self.v[i], self.w[i])
    }
    let wt = 1.0 / (d2 * d2.sqrt() + 1.0e-12)
    sw = sw + wt
    su = su + wt * self.u[i]
    sv = sv + wt * self.v[i]
    swc = swc + wt * self.w[i]
  }
  (su / sw, sv / sw, swc / sw)
}

///|
/// Integrate a 3D streamline using 4th-order Runge-Kutta (`RK4`) against a continuous or sampled field.
pub fn trace_streamline_rk4(
  vel : (Double, Double, Double) -> (Double, Double, Double),
  start : (Double, Double, Double),
  step_size~ : Double = 0.05,
  steps~ : Int32 = 64,
) -> Array[(Double, Double, Double)] {
  let out : Array[(Double, Double, Double)] = [start]
  let mut x = start.0
  let mut y = start.1
  let mut z = start.2
  let h = step_size
  for _ in 0..<steps {
    let k1 = vel(x, y, z)
    let k2 = vel(x + 0.5 * h * k1.0, y + 0.5 * h * k1.1, z + 0.5 * h * k1.2)
    let k3 = vel(x + 0.5 * h * k2.0, y + 0.5 * h * k2.1, z + 0.5 * h * k2.2)
    let k4 = vel(x + h * k3.0, y + h * k3.1, z + h * k3.2)
    x = x + h / 6.0 * (k1.0 + 2.0 * k2.0 + 2.0 * k3.0 + k4.0)
    y = y + h / 6.0 * (k1.1 + 2.0 * k2.1 + 2.0 * k3.1 + k4.1)
    z = z + h / 6.0 * (k1.2 + 2.0 * k2.2 + 2.0 * k3.2 + k4.2)
    out.push((x, y, z))
  }
  out
}

///|
/// Integrate a streamline starting at `start` using RK4 over this discrete vector field.
pub fn VectorField3D::trace_streamline(
  self : VectorField3D,
  start : (Double, Double, Double),
  step_size~ : Double = 0.05,
  steps~ : Int32 = 40,
) -> Array[(Double, Double, Double)] {
  trace_streamline_rk4(
    fn(x, y, z) { self.sample(x, y, z) },
    start,
    step_size~,
    steps~,
  )
}

///|
/// Convert vector field arrows into a `moon3d` `Scene`.
pub fn VectorField3D::to_scene(
  self : VectorField3D,
  scale~ : Double = 0.25,
  radius~ : Double = 0.015,
) -> @scene.Scene {
  let scene = @scene.Scene::new()
  scene.materials.register(
    "vector",
    @material.PbrMaterial::new(
      albedo=self.theme.palette[1],
      metallic=0.1,
      roughness=0.4,
    ),
  )
  let n = [
    self.xs.length(),
    self.ys.length(),
    self.zs.length(),
    self.u.length(),
    self.v.length(),
    self.w.length(),
  ].fold(init=self.xs.length(), fn(acc, val) {
    if val < acc {
      val
    } else {
      acc
    }
  })
  for i in 0..<n {
    let mesh = tube_mesh_along(
      [self.xs[i], self.xs[i] + self.u[i] * scale],
      [self.ys[i], self.ys[i] + self.v[i] * scale],
      [self.zs[i], self.zs[i] + self.w[i] * scale],
      radius,
      4,
    )
    ignore(scene.add_node("vec_\{i}", mesh~, material_name="vector"))
  }
  scene
}

///|
/// Export this vector field as a `moonsurf.Pass3D`.
pub fn VectorField3D::to_pass3d(
  self : VectorField3D,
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
    "vectorfield3d",
    box,
    cam,
    clear_color=self.theme.background,
    scene_tag="moonplot/vectorfield3d",
  )
}

///|
/// Render this vector field to a `moonsurf.Frame`.
pub fn VectorField3D::to_frame(
  self : VectorField3D,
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

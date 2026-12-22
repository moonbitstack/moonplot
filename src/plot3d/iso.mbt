// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 3D scalar volume isosurface extracted via crack-free Marching Tetrahedra
/// with collinear parabolic edge interpolation.
pub(all) struct Isosurface3D {
  title : String
  nx : Int32
  ny : Int32
  nz : Int32
  values : Array[Double]
  level : Double
  x_min : Double
  x_max : Double
  y_min : Double
  y_max : Double
  z_min : Double
  z_max : Double
  theme : @spec.PlotTheme
}

///|
/// Create an `Isosurface3D` specification over a regular `[nx, ny, nz]` grid.
pub fn Isosurface3D::new(
  nx : Int32,
  ny : Int32,
  nz : Int32,
  values : Array[Double],
  level~ : Double = 0.0,
  x_min~ : Double = -1.0,
  x_max~ : Double = 1.0,
  y_min~ : Double = -1.0,
  y_max~ : Double = 1.0,
  z_min~ : Double = -1.0,
  z_max~ : Double = 1.0,
  title~ : String = "Isosurface 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> Isosurface3D {
  {
    title,
    nx,
    ny,
    nz,
    values,
    level,
    x_min,
    x_max,
    y_min,
    y_max,
    z_min,
    z_max,
    theme,
  }
}

///|
/// Create an `Isosurface3D` from a 3-D `[nx, ny, nz]` `@moonvec.NDArray`.
pub fn Isosurface3D::from_ndarray(
  volume : @moonvec.NDArray,
  level~ : Double = 0.0,
  x_min~ : Double = -1.0,
  x_max~ : Double = 1.0,
  y_min~ : Double = -1.0,
  y_max~ : Double = 1.0,
  z_min~ : Double = -1.0,
  z_max~ : Double = 1.0,
  title~ : String = "Isosurface 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> Isosurface3D raise @moonvec.Refused {
  if volume.ndim() != 3 {
    raise @moonvec.Refused::Domain(
      message="Isosurface3D::from_ndarray expects 3-D [nx, ny, nz] array",
    )
  }
  let shape = volume.shape()
  Isosurface3D::new(
    shape[0],
    shape[1],
    shape[2],
    volume.to_doubles(),
    level~,
    x_min~,
    x_max~,
    y_min~,
    y_max~,
    z_min~,
    z_max~,
    title~,
    theme~,
  )
}

///|
fn Isosurface3D::at(
  self : Isosurface3D,
  i : Int32,
  j : Int32,
  k : Int32,
) -> Double {
  let idx = (i * self.ny + j) * self.nz + k
  if idx >= 0 && idx < self.values.length() {
    self.values[idx]
  } else {
    0.0
  }
}

///|
fn Isosurface3D::pos(
  self : Isosurface3D,
  i : Int32,
  j : Int32,
  k : Int32,
) -> (Double, Double, Double) {
  let fx = if self.nx > 1 {
    i.to_double() / (self.nx - 1).to_double()
  } else {
    0.0
  }
  let fy = if self.ny > 1 {
    j.to_double() / (self.ny - 1).to_double()
  } else {
    0.0
  }
  let fz = if self.nz > 1 {
    k.to_double() / (self.nz - 1).to_double()
  } else {
    0.0
  }
  (
    self.x_min + fx * (self.x_max - self.x_min),
    self.y_min + fy * (self.y_max - self.y_min),
    self.z_min + fz * (self.z_max - self.z_min),
  )
}

///|
fn solve_edge_t(
  v0 : Double,
  v1 : Double,
  level : Double,
  v2_opt : (Double, Double)?,
) -> Double {
  let lin = if (v1 - v0).abs() > 1.0e-15 {
    (level - v0) / (v1 - v0)
  } else {
    0.5
  }
  let fallback = if lin < 0.0 { 0.0 } else if lin > 1.0 { 1.0 } else { lin }
  match v2_opt {
    None => fallback
    Some((s, v2)) => {
      let denom = s * (s - 1.0)
      if denom.abs() < 1.0e-12 {
        return fallback
      }
      let a = (v2 - v0 - s * (v1 - v0)) / denom
      let b = v1 - v0 - a
      let c = v0 - level
      if a.abs() < 1.0e-12 {
        return fallback
      }
      let disc = b * b - 4.0 * a * c
      if disc < 0.0 {
        return fallback
      }
      let sd = disc.sqrt()
      let r1 = (-b - sd) / (2.0 * a)
      let r2 = (-b + sd) / (2.0 * a)
      let ok1 = r1 >= -1.0e-7 && r1 <= 1.0 + 1.0e-7
      let ok2 = r2 >= -1.0e-7 && r2 <= 1.0 + 1.0e-7
      let picked = if ok1 && ok2 {
        if (r1 - fallback).abs() <= (r2 - fallback).abs() {
          r1
        } else {
          r2
        }
      } else if ok1 {
        r1
      } else if ok2 {
        r2
      } else {
        fallback
      }
      if picked < 0.0 {
        0.0
      } else if picked > 1.0 {
        1.0
      } else {
        picked
      }
    }
  }
}

///|
fn Isosurface3D::edge_vertex(
  self : Isosurface3D,
  a : (Int32, Int32, Int32),
  b : (Int32, Int32, Int32),
) -> (Double, Double, Double) {
  let v0 = self.at(a.0, a.1, a.2)
  let v1 = self.at(b.0, b.1, b.2)
  let di = b.0 - a.0
  let dj = b.1 - a.1
  let dk = b.2 - a.2
  let i2 = a.0 - di
  let j2 = a.1 - dj
  let k2 = a.2 - dk
  let i3 = b.0 + di
  let j3 = b.1 + dj
  let k3 = b.2 + dk
  let v2_opt : (Double, Double)? = if i2 >= 0 &&
    i2 < self.nx &&
    j2 >= 0 &&
    j2 < self.ny &&
    k2 >= 0 &&
    k2 < self.nz {
    Some((-1.0, self.at(i2, j2, k2)))
  } else if i3 >= 0 &&
    i3 < self.nx &&
    j3 >= 0 &&
    j3 < self.ny &&
    k3 >= 0 &&
    k3 < self.nz {
    Some((2.0, self.at(i3, j3, k3)))
  } else {
    None
  }
  let t = solve_edge_t(v0, v1, self.level, v2_opt)
  let p0 = self.pos(a.0, a.1, a.2)
  let p1 = self.pos(b.0, b.1, b.2)
  (p0.0 + t * (p1.0 - p0.0), p0.1 + t * (p1.1 - p0.1), p0.2 + t * (p1.2 - p0.2))
}

///|
/// Extract a triangle mesh using 6-tetrahedra decomposition per voxel cube.
pub fn Isosurface3D::to_mesh(self : Isosurface3D) -> @scene.Mesh {
  if self.nx < 2 || self.ny < 2 || self.nz < 2 {
    return @scene.Mesh::new([], [])
  }
  let vertices : Array[@scene.Vertex3D] = []
  let indices : Array[UInt16] = []
  let push_tri = fn(
    p0 : (Double, Double, Double),
    p1 : (Double, Double, Double),
    p2 : (Double, Double, Double),
  ) {
    let base = vertices.length()
    if base + 3 > 65535 {
      return
    }
    let ux = p1.0 - p0.0
    let uy = p1.1 - p0.1
    let uz = p1.2 - p0.2
    let vx = p2.0 - p0.0
    let vy = p2.1 - p0.1
    let vz = p2.2 - p0.2
    let n = @moonmath.Vec3::new(
      Float::from_double(uy * vz - uz * vy),
      Float::from_double(uz * vx - ux * vz),
      Float::from_double(ux * vy - uy * vx),
    ).normalize()
    for p in [p0, p1, p2] {
      vertices.push(
        @scene.Vertex3D::new(
          @moonmath.Vec3::new(
            Float::from_double(p.0),
            Float::from_double(p.1),
            Float::from_double(p.2),
          ),
          n,
          @moonmath.Vec2::new(0.0, 0.0),
        ),
      )
    }
    indices.push(base.to_uint16())
    indices.push((base + 1).to_uint16())
    indices.push((base + 2).to_uint16())
  }
  let emit_tet = fn(
    t0 : (Int32, Int32, Int32),
    t1 : (Int32, Int32, Int32),
    t2 : (Int32, Int32, Int32),
    t3 : (Int32, Int32, Int32),
  ) {
    let pts = [t0, t1, t2, t3]
    let ins : Array[(Int32, Int32, Int32)] = []
    let outs : Array[(Int32, Int32, Int32)] = []
    for p in pts {
      if self.at(p.0, p.1, p.2) < self.level {
        ins.push(p)
      } else {
        outs.push(p)
      }
    }
    match ins.length() {
      1 => {
        let a = self.edge_vertex(ins[0], outs[0])
        let b = self.edge_vertex(ins[0], outs[1])
        let c = self.edge_vertex(ins[0], outs[2])
        push_tri(a, b, c)
      }
      3 => {
        let a = self.edge_vertex(outs[0], ins[0])
        let b = self.edge_vertex(outs[0], ins[1])
        let c = self.edge_vertex(outs[0], ins[2])
        push_tri(a, c, b)
      }
      2 => {
        let a = self.edge_vertex(ins[0], outs[0])
        let b = self.edge_vertex(ins[0], outs[1])
        let c = self.edge_vertex(ins[1], outs[0])
        let d = self.edge_vertex(ins[1], outs[1])
        push_tri(a, b, c)
        push_tri(b, d, c)
      }
      _ => ()
    }
  }
  for i in 0..<(self.nx - 1) {
    for j in 0..<(self.ny - 1) {
      for k in 0..<(self.nz - 1) {
        let c000 = (i, j, k)
        let c100 = (i + 1, j, k)
        let c010 = (i, j + 1, k)
        let c110 = (i + 1, j + 1, k)
        let c001 = (i, j, k + 1)
        let c101 = (i + 1, j, k + 1)
        let c011 = (i, j + 1, k + 1)
        let c111 = (i + 1, j + 1, k + 1)
        emit_tet(c000, c100, c110, c111)
        emit_tet(c000, c110, c010, c111)
        emit_tet(c000, c010, c011, c111)
        emit_tet(c000, c011, c001, c111)
        emit_tet(c000, c001, c101, c111)
        emit_tet(c000, c101, c100, c111)
      }
    }
  }
  @scene.Mesh::new(vertices, indices)
}

///|
/// Build a `moon3d` `Scene` containing this isosurface mesh.
pub fn Isosurface3D::to_scene(
  self : Isosurface3D,
  material_name~ : String = "iso",
) -> @scene.Scene {
  let scene = @scene.Scene::new()
  scene.materials.register(
    material_name,
    @material.PbrMaterial::new(
      albedo=self.theme.palette[0],
      metallic=0.1,
      roughness=0.38,
    ),
  )
  ignore(scene.add_node("isosurface", mesh=self.to_mesh(), material_name~))
  scene
}

///|
/// Export this isosurface as a `moonsurf.Pass3D`.
pub fn Isosurface3D::to_pass3d(
  self : Isosurface3D,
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
    "isosurface3d",
    box,
    cam,
    clear_color=self.theme.background,
    scene_tag="moonplot/isosurface3d",
  )
}

///|
/// Render this isosurface into a `moonsurf.Frame`.
pub fn Isosurface3D::to_frame(
  self : Isosurface3D,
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
    // u = d x r
    let ux0 = dy * rz - dz * ry
    let uy0 = dz * rx - dx * rz
    let uz0 = dx * ry - dy * rx
    let ulen = (ux0 * ux0 + uy0 * uy0 + uz0 * uz0).sqrt()
    let (ux, uy, uz) = if ulen > 1.0e-12 {
      (ux0 / ulen, uy0 / ulen, uz0 / ulen)
    } else {
      (1.0, 0.0, 0.0)
    }
    // v = d x u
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

///|
/// Bind `@moonvec.NDArray` into 2D plots (`from_ndarray`, `geom_hist_ndarray`) and
/// 3D scenes (`Surface3D`, `PointCloud3D`).
///
///     moon run src/examples/02-ndarray-and-3d --target native
fn main raise {
  let x = @moonvec.array([1.0, 2.0, 3.0, 4.0])
  let y = @moonvec.array([1.0, 4.0, 9.0, 16.0])
  let p = @grammar.Plot::new()
    .from_ndarray(y, x~, kind=@spec.GeomKind::Scatter, name="quad")
    .geom_hist_ndarray(y, bins=3, name="dist")
  let svg = @moonplot.svg(p, width=480.0, height=240.0)

  let grid = @moonvec.matrix([[0.0, 0.5, 1.0], [0.4, 0.9, 0.6], [0.1, 0.3, 0.2]])
  let surf = @plot3d.Surface3D::from_ndarray(grid, title="ND Surface")
  let mesh = surf.to_mesh()
  let scene = surf.to_scene()
  let pass = surf.to_pass3d()

  let pts = @moonvec.matrix([[0.0, 0.0, 0.0], [1.0, 2.0, 3.0], [2.0, 1.0, 0.5]])
  let cloud = @plot3d.PointCloud3D::from_ndarray(pts, title="ND Cloud")
  let cloud_scene = cloud.to_scene()
  println(
    "svg=\{svg.length()} mesh_tris=\{mesh.triangle_count()} surf_nodes=\{scene.nodes.length()} tag=\{pass.scene_tag} cloud_nodes=\{cloud_scene.nodes.length()}",
  )
}

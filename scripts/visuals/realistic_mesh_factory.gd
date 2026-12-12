class_name RealisticMeshFactory
extends RefCounted
## Procedural SurfaceTool mesh builders for anatomical character parts, flowing cloth, curved ruins, and organic nature.

static var _mesh_cache: Dictionary = {}


## Builds a smooth lofted mesh from vertical profile rings: each dict has {y, rx, rz, ox, oz}.
static func create_lofted_mesh(
	profile: Array[Dictionary],
	radial_segments: int = 16,
	material: Material = null,
	cap_bottom: bool = true,
	cap_top: bool = true
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_count := profile.size()
	if ring_count < 2:
		return ArrayMesh.new()

	var rings: Array[Array] = []
	for r_idx in ring_count:
		var ring_def := profile[r_idx]
		var y := float(ring_def.get("y", 0.0))
		var rx := maxf(float(ring_def.get("rx", 0.1)), 0.001)
		var rz := maxf(float(ring_def.get("rz", rx)), 0.001)
		var ox := float(ring_def.get("ox", 0.0))
		var oz := float(ring_def.get("oz", 0.0))
		var verts: Array[Vector3] = []
		for s in radial_segments:
			var ang := (float(s) / float(radial_segments)) * TAU
			var vx := ox + cos(ang) * rx
			var vz := oz + sin(ang) * rz
			verts.append(Vector3(vx, y, vz))
		rings.append(verts)

	for r_idx in range(ring_count - 1):
		var v_top_uv := float(r_idx + 1) / float(ring_count - 1)
		var v_bot_uv := float(r_idx) / float(ring_count - 1)
		var r0: Array = rings[r_idx]
		var r1: Array = rings[r_idx + 1]
		for s in radial_segments:
			var s_next := (s + 1) % radial_segments
			var u0 := float(s) / float(radial_segments)
			var u1 := float(s + 1) / float(radial_segments)
			var p00: Vector3 = r0[s]
			var p10: Vector3 = r0[s_next]
			var p01: Vector3 = r1[s]
			var p11: Vector3 = r1[s_next]

			st.set_uv(Vector2(u0, v_bot_uv))
			st.add_vertex(p00)
			st.set_uv(Vector2(u0, v_top_uv))
			st.add_vertex(p01)
			st.set_uv(Vector2(u1, v_top_uv))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v_bot_uv))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v_top_uv))
			st.add_vertex(p11)
			st.set_uv(Vector2(u1, v_bot_uv))
			st.add_vertex(p10)

	if cap_bottom:
		var bot_def := profile[0]
		var center_b := Vector3(float(bot_def.get("ox", 0.0)), float(bot_def.get("y", 0.0)), float(bot_def.get("oz", 0.0)))
		var rb: Array = rings[0]
		for s in radial_segments:
			var s_next := (s + 1) % radial_segments
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(center_b)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(rb[s])
			st.set_uv(Vector2(1.0, 0.0))
			st.add_vertex(rb[s_next])

	if cap_top:
		var top_def := profile[ring_count - 1]
		var center_t := Vector3(float(top_def.get("ox", 0.0)), float(top_def.get("y", 0.0)), float(top_def.get("oz", 0.0)))
		var rt: Array = rings[ring_count - 1]
		for s in radial_segments:
			var s_next := (s + 1) % radial_segments
			st.set_uv(Vector2(0.5, 0.5))
			st.add_vertex(center_t)
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(rt[s_next])
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(rt[s])

	st.index()
	st.generate_normals()
	var mesh := st.commit()
	if material != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	return mesh


## Builds a draped, curved, folded cloth sheet (for capes, cloaks, and scarves).
static func create_draped_cloak_mesh(
	top_width: float,
	bottom_width: float,
	height: float,
	curve_arc: float,
	fold_amp: float,
	cols: int = 12,
	rows: int = 10,
	material: Material = null,
	flare_back: float = 0.14
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid: Array[Array] = []
	for r in range(rows + 1):
		var v := float(r) / float(rows) # 0 at top, 1 at bottom
		var y := -v * height
		var w := lerpf(top_width, bottom_width, pow(v, 0.85))
		var arc := lerpf(curve_arc, curve_arc * 0.55, v)
		var back_z := pow(v, 1.2) * flare_back
		var row_verts: Array[Vector3] = []
		for c in range(cols + 1):
			var u := (float(c) / float(cols)) * 2.0 - 1.0 # -1..1
			var x := u * (w * 0.5)
			var wrap_z := (1.0 - u * u) * arc
			var fold := sin(u * PI * 3.5) * fold_amp * (0.35 + 0.65 * v)
			var edge_tatter := -absf(sin(u * PI * 2.5)) * 0.045 * pow(v, 3.0)
			row_verts.append(Vector3(x, y + edge_tatter, wrap_z + back_z + fold))
		grid.append(row_verts)

	for r in rows:
		for c in cols:
			var p00: Vector3 = grid[r][c]
			var p10: Vector3 = grid[r][c + 1]
			var p01: Vector3 = grid[r + 1][c]
			var p11: Vector3 = grid[r + 1][c + 1]
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			var v0 := float(r) / float(rows)
			var v1 := float(r + 1) / float(rows)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	st.index()
	st.generate_normals()
	var mesh := st.commit()
	if material != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	return mesh


## Builds a sweeping curved ancient stone monolith arch rib (matching Image 1's curved ruin walls).
static func get_curved_monolith_mesh(key: String, height: float, curve_out: float, base_width: float, depth: float, material: Material) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs := 10
	var corners_per_ring: Array[Array] = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var y := t * height
		# Sweeping concave curve outward and upward like ancient temple monolith ribs
		var x_shift := pow(t, 1.55) * curve_out
		var w := lerpf(base_width, base_width * 0.48, t)
		var d := lerpf(depth, depth * 0.62, t)
		var hw := w * 0.5
		var hd := d * 0.5
		var ring: Array[Vector3] = [
			Vector3(x_shift - hw, y, -hd),
			Vector3(x_shift + hw, y, -hd),
			Vector3(x_shift + hw, y, hd),
			Vector3(x_shift - hw, y, hd),
		]
		corners_per_ring.append(ring)

	for i in segs:
		var r0: Array = corners_per_ring[i]
		var r1: Array = corners_per_ring[i + 1]
		for side in 4:
			var next_s := (side + 1) % 4
			var a: Vector3 = r0[side]
			var b: Vector3 = r0[next_s]
			var c: Vector3 = r1[next_s]
			var d: Vector3 = r1[side]
			st.set_uv(Vector2(0, float(i) / segs))
			st.add_vertex(a)
			st.set_uv(Vector2(1, float(i + 1) / segs))
			st.add_vertex(c)
			st.set_uv(Vector2(1, float(i) / segs))
			st.add_vertex(b)

			st.set_uv(Vector2(0, float(i) / segs))
			st.add_vertex(a)
			st.set_uv(Vector2(0, float(i + 1) / segs))
			st.add_vertex(d)
			st.set_uv(Vector2(1, float(i + 1) / segs))
			st.add_vertex(c)

	# Cap top
	var top_r: Array = corners_per_ring[segs]
	st.set_uv(Vector2(0, 0)); st.add_vertex(top_r[0])
	st.set_uv(Vector2(1, 1)); st.add_vertex(top_r[2])
	st.set_uv(Vector2(1, 0)); st.add_vertex(top_r[1])
	st.set_uv(Vector2(0, 0)); st.add_vertex(top_r[0])
	st.set_uv(Vector2(0, 1)); st.add_vertex(top_r[3])
	st.set_uv(Vector2(1, 1)); st.add_vertex(top_r[2])

	st.generate_normals()
	var mesh := st.commit()
	if material != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	_mesh_cache[key] = mesh
	return mesh


## Builds a craggy noise-displaced boulder mesh (flat-ish crags instead of smooth cartoon spheres).
static func get_craggy_boulder_mesh(key: String, radius: float, material: Material, seed_val: int = 42, squash_y: float = 0.78) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 1.45
	noise.fractal_octaves = 3

	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0 * squash_y
	sphere.radial_segments = 14
	sphere.rings = 8

	var mdt := MeshDataTool.new()
	var arr := ArrayMesh.new()
	arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sphere.get_mesh_arrays())
	mdt.create_from_surface(arr, 0)
	for v_idx in mdt.get_vertex_count():
		var v := mdt.get_vertex(v_idx)
		var n := noise.get_noise_3dv(v * 1.3)
		var disp := 1.0 + n * 0.28
		v *= disp
		if v.y < -radius * 0.45:
			v.y = lerpf(v.y, -radius * 0.45, 0.55)
		mdt.set_vertex(v_idx, v)
	arr.clear_surfaces()
	mdt.commit_to_surface(arr)

	var st := SurfaceTool.new()
	st.create_from(arr, 0)
	st.generate_normals()
	var out_mesh := st.commit()
	if material != null and out_mesh.get_surface_count() > 0:
		out_mesh.surface_set_material(0, material)
	_mesh_cache[key] = out_mesh
	return out_mesh


## Builds a gnarled tree trunk with flared root buttresses and slight natural curvature.
static func get_gnarled_trunk_mesh(key: String, height: float, base_r: float, top_r: float, material: Material, bend_x: float = 0.18) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var rings := 7
	var segs := 10
	var ring_verts: Array[Array] = []
	for r in range(rings + 1):
		var t := float(r) / float(rings)
		var y := t * height
		var radius := lerpf(base_r, top_r, pow(t, 0.65))
		if t < 0.22:
			radius *= 1.0 + (1.0 - t / 0.22) * 0.55
		var ox := sin(t * PI * 0.85) * bend_x
		var oz := cos(t * PI * 0.7) * (bend_x * 0.45)
		var row: Array[Vector3] = []
		for s in segs:
			var ang := (float(s) / float(segs)) * TAU
			var root_ridge := 1.0 + (0.24 * cos(ang * 4.0) if t < 0.25 else 0.06 * sin(ang * 3.0 + t * 5.0))
			row.append(Vector3(ox + cos(ang) * radius * root_ridge, y, oz + sin(ang) * radius * root_ridge))
		ring_verts.append(row)

	for r in rings:
		var r0: Array = ring_verts[r]
		var r1: Array = ring_verts[r + 1]
		for s in segs:
			var sn := (s + 1) % segs
			st.set_uv(Vector2(float(s) / segs, float(r) / rings)); st.add_vertex(r0[s])
			st.set_uv(Vector2(float(s) / segs, float(r + 1) / rings)); st.add_vertex(r1[s])
			st.set_uv(Vector2(float(s + 1) / segs, float(r + 1) / rings)); st.add_vertex(r1[sn])

			st.set_uv(Vector2(float(s) / segs, float(r) / rings)); st.add_vertex(r0[s])
			st.set_uv(Vector2(float(s + 1) / segs, float(r + 1) / rings)); st.add_vertex(r1[sn])
			st.set_uv(Vector2(float(s + 1) / segs, float(r) / rings)); st.add_vertex(r0[sn])

	st.index()
	st.generate_normals()
	var mesh := st.commit()
	if material != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	_mesh_cache[key] = mesh
	return mesh


## Builds an organic broadleaf canopy cluster mesh (for natural forest trees instead of cartoon cones).
static func get_canopy_cluster_mesh(key: String, radius: float, material: Material, seed_val: int = 101) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.1

	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.45
	sphere.radial_segments = 12
	sphere.rings = 7

	var mdt := MeshDataTool.new()
	var arr := ArrayMesh.new()
	arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sphere.get_mesh_arrays())
	mdt.create_from_surface(arr, 0)
	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		var d := 1.0 + noise.get_noise_3dv(v * 0.9) * 0.34
		v *= d
		if v.y < -radius * 0.35:
			v.y = lerpf(v.y, -radius * 0.35, 0.5)
		mdt.set_vertex(i, v)
	arr.clear_surfaces()
	mdt.commit_to_surface(arr)

	var st := SurfaceTool.new()
	st.create_from(arr, 0)
	st.generate_normals()
	var mesh := st.commit()
	if material != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	_mesh_cache[key] = mesh
	return mesh


## Builds a natural 5-blade arched grass tuft mesh (used in MultiMesh instead of flat triangles).
static func get_grass_tuft_mesh(key: String, height: float, spread: float, material: Material) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var blades := 5
	for b in blades:
		var yaw := (float(b) / float(blades)) * TAU + float(b) * 0.35
		var lean := spread * (0.6 + 0.4 * float(b % 2))
		var bh := height * (0.78 + 0.28 * sin(float(b) * 2.1))
		var bw := 0.052
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x) * bw
		var base_off := dir * 0.06

		var p0 := base_off - side
		var p1 := base_off + side
		var pm0 := base_off + dir * (lean * 0.42) + Vector3(0.0, bh * 0.52, 0.0) - side * 0.55
		var pm1 := base_off + dir * (lean * 0.42) + Vector3(0.0, bh * 0.52, 0.0) + side * 0.55
		var tip := base_off + dir * lean + Vector3(0.0, bh, 0.0)

		st.set_uv(Vector2(0, 0)); st.add_vertex(p0)
		st.set_uv(Vector2(0, 0.5)); st.add_vertex(pm0)
		st.set_uv(Vector2(1, 0.5)); st.add_vertex(pm1)

		st.set_uv(Vector2(0, 0)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 0.5)); st.add_vertex(pm1)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p1)

		st.set_uv(Vector2(0, 0.5)); st.add_vertex(pm0)
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip)
		st.set_uv(Vector2(1, 0.5)); st.add_vertex(pm1)

	st.generate_normals()
	var mesh := st.commit()
	if material != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, material)
	_mesh_cache[key] = mesh
	return mesh

class_name RealisticMaterials
extends RefCounted
## Cached procedural PBR materials and FastNoiseLite normal/detail textures for semi-realistic environments and characters.

static var _cache: Dictionary = {}
static var _noise_tex_cache: Dictionary = {}


## Returns a cached seamless NoiseTexture2D (grayscale or normal map).
static func get_noise_texture(key: String, frequency: float, octaves: int, as_normal: bool, bump_strength: float = 4.5, size: int = 256, noise_type: FastNoiseLite.NoiseType = FastNoiseLite.TYPE_SIMPLEX_SMOOTH, color_ramp: Gradient = null) -> NoiseTexture2D:
	var full_key := "%s_%s_%d" % [key, str(as_normal), size]
	if _noise_tex_cache.has(full_key):
		return _noise_tex_cache[full_key] as NoiseTexture2D

	var noise := FastNoiseLite.new()
	noise.seed = key.hash() & 0x7FFFFFFF
	noise.noise_type = noise_type
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.1
	noise.fractal_gain = 0.52

	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.seamless_blend_skirt = 0.18
	tex.generate_mipmaps = true
	tex.noise = noise
	if as_normal:
		tex.as_normal_map = true
		tex.bump_strength = bump_strength
	elif color_ramp != null:
		tex.color_ramp = color_ramp

	_noise_tex_cache[full_key] = tex
	return tex


## Creates or fetches a cached PBR StandardMaterial3D with triplanar noise normal & albedo variation.
static func get_stone_material(key: String, base_color: Color, moss_tint: Color = Color(0.16, 0.25, 0.19, 1.0), roughness_val: float = 0.88, triplanar_scale: float = 0.35, bump_strength: float = 5.5) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var grad := Gradient.new()
	grad.set_color(0, base_color.darkened(0.24))
	grad.add_point(0.55, base_color)
	grad.set_color(1, base_color.lerp(moss_tint, 0.42).lightened(0.08))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = get_noise_texture(key + "_alb", 0.035, 4, false, 1.0, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, grad)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture(key + "_nrm", 0.065, 5, true, bump_strength, 256, FastNoiseLite.TYPE_CELLULAR)
	mat.normal_scale = 0.85
	mat.roughness = roughness_val
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * triplanar_scale
	_cache[key] = mat
	return mat


## Returns a textured forest earth / mossy floor material.
static func get_ground_material(key: String, dark_soil: Color, moss_green: Color, triplanar_scale: float = 0.28) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var grad := Gradient.new()
	grad.set_color(0, dark_soil)
	grad.add_point(0.45, dark_soil.lerp(moss_green, 0.45))
	grad.set_color(1, moss_green)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = get_noise_texture(key + "_alb", 0.03, 4, false, 1.0, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, grad)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture(key + "_nrm", 0.09, 4, true, 4.2, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	mat.normal_scale = 0.72
	mat.roughness = 0.94
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * triplanar_scale
	_cache[key] = mat
	return mat


## Returns a furrowed tree bark material.
static func get_bark_material(key: String = "bark_forest", tint: Color = Color(0.20, 0.145, 0.105, 1.0)) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var grad := Gradient.new()
	grad.set_color(0, tint.darkened(0.32))
	grad.add_point(0.5, tint)
	grad.set_color(1, tint.lerp(Color(0.18, 0.25, 0.17, 1.0), 0.25))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = get_noise_texture(key + "_alb", 0.07, 4, false, 1.0, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, grad)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture(key + "_nrm", 0.12, 4, true, 6.0, 256, FastNoiseLite.TYPE_SIMPLEX_SMOOTH)
	mat.normal_scale = 0.95
	mat.roughness = 0.92
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(1.8, 0.45, 1.8)
	_cache[key] = mat
	return mat


## Returns a rich broadleaf canopy material with subtle subsurface backlight.
static func get_foliage_material(key: String, base_green: Color) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var grad := Gradient.new()
	grad.set_color(0, base_green.darkened(0.30))
	grad.add_point(0.5, base_green)
	grad.set_color(1, base_green.lightened(0.16))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = get_noise_texture(key + "_alb", 0.09, 4, false, 1.0, 128, FastNoiseLite.TYPE_CELLULAR, grad)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture(key + "_nrm", 0.14, 3, true, 3.6, 128, FastNoiseLite.TYPE_CELLULAR)
	mat.normal_scale = 0.65
	mat.roughness = 0.78
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.backlight_enabled = true
	mat.backlight = base_green.lightened(0.25) * 0.45
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.85
	_cache[key] = mat
	return mat


## Returns a natural matte skin material with subtle subsurface scattering.
static func get_skin_material(key: String, color: Color) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.56
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	mat.subsurf_scatter_enabled = true
	mat.subsurf_scatter_strength = 0.25
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture("skin_pores_nrm", 0.25, 2, true, 0.65, 128)
	mat.normal_scale = 0.25
	_cache[key] = mat
	return mat


## Returns woven cloth / fabric material (greatcoat, tunic, cloak, scarf).
static func get_cloth_material(key: String, color: Color, roughness_val: float = 0.84, double_sided: bool = false) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var grad := Gradient.new()
	grad.set_color(0, color.darkened(0.14))
	grad.add_point(0.55, color)
	grad.set_color(1, color.lightened(0.08))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = get_noise_texture(key + "_alb", 0.08, 3, false, 1.0, 128, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, grad)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture("cloth_weave_nrm", 0.28, 3, true, 1.8, 128)
	mat.normal_scale = 0.42
	mat.roughness = roughness_val
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 2.4
	_cache[key] = mat
	return mat


## Returns weathered oiled leather material (boots, straps, belts, gloves, scabbards).
static func get_leather_material(key: String, color: Color, roughness_val: float = 0.56) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var grad := Gradient.new()
	grad.set_color(0, color.darkened(0.22))
	grad.add_point(0.6, color)
	grad.set_color(1, color.lightened(0.10))

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = get_noise_texture(key + "_alb", 0.11, 3, false, 1.0, 128, FastNoiseLite.TYPE_CELLULAR, grad)
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture("leather_grain_nrm", 0.24, 3, true, 2.2, 128, FastNoiseLite.TYPE_CELLULAR)
	mat.normal_scale = 0.48
	mat.roughness = roughness_val
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 3.0
	_cache[key] = mat
	return mat


## Returns forged steel or antique bronze/brass metallic material.
static func get_metal_material(key: String, color: Color, metallic_val: float = 0.86, roughness_val: float = 0.32) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic_val
	mat.roughness = roughness_val
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture("metal_brushed_nrm", 0.22, 3, true, 1.3, 128)
	mat.normal_scale = 0.28
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 3.2
	_cache[key] = mat
	return mat


## Returns natural hair material without plastic specular look.
static func get_hair_material(key: String, color: Color) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.48
	mat.normal_enabled = true
	mat.normal_texture = get_noise_texture("hair_strands_nrm", 0.30, 3, true, 2.2, 128)
	mat.normal_scale = 0.55
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(4.0, 1.2, 4.0)
	_cache[key] = mat
	return mat

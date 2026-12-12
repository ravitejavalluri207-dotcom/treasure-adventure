class_name RealisticCharacterBuilder
extends RefCounted
## Builds articulated semi-realistic humanoid rigs matching the Male and Female Adventurer designs.


const _Materials := preload("res://scripts/visuals/realistic_materials.gd")
const _MeshFactory := preload("res://scripts/visuals/realistic_mesh_factory.gd")

## Rebuilds a CharacterRigController node with articulated joints, layered armor/cloth, and realistic proportions.
static func build_character_rig(rig_root: Node3D, is_female: bool) -> void:
	if rig_root == null:
		return

	for child in rig_root.get_children():
		child.queue_free()

	if is_female:
		_build_female_rig(rig_root)
	else:
		_build_male_rig(rig_root)


static func _build_male_rig(root: Node3D) -> void:
	var skin := _Materials.get_skin_material("char_skin_male", Color(0.84, 0.66, 0.54, 1.0))
	var coat := _Materials.get_cloth_material("char_coat_dark", Color(0.14, 0.16, 0.19, 1.0), 0.76, true)
	var vest := _Materials.get_cloth_material("char_vest_ivory", Color(0.82, 0.79, 0.71, 1.0), 0.84)
	var cloak := _Materials.get_cloth_material("char_cloak_ochre", Color(0.72, 0.48, 0.16, 1.0), 0.84, true)
	var leather := _Materials.get_leather_material("char_leather_brown", Color(0.27, 0.17, 0.11, 1.0), 0.56)
	var boot_leather := _Materials.get_leather_material("char_boot_dark", Color(0.18, 0.12, 0.09, 1.0), 0.52)
	var trousers := _Materials.get_cloth_material("char_pants_charcoal", Color(0.12, 0.13, 0.16, 1.0), 0.88)
	var steel := _Materials.get_metal_material("char_steel", Color(0.32, 0.35, 0.39, 1.0), 0.86, 0.34)
	var brass := _Materials.get_metal_material("char_brass", Color(0.74, 0.57, 0.25, 1.0), 0.88, 0.28)
	var hair := _Materials.get_hair_material("char_hair_male", Color(0.11, 0.09, 0.08, 1.0))

	# Hips at realistic leg length (0.92m)
	var hips := _make_node("Hips", root, Vector3(0.0, 0.92, 0.0))

	# Lower coat skirts flanking hips (leaving front open to show cream vest tail & trousers)
	var belt_profile: Array[Dictionary] = [
		{"y": -0.05, "rx": 0.175, "rz": 0.132},
		{"y": 0.05, "rx": 0.170, "rz": 0.128},
	]
	_add_mesh("BeltMesh", hips, _MeshFactory.create_lofted_mesh(belt_profile, 16, leather))
	_add_box("BeltBuckle", hips, Vector3(0.06, 0.055, 0.03), Vector3(0.0, 0.0, -0.132), brass)

	# Coat tail skirt (open front)
	var coat_skirt := _MeshFactory.create_draped_cloak_mesh(0.36, 0.54, 0.40, 0.14, 0.02, 10, 6, coat, 0.09)
	_add_mesh("CoatTails", hips, coat_skirt, Vector3(0.0, 0.02, 0.03), Vector3(0.0, 0.0, 0.0))

	# Hip pouch & sword scabbard at left hip/back
	_add_box("HipPouch", hips, Vector3(0.09, 0.11, 0.07), Vector3(0.185, -0.04, 0.02), leather, Vector3(0.0, 0.0, -0.12))
	_add_box("LanternOrb", hips, Vector3(0.055, 0.08, 0.055), Vector3(-0.185, -0.04, -0.02), brass)

	# Chest
	var chest := _make_node("Chest", hips, Vector3(0.0, 0.11, 0.0))
	var torso_profile: Array[Dictionary] = [
		{"y": -0.04, "rx": 0.165, "rz": 0.120},
		{"y": 0.10, "rx": 0.172, "rz": 0.126},
		{"y": 0.28, "rx": 0.212, "rz": 0.140, "oz": -0.008},
		{"y": 0.42, "rx": 0.228, "rz": 0.138, "oz": -0.005},
		{"y": 0.47, "rx": 0.135, "rz": 0.105},
	]
	_add_mesh("TorsoCoat", chest, _MeshFactory.create_lofted_mesh(torso_profile, 18, coat))

	# Ivory buttoned vest panel on front chest
	var vest_profile: Array[Dictionary] = [
		{"y": -0.03, "rx": 0.122, "rz": 0.126, "oz": -0.015},
		{"y": 0.14, "rx": 0.126, "rz": 0.132, "oz": -0.015},
		{"y": 0.34, "rx": 0.132, "rz": 0.138, "oz": -0.014},
		{"y": 0.42, "rx": 0.095, "rz": 0.118, "oz": -0.012},
	]
	_add_mesh("IvoryVest", chest, _MeshFactory.create_lofted_mesh(vest_profile, 14, vest))

	# 3 brass buttons down vest
	for bi in 3:
		_add_sphere("VestButton%d" % bi, chest, 0.016, Vector3(0.0, 0.12 + bi * 0.095, -0.152), brass)

	# High upturned greatcoat collar
	var collar_profile: Array[Dictionary] = [
		{"y": 0.43, "rx": 0.125, "rz": 0.115, "oz": 0.01},
		{"y": 0.55, "rx": 0.150, "rz": 0.135, "oz": 0.02},
	]
	_add_mesh("CoatCollar", chest, _MeshFactory.create_lofted_mesh(collar_profile, 14, coat, false, false))

	# Diagonal leather cross-strap across chest
	_add_box("CrossStrap", chest, Vector3(0.055, 0.52, 0.295), Vector3(0.0, 0.24, 0.0), leather, Vector3(0.0, 0.0, -0.58))

	# Asymmetric gold-ochre shoulder cloak wrap + bronze brooch clasp (Image 2 signature)
	var shoulder_mantle: Array[Dictionary] = [
		{"y": 0.28, "rx": 0.248, "rz": 0.158, "ox": -0.035, "oz": 0.01},
		{"y": 0.41, "rx": 0.258, "rz": 0.156, "ox": -0.040, "oz": 0.012},
		{"y": 0.46, "rx": 0.152, "rz": 0.122, "ox": -0.015, "oz": 0.01},
	]
	_add_mesh("OchreShoulderDrape", chest, _MeshFactory.create_lofted_mesh(shoulder_mantle, 16, cloak, false, false))
	_add_cylinder("CloakClasp", chest, 0.038, 0.038, 0.022, Vector3(0.045, 0.39, -0.142), brass, Vector3(PI * 0.5, 0.0, 0.0))

	# Steel shoulder pauldron on left shoulder (under ochre edge, matching Image 2)
	_add_sphere("SteelPauldron", chest, 0.105, Vector3(-0.245, 0.39, 0.0), steel, Vector3(0.95, 0.72, 1.12))

	# Two-segment flowing ochre cloak down the back
	var cloak_joint := _make_node("Cloak", chest, Vector3(0.0, 0.42, 0.13), Vector3(0.08, 0.0, 0.0))
	var cloak_upper := _MeshFactory.create_draped_cloak_mesh(0.46, 0.62, 0.46, 0.11, 0.028, 12, 6, cloak, 0.06)
	_add_mesh("CloakUpperMesh", cloak_joint, cloak_upper)
	var cloak_lower := _make_node("CloakLower", cloak_joint, Vector3(0.0, -0.45, 0.06), Vector3(0.05, 0.0, 0.0))
	var cloak_tail := _MeshFactory.create_draped_cloak_mesh(0.62, 0.78, 0.52, 0.07, 0.036, 12, 6, cloak, 0.09)
	_add_mesh("CloakLowerMesh", cloak_lower, cloak_tail)

	# Back sword & scabbard diagonal (hilt over right shoulder, matching Image 2)
	var back_sword := _make_node("BackSword", chest, Vector3(0.04, 0.24, 0.16), Vector3(0.0, 0.0, -0.54))
	_add_box("Scabbard", back_sword, Vector3(0.055, 0.88, 0.026), Vector3(0.0, -0.12, 0.02), leather)
	_add_box("Crossguard", back_sword, Vector3(0.18, 0.028, 0.034), Vector3(0.0, 0.33, 0.02), brass)
	_add_cylinder("Grip", back_sword, 0.017, 0.019, 0.20, Vector3(0.0, 0.44, 0.02), leather)
	_add_sphere("Pommel", back_sword, 0.028, Vector3(0.0, 0.55, 0.02), brass)

	# Head & sculpted facial anatomy
	var head := _make_node("Head", chest, Vector3(0.0, 0.48, -0.005))
	_build_sculpted_head(head, skin, hair, false)

	# Articulated Arms (Upper arm + Elbow + Forearm Bracer + Gloved Hand)
	_build_articulated_arm(chest, true, 0.245, 0.40, coat, steel, leather, skin, false)
	_build_articulated_arm(chest, false, 0.245, 0.40, coat, steel, leather, skin, false)

	# Articulated Legs (Thigh + Knee + Boot Shin + Sculpted Boot Foot)
	_build_articulated_leg(hips, true, 0.105, trousers, boot_leather, false)
	_build_articulated_leg(hips, false, 0.105, trousers, boot_leather, false)


static func _build_female_rig(root: Node3D) -> void:
	var skin := _Materials.get_skin_material("char_skin_female", Color(0.89, 0.72, 0.60, 1.0))
	var tunic := _Materials.get_cloth_material("char_tunic_cream", Color(0.84, 0.81, 0.74, 1.0), 0.82, true)
	var sleeve_mail := _Materials.get_cloth_material("char_sleeve_charcoal", Color(0.19, 0.21, 0.24, 1.0), 0.68)
	var sage_cape := _Materials.get_cloth_material("char_sage_cape", Color(0.24, 0.37, 0.30, 1.0), 0.85, true)
	var terra_mantle := _Materials.get_cloth_material("char_terra_mantle", Color(0.62, 0.27, 0.14, 1.0), 0.80, true)
	var leather := _Materials.get_leather_material("char_leather_female", Color(0.32, 0.20, 0.13, 1.0), 0.54)
	var boot_leather := _Materials.get_leather_material("char_boot_female", Color(0.26, 0.16, 0.11, 1.0), 0.50)
	var trousers := _Materials.get_cloth_material("char_pants_slate", Color(0.15, 0.18, 0.22, 1.0), 0.84)
	var bronze := _Materials.get_metal_material("char_bronze", Color(0.65, 0.55, 0.38, 1.0), 0.82, 0.34)
	var silver := _Materials.get_metal_material("char_silver", Color(0.68, 0.72, 0.76, 1.0), 0.88, 0.28)
	var hair := _Materials.get_hair_material("char_hair_female", Color(0.15, 0.10, 0.08, 1.0))

	var hips := _make_node("Hips", root, Vector3(0.0, 0.89, 0.0))

	# Layered diagonal brown leather belts & bronze ring buckle (Image 3)
	var belt_profile: Array[Dictionary] = [
		{"y": -0.04, "rx": 0.152, "rz": 0.116},
		{"y": 0.05, "rx": 0.144, "rz": 0.112},
	]
	_add_mesh("BeltMesh", hips, _MeshFactory.create_lofted_mesh(belt_profile, 16, leather))
	_add_cylinder("BeltMedallion", hips, 0.034, 0.034, 0.02, Vector3(0.0, 0.02, -0.115), bronze, Vector3(PI * 0.5, 0.0, 0.0))
	_add_box("DiagonalBelt", hips, Vector3(0.315, 0.045, 0.242), Vector3(0.0, -0.03, 0.0), leather, Vector3(0.0, 0.0, -0.18))
	_add_box("HipPouch", hips, Vector3(0.08, 0.10, 0.065), Vector3(0.16, -0.04, -0.02), leather, Vector3(0.0, 0.0, -0.1))

	# Split ivory tunic tails over hips
	var tunic_skirt := _MeshFactory.create_draped_cloak_mesh(0.28, 0.42, 0.35, 0.13, 0.018, 10, 5, tunic, 0.06)
	_add_mesh("TunicTails", hips, tunic_skirt, Vector3(0.0, 0.01, 0.02))
	var front_flap := _MeshFactory.create_draped_cloak_mesh(0.18, 0.24, 0.30, 0.05, 0.01, 6, 4, tunic, 0.03)
	_add_mesh("FrontTunicFlap", hips, front_flap, Vector3(0.0, 0.01, -0.105), Vector3(0.0, PI, 0.0))

	# Ornate hip sword & scabbard on left hip (Image 3)
	var hip_sword := _make_node("HipSword", hips, Vector3(0.165, -0.02, 0.02), Vector3(-0.62, 0.08, 0.12))
	_add_box("Scabbard", hip_sword, Vector3(0.042, 0.72, 0.022), Vector3(0.0, -0.26, 0.0), leather)
	_add_box("Crossguard", hip_sword, Vector3(0.14, 0.024, 0.028), Vector3(0.0, 0.11, 0.0), bronze)
	_add_cylinder("Grip", hip_sword, 0.014, 0.016, 0.16, Vector3(0.0, 0.20, 0.0), leather)
	_add_sphere("Pommel", hip_sword, 0.022, Vector3(0.0, 0.29, 0.0), bronze)

	_add_box("LanternOrb", hips, Vector3(0.048, 0.07, 0.048), Vector3(-0.16, -0.03, -0.02), bronze)

	# Chest (athletic female silhouette)
	var chest := _make_node("Chest", hips, Vector3(0.0, 0.10, 0.0))
	var torso_profile: Array[Dictionary] = [
		{"y": -0.04, "rx": 0.138, "rz": 0.102},
		{"y": 0.11, "rx": 0.128, "rz": 0.098},
		{"y": 0.26, "rx": 0.166, "rz": 0.122, "oz": -0.012},
		{"y": 0.39, "rx": 0.178, "rz": 0.114, "oz": -0.004},
		{"y": 0.44, "rx": 0.105, "rz": 0.088},
	]
	_add_mesh("TorsoTunic", chest, _MeshFactory.create_lofted_mesh(torso_profile, 18, tunic))

	# Diagonal leather chest strap
	_add_box("ChestStrap", chest, Vector3(0.042, 0.44, 0.252), Vector3(0.0, 0.22, 0.0), leather, Vector3(0.0, 0.0, 0.56))

	# Burnt-terracotta shoulder mantle + silver medallion clasp (Image 3 signature)
	var mantle_profile: Array[Dictionary] = [
		{"y": 0.27, "rx": 0.205, "rz": 0.134, "oz": 0.005},
		{"y": 0.39, "rx": 0.214, "rz": 0.136, "oz": 0.005},
		{"y": 0.44, "rx": 0.126, "rz": 0.104, "oz": 0.005},
	]
	_add_mesh("TerracottaMantle", chest, _MeshFactory.create_lofted_mesh(mantle_profile, 16, terra_mantle, false, false))
	_add_cylinder("SilverClasp", chest, 0.042, 0.042, 0.022, Vector3(-0.145, 0.37, -0.085), silver, Vector3(PI * 0.45, -0.5, 0.0))

	# Sage green draped neck scarf / cowl collar
	var scarf_profile: Array[Dictionary] = [
		{"y": 0.40, "rx": 0.138, "rz": 0.124, "oz": 0.006},
		{"y": 0.47, "rx": 0.125, "rz": 0.114, "oz": 0.006},
		{"y": 0.51, "rx": 0.108, "rz": 0.098, "oz": 0.008},
	]
	_add_mesh("SageNeckScarf", chest, _MeshFactory.create_lofted_mesh(scarf_profile, 16, sage_cape, false, false))

	# Two-segment sage-green flowing cape
	var cloak_joint := _make_node("Cloak", chest, Vector3(0.0, 0.41, 0.11), Vector3(0.08, 0.0, 0.0))
	var cape_upper := _MeshFactory.create_draped_cloak_mesh(0.40, 0.56, 0.44, 0.10, 0.025, 12, 6, sage_cape, 0.06)
	_add_mesh("CloakUpperMesh", cloak_joint, cape_upper)
	var cloak_lower := _make_node("CloakLower", cloak_joint, Vector3(0.0, -0.43, 0.055), Vector3(0.05, 0.0, 0.0))
	var cape_tail := _MeshFactory.create_draped_cloak_mesh(0.56, 0.72, 0.52, 0.07, 0.032, 12, 6, sage_cape, 0.09)
	_add_mesh("CloakLowerMesh", cloak_lower, cape_tail)

	# Head & wavy chestnut hair
	var head := _make_node("Head", chest, Vector3(0.0, 0.46, -0.004))
	_build_sculpted_head(head, skin, hair, true)

	# Silver drop earring (subtle Image 3 detail)
	_add_sphere("LeftEarring", head, 0.011, Vector3(-0.088, 0.082, 0.0), silver)

	# Articulated Arms (Charcoal sleeves + Bronze bracers + Leather gloves)
	_build_articulated_arm(chest, true, 0.195, 0.38, sleeve_mail, bronze, leather, skin, true)
	_build_articulated_arm(chest, false, 0.195, 0.38, sleeve_mail, bronze, leather, skin, true)

	# Articulated Legs (Slate pants + Cuffed brown leather boots)
	_build_articulated_leg(hips, true, 0.092, trousers, boot_leather, true)
	_build_articulated_leg(hips, false, 0.092, trousers, boot_leather, true)


static func _build_sculpted_head(head: Node3D, skin: Material, hair: Material, is_female: bool) -> void:
	# Neck
	var neck_r := 0.044 if is_female else 0.054
	var neck_profile: Array[Dictionary] = [
		{"y": -0.03, "rx": neck_r * 1.15, "rz": neck_r * 1.1},
		{"y": 0.06, "rx": neck_r, "rz": neck_r},
		{"y": 0.10, "rx": neck_r * 0.96, "rz": neck_r * 0.96},
	]
	_add_mesh("NeckMesh", head, _MeshFactory.create_lofted_mesh(neck_profile, 12, skin))

	# Realistic sculpted cranium & jaw (NOT a round cartoon sphere)
	var jaw_w := 0.056 if is_female else 0.068
	var cheek_w := 0.078 if is_female else 0.086
	var head_profile: Array[Dictionary] = [
		{"y": 0.055, "rx": jaw_w * 0.65, "rz": 0.062, "oz": -0.018},
		{"y": 0.095, "rx": jaw_w, "rz": 0.082, "oz": -0.010},
		{"y": 0.148, "rx": cheek_w, "rz": 0.096, "oz": -0.004},
		{"y": 0.205, "rx": cheek_w * 1.02, "rz": 0.102, "oz": 0.005},
		{"y": 0.258, "rx": cheek_w * 0.85, "rz": 0.092, "oz": 0.008},
		{"y": 0.285, "rx": cheek_w * 0.42, "rz": 0.052, "oz": 0.008},
	]
	_add_mesh("HeadMesh", head, _MeshFactory.create_lofted_mesh(head_profile, 16, skin))

	# Subtle nose bridge & brow
	_add_box("NoseBridge", head, Vector3(0.018, 0.042, 0.028), Vector3(0.0, 0.155, -0.096), skin, Vector3(-0.18, 0.0, 0.0))

	# Natural realistic eyes (small, almond-proportioned, NO neon glowing orbs)
	var sclera := _Materials.get_cloth_material("eye_sclera_natural", Color(0.92, 0.91, 0.89, 1.0), 0.35)
	var iris := _Materials.get_cloth_material("eye_iris_hazel", Color(0.24, 0.15, 0.10, 1.0), 0.25)
	var brow_mat := hair

	for side_sign: float in [-1.0, 1.0]:
		var ex := side_sign * (0.032 if is_female else 0.035)
		_add_box("EyeSclera_%s" % ("L" if side_sign < 0 else "R"), head, Vector3(0.024, 0.011, 0.010), Vector3(ex, 0.172, -0.090), sclera)
		_add_sphere("EyeIris_%s" % ("L" if side_sign < 0 else "R"), head, 0.007, Vector3(ex, 0.172, -0.093), iris)
		_add_box("Eyebrow_%s" % ("L" if side_sign < 0 else "R"), head, Vector3(0.030, 0.007, 0.012), Vector3(ex, 0.190, -0.092), brow_mat, Vector3(0.0, 0.0, side_sign * (-0.08 if is_female else 0.06)))

	# Hair sculpting
	if is_female:
		# Wavy dark chestnut hair with side-swept waves and shoulder drape (Image 3)
		var crown_profile: Array[Dictionary] = [
			{"y": 0.145, "rx": 0.088, "rz": 0.100, "oz": 0.022},
			{"y": 0.215, "rx": 0.094, "rz": 0.108, "oz": 0.016},
			{"y": 0.272, "rx": 0.082, "rz": 0.096, "oz": 0.010},
			{"y": 0.298, "rx": 0.042, "rz": 0.052, "oz": 0.008},
		]
		_add_mesh("HairCrown", head, _MeshFactory.create_lofted_mesh(crown_profile, 16, hair))
		_add_box("HairSideWaveL", head, Vector3(0.052, 0.175, 0.088), Vector3(-0.074, 0.145, 0.005), hair, Vector3(0.12, 0.0, 0.14))
		_add_box("HairSideWaveR", head, Vector3(0.052, 0.175, 0.088), Vector3(0.074, 0.145, 0.005), hair, Vector3(0.12, 0.0, -0.14))
		_add_box("HairBackFlow", head, Vector3(0.145, 0.195, 0.082), Vector3(0.0, 0.132, 0.075), hair, Vector3(0.18, 0.0, 0.0))
		_add_box("HairBangs", head, Vector3(0.105, 0.045, 0.055), Vector3(0.022, 0.242, -0.062), hair, Vector3(0.28, 0.18, -0.22))
	else:
		# Swept dark male hair + rugged stubble jawline (Image 2)
		var crown_profile: Array[Dictionary] = [
			{"y": 0.165, "rx": 0.092, "rz": 0.106, "oz": 0.018},
			{"y": 0.228, "rx": 0.096, "rz": 0.110, "oz": 0.012},
			{"y": 0.282, "rx": 0.080, "rz": 0.095, "oz": 0.006},
			{"y": 0.305, "rx": 0.040, "rz": 0.050, "oz": 0.005},
		]
		_add_mesh("HairCrown", head, _MeshFactory.create_lofted_mesh(crown_profile, 16, hair))
		_add_box("HairTopSweep", head, Vector3(0.132, 0.055, 0.128), Vector3(0.01, 0.278, -0.015), hair, Vector3(-0.18, 0.14, -0.10))
		# Rugged short beard/stubble chin & jaw wrap
		var beard_profile: Array[Dictionary] = [
			{"y": 0.052, "rx": 0.046, "rz": 0.060, "oz": -0.020},
			{"y": 0.095, "rx": 0.070, "rz": 0.082, "oz": -0.012},
			{"y": 0.125, "rx": 0.072, "rz": 0.078, "oz": -0.002},
		]
		_add_mesh("JawBeard", head, _MeshFactory.create_lofted_mesh(beard_profile, 14, hair, true, false))


static func _build_articulated_arm(
	chest: Node3D,
	is_left: bool,
	offset_x: float,
	offset_y: float,
	sleeve_mat: Material,
	bracer_mat: Material,
	glove_mat: Material,
	skin_mat: Material,
	is_female: bool
) -> void:
	var sign_x := -1.0 if is_left else 1.0
	var arm_name := "LeftArm" if is_left else "RightArm"
	var elbow_name := "LeftElbow" if is_left else "RightElbow"

	var shoulder := _make_node(arm_name, chest, Vector3(sign_x * offset_x, offset_y, 0.0))
	var r_top := 0.052 if is_female else 0.066
	var r_elb := 0.042 if is_female else 0.054
	var upper_profile: Array[Dictionary] = [
		{"y": -0.26, "rx": r_elb, "rz": r_elb},
		{"y": -0.12, "rx": r_elb * 1.12, "rz": r_elb * 1.12},
		{"y": 0.01, "rx": r_top, "rz": r_top},
	]
	_add_mesh("UpperArmMesh", shoulder, _MeshFactory.create_lofted_mesh(upper_profile, 12, sleeve_mat))

	var elbow := _make_node(elbow_name, shoulder, Vector3(0.0, -0.26, 0.0))
	var r_wrist := 0.032 if is_female else 0.040
	var forearm_profile: Array[Dictionary] = [
		{"y": -0.22, "rx": r_wrist * 1.08, "rz": r_wrist * 1.04},
		{"y": -0.09, "rx": r_elb * 1.06, "rz": r_elb * 1.04},
		{"y": 0.0, "rx": r_elb * 0.96, "rz": r_elb * 0.96},
	]
	_add_mesh("BracerMesh", elbow, _MeshFactory.create_lofted_mesh(forearm_profile, 12, bracer_mat))

	# Gloved hand + fingers
	_add_box("GloveHand", elbow, Vector3(r_wrist * 1.4, 0.085, r_wrist * 1.8), Vector3(0.0, -0.255, -0.008), glove_mat)
	_add_box("Fingers", elbow, Vector3(r_wrist * 1.1, 0.045, r_wrist * 1.3), Vector3(0.0, -0.305, -0.008), skin_mat if not is_female else glove_mat)


static func _build_articulated_leg(
	hips: Node3D,
	is_left: bool,
	offset_x: float,
	pants_mat: Material,
	boot_mat: Material,
	is_female: bool
) -> void:
	var sign_x := -1.0 if is_left else 1.0
	var leg_name := "LeftLeg" if is_left else "RightLeg"
	var knee_name := "LeftKnee" if is_left else "RightKnee"
	var foot_name := "LeftFoot" if is_left else "RightFoot"

	var leg := _make_node(leg_name, hips, Vector3(sign_x * offset_x, -0.02, 0.0))
	var r_thigh := 0.078 if is_female else 0.090
	var r_knee := 0.056 if is_female else 0.065
	var thigh_profile: Array[Dictionary] = [
		{"y": -0.43, "rx": r_knee, "rz": r_knee * 1.04},
		{"y": -0.22, "rx": r_thigh * 0.88, "rz": r_thigh * 0.92},
		{"y": 0.01, "rx": r_thigh, "rz": r_thigh * 1.04},
	]
	_add_mesh("ThighMesh", leg, _MeshFactory.create_lofted_mesh(thigh_profile, 12, pants_mat))

	var knee := _make_node(knee_name, leg, Vector3(0.0, -0.43, 0.0))
	var r_ankle := 0.044 if is_female else 0.050
	var shin_profile: Array[Dictionary] = [
		{"y": -0.42, "rx": r_ankle, "rz": r_ankle * 1.06},
		{"y": -0.22, "rx": r_knee * 0.96, "rz": r_knee * 1.02},
		{"y": -0.05, "rx": r_knee * 1.12, "rz": r_knee * 1.14}, # Folded tall leather boot cuff
		{"y": 0.01, "rx": r_knee * 0.98, "rz": r_knee * 1.0},
	]
	_add_mesh("BootShinMesh", knee, _MeshFactory.create_lofted_mesh(shin_profile, 12, boot_mat))

	var foot := _make_node(foot_name, knee, Vector3(0.0, -0.41, 0.0))
	var foot_profile: Array[Dictionary] = [
		{"y": -0.065, "rx": r_ankle * 1.08, "rz": 0.115, "oz": -0.042},
		{"y": -0.025, "rx": r_ankle * 1.02, "rz": 0.105, "oz": -0.036},
		{"y": 0.015, "rx": r_ankle * 0.94, "rz": 0.065, "oz": -0.010},
	]
	_add_mesh("BootFootMesh", foot, _MeshFactory.create_lofted_mesh(foot_profile, 12, boot_mat))


static func _make_node(node_name: String, parent: Node3D, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n


static func _add_mesh(node_name: String, parent: Node3D, mesh: Mesh, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_box(node_name: String, parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = box_size
	m.material = mat
	return _add_mesh(node_name, parent, m, pos, rot)


static func _add_sphere(node_name: String, parent: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 8
	m.material = mat
	var mi := _add_mesh(node_name, parent, m, pos)
	mi.scale = scl
	return mi


static func _add_cylinder(node_name: String, parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = 12
	m.material = mat
	return _add_mesh(node_name, parent, m, pos, rot)

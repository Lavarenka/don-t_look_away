extends RefCounted
## Портреты в коридоре: рамка из Blender (tools/blender/make_frame.py) — тёмный багет с золочёным
## кантом, паспарту, стекло, латунная табличка, на табличке — имя (а «в стекле» — имя и годы).
## Рамка прижата к стене. Узлы Portrait1..3/Frame, Picture, Plaque остаются (их двигает hall_puzzle.gd),
## поменяны только меш рамки и место надписи: она теперь на табличке и наклоняется вместе с рамкой.
## Откатить: ENABLED = false.

const ENABLED := true
const VENEER := preload("res://shaders/veneer.gdshader")


static func setup(level: Node3D) -> void:
	if not ENABLED:
		return
	var src: Node3D = load("res://models/living/portrait_frame.glb").instantiate()
	var mats := _mats()
	_dress_corridor(level, mats)
	for i in 3:
		var p := level.get_node_or_null("Portrait%d" % (i + 1)) as Node3D
		if p == null:
			continue
		var fr := p.get_node_or_null("Frame") as MeshInstance3D
		if fr == null:
			continue
		# Задник импортированной рамы начинается на 22 мм впереди её центра.
		# Совмещаем с задней кромкой полки (локальный X = -10 мм).
		fr.position.x = -0.032
		fr.layers = 0                         # старый брусок не рисуем; узел остаётся (его наклоняют)
		fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for mi in src.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var n := MeshInstance3D.new()
			n.mesh = m.mesh
			if m.name == &"Plate":
				# Увеличиваем табличку вокруг её центра, сохраняя крепления на краях.
				n.scale = Vector3(1.0, 1.48, 1.46)
				n.position.y = 0.351 * (n.scale.y - 1.0)
			n.name = "New" + String(m.name)
			fr.add_child(n)
			for s in m.mesh.get_surface_count():
				var sm := m.mesh.surface_get_material(s)
				var key := String(sm.resource_name) if sm else ""
				if key == "Veneer":
					var vm := ShaderMaterial.new()
					vm.shader = VENEER
					vm.set_shader_parameter("wood_a", Color(0.17, 0.09, 0.05))
					vm.set_shader_parameter("wood_b", Color(0.07, 0.035, 0.02))
					vm.set_shader_parameter("seed", 11.0 + i * 3.0)
					# Матовый лак: узкая полоса блика не должна засвечивать край фотографии.
					vm.set_shader_parameter("clearcoat_k", 0.04)
					vm.set_shader_parameter("rough_k", 2.35)
					n.set_surface_override_material(s, vm)
				elif mats.has(key):
					n.set_surface_override_material(s, mats["Enamel"] if m.name == &"Plate" else mats[key])
		# фото — между паспарту и стеклом
		var pic := p.get_node_or_null("Picture") as Sprite3D
		if pic:
			pic.position.x = fr.position.x + 0.037
			pic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_candlestick(p, i, mats)
		# надпись — на латунной табличке, гравировкой; теперь часть рамки
		var pl := p.get_node_or_null("Plaque") as Label3D
		if pl:
			pl.reparent(fr, false)
			pl.position = Vector3(0.043, -0.351, 0.0)
			pl.rotation = Vector3(0, PI / 2, 0)
			pl.font_size = 96
			pl.pixel_size = 0.00077
			pl.outline_size = 5
			pl.outline_modulate = Color("150c09")
			pl.modulate = Color("58432c")
			pl.shaded = true
			pl.text = pl.text.to_upper()
			preload("res://scripts/fonts.gd").label3d(pl, preload("res://scripts/fonts.gd").UI)
			for side in [-1, 1]:
				_strip(fr, Vector3(0.042, -0.351 + side * 0.053, 0), Vector3(0.002, 0.003, 0.358), mats.Brass)
				_strip(fr, Vector3(0.042, -0.351, side * 0.18), Vector3(0.002, 0.107, 0.003), mats.Brass)
	src.free()


static func _mats() -> Dictionary:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.6, 0.45, 0.2)
	brass.metallic = 0.85
	brass.roughness = 0.54
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("81715a")
	paper.roughness = 0.95
	var back := StandardMaterial3D.new()
	back.albedo_color = Color(0.12, 0.1, 0.08)
	back.roughness = 0.95
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.43, 0.37, 0.31, 0.045)
	glass.roughness = 0.42
	glass.metallic_specular = 0.07
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("241614")
	enamel.roughness = 0.89
	enamel.metallic_specular = 0.08
	var wax := StandardMaterial3D.new()
	wax.albedo_color = Color("c8a675")
	wax.roughness = 0.71
	var flame := ShaderMaterial.new()
	flame.shader = Shader.new()
	flame.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying float h;
void vertex() {
	h = VERTEX.y / 0.046;
	VERTEX.z += 0.004*h*h*sin(9.0*TIME + MODEL_MATRIX[3].z);
}
void fragment() {
	vec3 ember = mix(vec3(0.45,0.09,0.14),vec3(3.6,1.45,0.21),smoothstep(0.0,0.29,h));
	ALBEDO = mix(ember,vec3(1.4,0.19,0.01),smoothstep(0.36,1.0,h));
}
"""
	var halo := ShaderMaterial.new()
	halo.shader = Shader.new()
	halo.shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void vertex(){
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment(){
	float r = length(UV-0.5)*2.0;
	ALBEDO = vec3(1.0,0.25,0.025);
	ALPHA = pow(max(0.0,1.0-r),4.0)*0.31;
}
"""
	return {"Brass": brass, "Paper": paper, "Carcass": back, "Glass": glass,
		"Enamel": enamel, "Wax": wax, "Flame": flame, "Halo": halo}


static func _strip(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


## Профиль токарной детали в метрах (радиус, высота). Неровный край только у воска.
static func _turned(profile: Array, wax_seed := -1) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 32
	for j in profile.size():
		var r: Vector2 = profile[j]
		for k in STEPS:
			var a := TAU * k / STEPS
			var y := r.y
			if wax_seed >= 0 and j >= 2:
				y += 0.003 * sin(a * 3 + wax_seed) + 0.002 * cos(a * 7 - wax_seed)
				if j == 2:
					y -= 0.045 * pow(maxf(0, sin(a * 5 + wax_seed)), 8)
			st.add_vertex(Vector3(cos(a) * r.x, y, sin(a) * r.x))
			if j > 0:
				var u := (j - 1) * STEPS + k
				var v := (j - 1) * STEPS + (k + 1) % STEPS
				for ix in [u, v, u + STEPS, v, v + STEPS, u + STEPS]:
					st.add_index(ix)
	st.generate_normals()
	return st.commit()


static func _part(parent: Node3D, shape: Mesh, mat: Material, pos: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = mat
	part.position = pos
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


static func _candlestick(p: Node3D, index: int, mats: Dictionary) -> void:
	var foot := Vector3(0.1, 1.02, 0)
	_part(p, _turned([Vector2(0.065,0), Vector2(0.067,0.005), Vector2(0.051,0.009),
		Vector2(0.024,0.013), Vector2(0.019,0.025), Vector2(0.059,0.031), Vector2(0.061,0.038),
		Vector2(0.058,0.039), Vector2(0.052,0.035), Vector2(0.001,0.032)]), mats.Brass, foot)
	# Узел Candle остаётся в исходном центре взаимодействия.
	var candle := p.get_node("Candle") as MeshInstance3D
	candle.layers = 0
	candle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var h := 0.132 - index * 0.012
	var base := foot + Vector3.UP * 0.032
	var wax := _turned([Vector2(0.031,0), Vector2(0.03,0.015), Vector2(0.03,h-0.012),
		Vector2(0.033,h-0.009), Vector2(0.031,h), Vector2(0.026,h+0.001),
		Vector2(0.019,h-0.006), Vector2(0.0002,h-0.008)], index)
	_part(p, wax, mats.Wax, base)
	_strip(p, base + Vector3.UP * h, Vector3(0.003,0.022,0.003), mats.Carcass)
	var flame := p.get_node("Flame") as MeshInstance3D
	flame.position = base + Vector3.UP * h
	flame.mesh = _turned([Vector2(0.001,0), Vector2(0.011,0.008), Vector2(0.009,0.018),
		Vector2(0.003,0.029), Vector2(0.0002,0.046)])
	flame.material_override = mats.Flame
	var glow := QuadMesh.new()
	glow.size = Vector2(0.35, 0.35)
	_part(flame, glow, mats.Halo, Vector3.UP * 0.018)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := p.get_node("Light") as OmniLight3D
	light.position = flame.position + Vector3(0.14, 0.047, 0)
	light.light_color = Color("ff8b40")
	light.omni_range = 2.85
	light.light_specular = 0.17
	light.light_volumetric_fog_energy = 0.38
	light.omni_attenuation = 0.96


static func _dress_corridor(level: Node3D, mats: Dictionary) -> void:
	var bulb := level.get_node("CorridorBulb") as OmniLight3D
	bulb.light_color = Color("ffa962")
	bulb.light_volumetric_fog_energy = 0.48
	bulb.light_specular = 0.55
	bulb.omni_range = 4.3
	bulb.light_size = 0.054
	var cold := level.get_node("ExitLamp") as SpotLight3D
	cold.light_color = Color("85bdda")
	cold.spot_angle = 32.0
	cold.rotation.x = -0.58
	cold.light_volumetric_fog_energy = 1.55
	cold.spot_attenuation = 0.65
	# Мягкий свет от бра и отблеск над дверью. Гаснут вместе с основными лампами.
	var bounce := SpotLight3D.new()
	bounce.name = "SconceBounce"
	bounce.light_energy = 0.0
	bounce.light_color = Color("a4c6d6")
	bounce.position = Vector3(0.88,2.04,-10.88) - bulb.position
	bounce.spot_range = 4.35
	bounce.spot_angle = 42.0
	bounce.light_specular = 0.22
	bounce.light_volumetric_fog_energy = 0.28
	bulb.add_child(bounce)
	bounce.look_at(Vector3(-1.04,1.52,-9.0))
	var spill := OmniLight3D.new()
	spill.name = "DoorSpill"
	spill.light_energy = 0.0
	spill.omni_range = 2.8
	spill.light_color = Color("729ecc")
	spill.light_specular = 0.32
	spill.light_volumetric_fog_energy = 0.48
	cold.add_child(spill)
	spill.global_position = Vector3(0,2.18,-17.35)
	# Патрон, латунная юбка и раструб над лампой.
	var base := bulb.position
	_part(level, _turned([Vector2(0.025,0.032), Vector2(0.028,0.075), Vector2(0.021,0.092),
		Vector2(0.018,0.107),Vector2(0.005,0.109)]), mats.Brass, base)
	_part(level, _turned([Vector2(0.026,0.068), Vector2(0.082,0.057), Vector2(0.164,0.009),
		Vector2(0.171,0.006), Vector2(0.171,0.014), Vector2(0.166,0.016), Vector2(0.085,0.066),
		Vector2(0.028,0.083)]), mats.Enamel, base)
	_part(level, _turned([Vector2(0.169,0.005), Vector2(0.173,0.007),
		Vector2(0.173,0.012), Vector2(0.169,0.014)]), mats.Brass, base)
	_part(level, _turned([Vector2(0.004,0.261), Vector2(0.036,0.269), Vector2(0.046,0.291),
		Vector2(0.063,0.294), Vector2(0.063,0.303)]), mats.Enamel, base)
	# У каждого файла бутылки четыре варианта. В сцене падают только три отдельных бутылки.
	for i in 3:
		var bottle := level.get_node("Bottle%d" % i)
		for m in bottle.find_children("*", "MeshInstance3D", true, false):
			m.visible = m.name.ends_with(["bordeaux","alsace","burgundy"][i])
			if m.visible:
				m.position.x -= (m.transform * m.get_aabb()).get_center().x

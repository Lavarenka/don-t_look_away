extends Node3D
const SETTINGS := preload("res://scripts/settings.gd")
var level: Node
var shade: StandardMaterial3D
var lit: OmniLight3D
var beam: SpotLight3D
var spill: OmniLight3D
var flame: MeshInstance3D
var lamp: ShaderMaterial
var film := false
var bounce: OmniLight3D
var base_flame: Vector3
var power := 1.0
var foley: Node


func setup(l: Node) -> void:
	level = l
	var q := SETTINGS.get_quality()
	film = q == SETTINGS.CINEMATIC
	var props := preload("res://scripts/foyer_props.gd").new()
	add_child(props)
	props.setup()
	shade = props.shade
	var glass := preload("res://scripts/foyer_mirror.gd").new()
	add_child(glass)
	glass.setup(level.player.cam,q)
	_surfaces()
	_lights(q)
	foley = preload("res://scripts/foyer_audio.gd").new()
	add_child(foley)
	foley.setup(level)


func _surfaces() -> void:
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/foyer_floor.gdshader")
	floor_mat.set_shader_parameter("wood",preload("res://textures/pbr/wooden_floor_02_diff_2k.jpg"))
	floor_mat.set_shader_parameter("grain",preload("res://textures/pbr/wooden_floor_02_nor_gl_2k.jpg"))
	floor_mat.set_shader_parameter("patina",preload("res://textures/pbr/rusty_metal_03_arm_2k.jpg"))
	for id in ["HallFloor00","HallFloor01"]:
		for piece in level.get_node(id).find_children("*","MeshInstance3D",true,false):
			piece.material_override = floor_mat
	var rug: MeshInstance3D = level.get_node("HallRunner").find_children("*","MeshInstance3D",true,false)[0]
	var fabric := rug.get_active_material(0).duplicate() as StandardMaterial3D
	fabric.albedo_color = Color("ba9f8c")
	fabric.roughness = 0.94
	fabric.metallic_specular = 0.16
	rug.material_override = fabric
	var desk: MeshInstance3D = level.get_node("HallMirrorLamp").find_children("*","MeshInstance3D",true,false)[0]
	var src := desk.get_active_material(0) as StandardMaterial3D
	lamp = ShaderMaterial.new()
	lamp.shader = preload("res://shaders/foyer_lamp.gdshader")
	lamp.set_shader_parameter("base",src.albedo_texture)
	desk.material_override = lamp
	var note: MeshInstance3D = level.get_node("Note")
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("c9ac86")
	paper.roughness = 0.88
	note.material_override = paper
	var script := Label3D.new()
	script.font = preload("res://fonts/MarckScript-Regular.ttf")
	script.font_size = 48
	script.pixel_size = 0.000265
	script.outline_size = 0
	script.modulate = Color("302421")
	script.shaded = true
	script.text = tr("FP_NOTE").replace("\\n","\n").replace("\n\n","\n")
	script.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	script.width = 984
	script.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	script.rotation = Vector3(-PI/2,-PI/2,0)
	script.position = Vector3(0.0,0.004,0)
	note.add_child(script)


func _lights(q: int) -> void:
	level.hall_lamp.light_color = Color(1.0,0.69,0.41)
	level.hall_lamp.omni_range = 5.9
	level.hall_lamp.light_size = 0.143
	level.hall_lamp.light_energy = 0.83
	level.hall_lamp.omni_attenuation = 0.79
	level.hall_lamp.light_volumetric_fog_energy = 0.26
	level.hall_lamp.position.y = 2.3
	level.candle_light.light_color = Color(1.0,0.574,0.241)
	level.candle_light.omni_range = 3.1
	level.candle_light.omni_attenuation = 0.8
	level.candle_light.light_size = 0.042
	level.candle_light.shadow_enabled = q >= 4
	level.candle_light.light_volumetric_fog_energy = 0.39
	flame = level.get_node("Flame")
	base_flame = flame.position
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.get_node("Candle").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lit = OmniLight3D.new()
	lit.position = Vector3(1.317,1.509,3.78)
	lit.omni_attenuation = 0.63
	lit.light_specular = 0.24
	lit.light_color = Color(1.0,0.552,0.243)
	lit.light_size = 0.125
	lit.omni_range = 2.7
	lit.light_volumetric_fog_energy = 0.17
	add_child(lit)
	beam = SpotLight3D.new()
	add_child(beam)
	beam.position = Vector3(0,2.18,5.78)
	beam.look_at(Vector3(-1.91,0.96,3.37))
	beam.spot_angle = 29
	beam.spot_angle_attenuation = 1.32
	beam.spot_range = 7.1
	beam.spot_attenuation = 0.79
	beam.light_color = Color(0.48,0.68,1.0)
	beam.light_energy = 3.1
	beam.shadow_enabled = q>=2
	beam.light_size = 0.09
	beam.light_volumetric_fog_energy = 0.69 if film else 0.36
	beam.light_projector = _pattern()
	spill = OmniLight3D.new()
	spill.position = Vector3(-0.52,1.82,4.67)
	spill.omni_range = 4.77
	spill.light_color = Color(0.42,0.59,0.9)
	spill.light_energy = 0.84
	spill.light_specular = 0.37
	spill.light_volumetric_fog_energy = 0.08
	add_child(spill)
	# Полоса холода со стороны зала читается на кромке проёма и на рамах.
	bounce = OmniLight3D.new()
	bounce.position = Vector3(-0.31,1.37,0.69)
	bounce.omni_range = 3.77
	bounce.light_color = Color(0.49,0.67,0.88)
	bounce.light_energy = 0.47
	bounce.light_specular = 0.52
	bounce.light_volumetric_fog_energy = 0.13
	add_child(bounce)


func _pattern() -> Texture2D:
	var im := Image.create(192,192,false,Image.FORMAT_L8)
	for y in 192:
		for x in 192:
			var u := x/192.0-0.5
			var v := y/192.0-0.5
			var k := (1.0-smoothstep(0.31,0.45,absf(u)))*(1.0-smoothstep(0.126,0.22,absf(v)))
			for side in [-1.0,1.0]:
				k *= 0.16+0.84*smoothstep(0.013,0.149,absf(fposmod(5.8*u+side*v*3.4,1.0)-0.5))
			im.set_pixel(x,y,Color(k,k,k))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func _process(delta: float) -> void:
	var p: Vector3 = level.player.global_position
	var near_hall := p.z > -6.2 and p.z < 6.25 and absf(p.x)<3.2 and p.y>=-0.2
	if visible != near_hall:
		visible = near_hall
		if not near_hall:
			foley.mix(0.0)
	if not near_hall:
		return
	bounce.light_energy = 0.47*smoothstep(-0.76,0.72,p.z)
	var t: float = level.time_now
	var target := clampf(level.hall_lamp.light_energy/0.83,0.0,1.0)
	power = move_toward(power,target,delta*12.0)
	lit.light_energy = 0.64*power
	shade.emission_energy_multiplier = 0.84*power
	lamp.set_shader_parameter("power",power)
	var flutter := sin(8.3*t+0.68*sin(3.9*t))*0.07+sin(19.8*t)*0.031+sin(2.73*t)*0.045
	flame.scale = Vector3(0.69,0.96+flutter*1.68,0.7)
	flame.position = base_flame + Vector3(0.006*sin(t*6.8),0.027*flutter,0.003*sin(t*4.72))
	flame.rotation.z = 1.53*flutter
	level.candle_light.light_energy = 0.56+flutter
	foley.mix(power)

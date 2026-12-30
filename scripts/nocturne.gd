extends Node
## Механизм детской шкатулки. Все анимации используют те же точки нажатия и оси,
## что и логика загадки в nursery.gd.
const MODEL = preload("res://models/nursery/nocturne.glb")
const SURFACE = preload("res://shaders/nocturne.gdshader")
const GRAIN = preload("res://textures/servant_wood_basecolor.jpg")
const FINISH := {"Gilt": 1, "Rosewood": 2, "Champleve": 0, "Porcelain": 4}
const PANES = preload("res://shaders/nocturne_window.gdshader")
const FACE = preload("res://models/nursery/dormer.png")
var window := ShaderMaterial.new()
var mistakes := 0
var haunting: Tween
var drum: Node3D
var left: Node3D
var right: Node3D
var keys: Array[Node3D] = []
var surfaces := {}
var strokes := {}
var power := 1.0
var moving: Tween
var angle := 0.0
var goal := 0.0


func setup(box: Node3D) -> void:
	window.shader = PANES
	window.set_shader_parameter("visage", FACE)
	window.set_shader_parameter("windows", Vector3.RIGHT)
	window.set_shader_parameter("reveal", 0.0)
	var model := MODEL.instantiate()
	for child in model.get_children():
		var part := child as MeshInstance3D
		if not part:
			continue
		var path := "LidHinge/Lid" if part.name == &"Lid" else String(part.name)
		var target := box.get_node_or_null(path) as MeshInstance3D
		if target:
			target.mesh = part.mesh
		else:
			part.owner = null
			part.reparent(box, false)
			target = part
		for i in target.mesh.get_surface_count():
			var label := target.mesh.surface_get_material(i).resource_name
			if label == "Windows":
				target.set_surface_override_material(i, window)
				continue
			var kind := 3 if label.begins_with("Enamel") else int(FINISH[label])
			if not surfaces.has(kind):
				var mat := ShaderMaterial.new()
				mat.shader = SURFACE
				mat.set_shader_parameter("grain", GRAIN)
				mat.set_shader_parameter("finish", kind)
				surfaces[kind] = mat
			target.set_surface_override_material(i, surfaces[kind])
	model.free()
	drum = box.get_node("Drum")
	left = box.get_node("WheelL")
	right = box.get_node("WheelR")
	for i in 5:
		keys.append(box.get_node("Key%d" % i))


func dim(value: float) -> void:
	if power == value:
		return
	power = value
	window.set_shader_parameter("lamp", value)
	for mat in surfaces.values():
		mat.set_shader_parameter("lamp", value)


func strike(k: int) -> void:
	if strokes.has(k) and strokes[k].is_valid():
		strokes[k].kill()
	var tw := create_tween()
	strokes[k] = tw
	tw.tween_property(keys[k], "position:y", 0.100, 0.06)
	tw.tween_property(keys[k], "position:y", 0.107, 0.12).set_trans(Tween.TRANS_SINE)
	advance(TAU / 14.0, 0.32)


func advance(step: float, seconds: float) -> void:
	if moving and moving.is_valid():
		moving.kill()
	goal += step
	moving = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	moving.tween_method(_rotate, angle, goal, seconds)


func _rotate(value: float) -> void:
	angle = value
	drum.rotation.x = angle
	left.rotation.y = angle * 1.6
	right.rotation.y = -angle * 1.6

## Сбой происходит только при неверном вводе, а не при каждой ноте фальшивого аккорда.
## Цикл: правое окно, левое, лицо в мансарде.
func wrong_note() -> void:
	mistakes += 1
	var step := mistakes % 3
	_dark_windows()
	var pane: Vector3 = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][step]
	haunting.tween_property(window, "shader_parameter/windows", pane, 0.08)
	haunting.tween_property(window, "shader_parameter/windows", pane * 0.3, 0.045)
	haunting.tween_property(window, "shader_parameter/windows", pane, 0.14)
	if step == 0:
		haunting.tween_interval(0.13)
		haunting.tween_property(window, "shader_parameter/windows", Vector3.ZERO, 0.11)
		haunting.tween_property(window, "shader_parameter/reveal", 1.0, 0.38).set_trans(Tween.TRANS_SINE)


func _dark_windows() -> void:
	if haunting and haunting.is_valid():
		haunting.kill()
	haunting = create_tween()
	haunting.tween_property(window, "shader_parameter/windows", Vector3.ZERO, 0.095)
	haunting.parallel().tween_property(window, "shader_parameter/reveal", 0.0, 0.095)


func restore_window() -> void:
	_dark_windows()
	haunting.tween_property(window, "shader_parameter/windows", Vector3.RIGHT, 0.3)


func fit_key(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var label := part.mesh.surface_get_material(i).resource_name
			part.set_surface_override_material(i, surfaces[FINISH[label]])
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

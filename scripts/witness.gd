extends Node3D
## Три постановочных снимка из игры. Последний меняется только вне кадра.
const STOCK = preload("res://shaders/f2_snapshot.gdshader")
const LOUPE = preload("res://shaders/f2_inspect.gdshader")
const PRINT_SIZE := Vector2(.464,.343)
const MOUNTS := [Vector3(.63,-1.8,-.055),Vector3(-.10,-1.72,.037),Vector3(-.96,-1.84,-.09)]
const IDS := ["f_print_past","f_print_dress","f_print_here"]
const ANSWERED := ["phone","dress","landing","touch"]
const NO_CALL := ["corridor","dress","landing_corridor","touch_corridor"]
const WALL_Z := -34.230  # лицевая сторона обоев на -34.2275

var level: Node
var prints: Array[MeshInstance3D] = []
var negatives: Array[Texture2D] = []
var viewer: CanvasLayer
var sheet: ColorRect
var prompt: Label
var seen: Array[bool] = [false,false,false]
var watching := -1
var watched := 0.
var changed := false
var inspect_id := -1

func setup(l: Node) -> void:
	set_process_input(false)
	level = l
	name = "WitnessPrints"
	# При старте с главы история звонка неизвестна. Выбираем кадр из коридора.
	var photos := ANSWERED if l.haunts.done.has("phone_answered") else NO_CALL
	for image in photos:
		negatives.append(load("res://textures/witness/%s.jpg" % image))
	var pin := StandardMaterial3D.new()
	pin.albedo_color = Color("955334")
	pin.metallic = .74
	pin.roughness = .37
	var tack := SphereMesh.new()
	tack.radius = .009
	tack.height = .011
	tack.radial_segments = 12
	tack.rings = 5
	var quad := QuadMesh.new()
	quad.size = PRINT_SIZE
	quad.subdivide_width = 12
	quad.subdivide_depth = 8
	for i in IDS.size():
		var pos: Vector3 = MOUNTS[i]
		var print_mesh := MeshInstance3D.new()
		add_child(print_mesh)
		print_mesh.name = photos[i]
		print_mesh.visible = i != 2
		print_mesh.position = Vector3(pos.x,pos.y,WALL_Z)
		print_mesh.rotation = Vector3(0,PI,pos.z)
		print_mesh.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = STOCK
		mat.set_shader_parameter("serial",float(i))
		mat.set_shader_parameter("exposure",negatives[i])
		print_mesh.material_override = mat
		prints.append(print_mesh)
		var stud := MeshInstance3D.new()
		stud.mesh = tack
		stud.material_override = pin
		stud.rotation.x = PI/2
		stud.position = Vector3(.017*(i-1),.163,.003)
		print_mesh.add_child(stud)
		level.targets.append({"id":IDS[i],"pos":print_mesh.global_position,"dist":1.72,"th":.32})
		level.extra_hints[IDS[i]] = "E — Examine photo" if _english() else "E — Рассмотреть снимок"

func _english() -> bool:
	return TranslationServer.get_locale().begins_with("en")

func available(id: String) -> bool:
	var i := IDS.find(id)
	if i < 0 or not prints[i].is_visible_in_tree() or inspect_id >= 0: return false
	var eye: Vector3 = level.player.cam.global_position
	if eye.z > WALL_Z-.05 or eye.z < -36.73 or eye.distance_squared_to(prints[i].global_position) > 1.72*1.72: return false
	var dir: Vector3 = level.player.forward()
	if dir.z < .24: return false
	var hit := eye + dir*((WALL_Z-eye.z)/dir.z)
	var at := prints[i].to_local(hit)
	return absf(at.x) < .26 and absf(at.y) < .205

func _viewer() -> void:
	viewer = CanvasLayer.new()
	viewer.layer = 4
	add_child(viewer)
	var shade := ColorRect.new()
	shade.color = Color(.004,.006,.009,.975)
	viewer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet = ColorRect.new()
	viewer.add_child(sheet)
	var mat := ShaderMaterial.new()
	mat.shader = LOUPE
	mat.set_shader_parameter("linear_canvas",get_viewport().use_hdr_2d)
	sheet.material = mat
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_font_override("font",preload("res://scripts/fonts.gd").UI)
	prompt.add_theme_color_override("font_color",Color("cebea1"))
	viewer.add_child(prompt)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var area := get_viewport().get_visible_rect().size
	sheet.size = PRINT_SIZE * minf(.89*area.x/PRINT_SIZE.x,.807*area.y/PRINT_SIZE.y)
	sheet.pivot_offset = .5*sheet.size
	sheet.position = area*Vector2(.5,.465)-sheet.pivot_offset
	prompt.position = Vector2(0,area.y*.90)
	prompt.size = Vector2(area.x,area.y*.072)
	prompt.add_theme_font_size_override("font_size",clampi(roundi(area.y*.029),15,36))

func inspect(id: String) -> void:
	if not available(id) or level.busy or level.player.frozen or level.inv.is_open: return
	inspect_id = IDS.find(id)
	if not viewer: _viewer()
	level.busy = true
	level.player.frozen = true
	level.hint_label.text = ""
	sheet.material.set_shader_parameter("serial",float(inspect_id))
	sheet.material.set_shader_parameter("exposure",prints[inspect_id].material_override.get_shader_parameter("exposure"))
	sheet.rotation = MOUNTS[inspect_id].z*.23
	prompt.text = "E  /  Esc   ·   Close" if _english() else "E  /  Esc   ·   Закрыть"
	viewer.show()
	set_process_input(true)
	sheet.scale = Vector2.ONE*.94
	create_tween().tween_property(sheet,"scale",Vector2.ONE,.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	level._sfx("living/paper0",-13.,.93)
	_remember(inspect_id)

func _remember(i: int) -> void:
	if seen[i]: return
	seen[i] = true
	# Пока игрок смотрит на третий снимок, стена за его спиной ещё вне кадра.
	if i == 2:
		level.floor2.look.leave_handprints()

func _input(event: InputEvent) -> void:
	if inspect_id < 0: return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_E,KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if inspect_id < 0: return
	set_process_input(false)
	viewer.hide()
	inspect_id = -1
	level.player.frozen = false
	level.busy = false

func _process(delta: float) -> void:
	if level.phase != "floor2":
		close()
		return
	if changed: return
	if level.busy or level.player.frozen or level.inv.is_open or not is_visible_in_tree():
		watched = 0.
		return
	var cam: Camera3D = level.player.cam
	var last := prints[2]
	if not (seen[0] and seen[1]) or (last.visible and not seen[2]):
		# Засчитываем и внимательный взгляд без нажатия E, в любом порядке.
		var focus := -1
		for i in prints.size():
			if not seen[i] and available(IDS[i]) and cam.is_position_in_frustum(prints[i].global_position):
				focus = i
				break
		if focus != watching:
			watching = focus
			watched = 0.
		if focus >= 0:
			watched += delta
			if watched >= .85: _remember(focus)
		return

	# До первого появления из кадра должна уйти вся стена со снимками.
	var bounds := last.global_transform * last.get_aabb()
	if not last.visible:
		for photo in prints:
			bounds = bounds.merge(photo.global_transform * photo.get_aabb())
	if not _outside_view(cam,bounds.grow(.035)): return
	var nearby := cam.global_position.distance_squared_to(last.global_position) < 16.
	if not last.visible:
		last.show()
		if nearby:
			level._sfx3d("living/switch",last.global_position,-12.,1.15)
			level._sfx3d("living/paper1",last.global_position,-10.,.96)
		return

	changed = true
	last.material_override.set_shader_parameter("exposure",negatives[3])
	if nearby:
		level._sfx3d("living/paper1",last.global_position,-9.,.86)
		level._sfx3d("living/breath1",cam.global_position + cam.global_basis.z*.54 + cam.global_basis.x*.22,-10.,.86)
		level.floor2.look.lamps[1].dip = .46

func _outside_view(cam: Camera3D, bounds: AABB) -> bool:
	for plane in cam.get_frustum():
		if plane.is_point_over(bounds.get_support(-plane.normal)): return true
	return false

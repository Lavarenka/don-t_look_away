extends Node3D
## Тайник за картиной в спальне Веры: картина упала (vera_call.gd) — за ней в стене старый шкафчик:
## наличник с профилем, две филёнчатые дверцы на кованых петлях-стрелах, три накладки — и на каждой
## навесной замок. Модель — models/bedroom/vera_safe.glb (tools/blender/make_vera_safe.py).
##
## Мини-игра «поймай щелчок» (шпилькой-невидимкой, крупным планом):
##   мышь влево-вправо — шпилька ходит в скважине, как стрелка; где-то спрятано «нужное место».
##   Чем ближе к нему — тем чаще и громче тикают штифты и дрожит шпилька. Попал — отчётливый щелчок,
##   шпилька вздрагивает: жми ЛКМ (или E / пробел; пока не затих щелчок) — личинка проворачивается,
##   дужка выскакивает, замок падает на пол, накладка откидывается — камера к следующему замку.
##   Нажал мимо — шпилька срывается с дребезгом, «нужное место» чуть сдвигается, а изнутри бьют
##   в дверцу. ПКМ — отойти (открытые замки так и остаются открытыми).
## «Последняя ошибка» — верный клик на третьем замке запускает удар без анимации открытия.
## Затем падение на спину, захват ног, Вера у свечи и три щелчка снаружи.
## HOUSE_ENDING = false — без скримера: три замка — и дверцы открываются (_open → _on_open).
## Прежний тайник (простые дверцы, «держи ЛКМ», обманка) — scripts/vera_safe_v10.gd,
## переключатель SAFE_V2 в vera_call.gd.

const HOUSE_ENDING := true            ## false — без скримера: три замка — и тайник открыт
const WIN := [0.07, 0.06, 0.034]      ## «нужное место» шпильки у замков 1..3: ± рад
const GRACE := [.5, .5, .32]         ## время подтверждения после щелчка, по замкам
const NEAR := 0.4                    ## ближе этого (рад) к нужному месту штифты тикают чаще и громче
const CAM_D := 0.15                  ## камера — на таком расстоянии от скважины
const LAMP_E := 0.75                 ## свеча у замка (крупный план)
const GLINT_LAYER := 1 << 17         ## замки, накладки, шпилька: их одних подсвечивает «блик» у камеры
const MODEL := "res://models/bedroom/vera_safe.glb"
const MODEL_SIZE := Vector2(0.4, 0.45)   ## проём модели (м)
const MENU := "res://scenes/menu.tscn"
const VENEER := preload("res://shaders/veneer.gdshader")
const METAL := preload("res://shaders/old_metal.gdshader")

var L: Node
var R: Node
var normal := Vector3.BACK  ## из стены в комнату
var size := Vector2(0.3, 0.38)
var model: Node3D
var leaves: Array[Node3D] = []        ## петли дверец (крутятся по y); мета "sgn": −1 левая, +1 правая
var locks: Array[Dictionary] = []     ## замки сверху вниз: root, body, plug (личинка), shackle (дужка), hasp (накладка)
var pick_mesh: Node3D
var opened := false
var _lock := 0                        ## сколько замков уже открыто = какой сейчас (с нуля)
var _scared := false
var _target: Dictionary

# мини-игра
var _on := false
var _busy := false          ## скример / переходы — ввод не принимается
var cam: Camera3D
var _old_cam: Camera3D
var _cam_base := Vector3.ZERO
var _cam_look := Vector3.ZERO
var pick: Node3D            ## шпилька: корень — в скважине текущего замка (крутится вместе с личинкой)
var pick_arm: Node3D        ## …а сама она — на _ang вокруг оси скважины
var _ang := 0.0             ## шпилька, рад (−1.3..1.3)
var _sweet := 0.0           ## нужное место
var _in_win := false
var _grace := 0.0
var _near := 0.0
var _jolt := 0.0
var _lockout := 0.0
var _tick_t := 0.0
var _nudge_tw: Tween
var ui: CanvasLayer
var black: ColorRect
var help: Label
var lamp: OmniLight3D
var glint: OmniLight3D       ## блик на металле — только слой GLINT_LAYER (дерево от него не бликует)


## center — середина стены за картиной, n — нормаль из стены, s — размер картины (ш×в)
func setup(level: Node, room: Node, center: Vector3, n: Vector3, s: Vector2) -> void:
	L = level
	R = room
	normal = n.normalized()
	size = Vector2(clampf(s.x * 0.72, 0.18, 0.4), clampf(s.y * 0.72, 0.22, 0.45))
	L.add_child(self)
	global_position = center + normal * 0.004
	look_at(global_position + normal, Vector3.UP)      # -Z узла — из стены (в комнату)
	rotate_object_local(Vector3.UP, PI)                 # +Z — в комнату
	_build()
	visible = false                                     # пока картина висит — шкафчика не видно (vera_call._fall)


func _build() -> void:
	model = (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	model.scale = Vector3.ONE * minf(size.x / MODEL_SIZE.x, size.y / MODEL_SIZE.y)
	model.position = Vector3(0, 0, -0.003)              # задний край наличника — к самой стене
	_materials()
	for nm in ["HingeL", "HingeR"]:
		var h := model.find_child(nm, true, false) as Node3D
		h.set_meta("sgn", -1.0 if nm == "HingeL" else 1.0)
		leaves.append(h)
	for i in 3:
		var root := model.find_child("Lock%d" % (i + 1), true, false) as Node3D
		locks.append({
			"root": root,
			"body": root.find_child("Lock%dBody" % (i + 1), true, false),
			"plug": root.find_child("Lock%dPlug" % (i + 1), true, false),
			"shackle": root.find_child("Lock%dShackle" % (i + 1), true, false),
			"hasp": model.find_child("Hasp%d" % (i + 1), true, false),
		})
	pick_mesh = model.find_child("Pick", true, false) as Node3D
	pick_mesh.visible = false
	var shiny: Array[Node] = [pick_mesh]
	for lk in locks:
		shiny.append(lk["root"])
		shiny.append(lk["hasp"])
	for n in shiny:
		if n == null:
			continue
		for mi in [n] + n.find_children("*", "MeshInstance3D", true, false):
			if mi is MeshInstance3D:
				(mi as MeshInstance3D).layers |= GLINT_LAYER


## Материалы по именам из Blender: дерево — шпон под старым лаком (veneer.gdshader), железо, латунь,
## сталь, шпилька — old_metal.gdshader (потемнело, ржавчина/патина пятнами, рёбра затёрты до блеска).
func _materials() -> void:
	var wood := ShaderMaterial.new()
	wood.shader = VENEER
	wood.set_shader_parameter("wood_a", Color(0.2, 0.1, 0.05))
	wood.set_shader_parameter("wood_b", Color(0.07, 0.035, 0.018))
	wood.set_shader_parameter("grain_scale", 2.4)
	wood.set_shader_parameter("clearcoat_k", 0.35)          # лак старый, мутный
	wood.set_shader_parameter("rough_k", 1.8)
	wood.set_shader_parameter("age", 0.85)
	wood.set_shader_parameter("seed", 3.7)
	wood.set_shader_parameter("floor_y", -100.0)
	var M := {
		"Wood": wood,
		"Iron": _metal(Color(0.07, 0.066, 0.062), Color(0.3, 0.29, 0.28), Color(0.15, 0.065, 0.028), 0.8, 0.55, 0.35, 0.45, 110.0),
		"Brass": _metal(Color(0.3, 0.215, 0.085), Color(0.72, 0.55, 0.28), Color(0.065, 0.06, 0.035), 1.0, 0.4, 0.22, 0.7, 80.0),
		"Steel": _metal(Color(0.26, 0.26, 0.27), Color(0.58, 0.58, 0.6), Color(0.16, 0.075, 0.035), 1.0, 0.36, 0.2, 0.55, 140.0),
		"Pin": _metal(Color(0.03, 0.028, 0.026), Color(0.38, 0.38, 0.4), Color(0.15, 0.08, 0.04), 0.7, 0.32, 0.1, 0.85, 140.0),
	}
	var kh := StandardMaterial3D.new()
	kh.albedo_color = Color(0, 0, 0)
	kh.roughness = 1.0
	M["Keyhole"] = kh
	var vd := StandardMaterial3D.new()                  # темнота внутри — без света вообще
	vd.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vd.albedo_color = Color(0, 0, 0)
	M["Void"] = vd
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			var nm := src.resource_name if src else ""
			if M.has(nm):
				m.set_surface_override_material(i, M[nm])


func _metal(base: Color, worn: Color, rust_c: Color, met: float, rough: float, rust: float, wear: float, sc: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = METAL
	m.set_shader_parameter("base_col", base)
	m.set_shader_parameter("worn_col", worn)
	m.set_shader_parameter("rust_col", rust_c)
	m.set_shader_parameter("metal", met)
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("rust", rust)
	m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("scale", sc)
	m.set_shader_parameter("seed", randf() * 50.0)
	return m


## Скважина текущего замка (звуки, камера).
func plate_pos() -> Vector3:
	return (locks[mini(_lock, locks.size() - 1)]["plug"] as Node3D).global_position


## Картина упала — тайник виден: цель для E.
func reveal() -> void:
	visible = true
	if HOUSE_ENDING:                                   # модели финала грузятся в фоне, пока игрок идёт к замку
		for r in [REMY, HOUSE]:
			ResourceLoader.load_threaded_request(r)
		_warm = true
	R._target("v_safe", global_position + normal * 0.03, "BR_SAFE3", 0.35, 1.8)
	for t in L.targets:
		if t.get("id") == "v_safe":
			_target = t


func can_use() -> bool:
	return not opened and not _on


func interact() -> void:
	if opened or _on:
		return
	if not L.inv.has("v_hairpin"):
		L._sfx3d("lock_jam", plate_pos(), -10.0, 1.1, true)
		L._say("BR_SAFE_LOCK", 2.2)
		return
	_start()


# ---------------------------------------------------------------- мини-игра
func _start() -> void:
	_on = true
	_busy = true
	L.busy = true
	var p = L.player
	p.frozen = true
	_old_cam = p.cam
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.near = 0.01
	cam.cull_mask = _old_cam.cull_mask & ~(1 << 12)  # как у игрока (тело для зеркал не видно) и без свечи в руке
	L.add_child(cam)
	_cam_to(_lock)
	var held = R.get("held")
	if held is Node3D:
		(held as Node3D).visible = false              # свеча в руке — у самого замка: светит лампа ниже
	lamp = OmniLight3D.new()                       # тёплый свет свечи в руке — на замок, сбоку: видна фактура
	lamp.light_color = Color(1.0, 0.66, 0.36)
	lamp.light_energy = LAMP_E
	lamp.omni_range = 1.6
	lamp.omni_attenuation = 1.0
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.02
	cam.add_child(lamp)
	lamp.light_specular = 0.35
	lamp.position = Vector3(0.3, 0.1, 0.05)            # сбоку: блик лака — за краем кадра, видна фактура
	glint = OmniLight3D.new()                          # у самой камеры: металл блестит лицом к нам
	glint.light_color = Color(1.0, 0.75, 0.48)
	glint.light_energy = 0.03
	glint.light_specular = 2.5
	glint.omni_range = 0.8
	glint.light_cull_mask = GLINT_LAYER
	cam.add_child(glint)
	glint.position = Vector3(-0.05, 0.08, 0.08)
	_make_ui()
	black.color.a = 1.0
	cam.make_current()
	_make_pick()
	_attach_pick(_lock)
	_new_sweet()
	if HOUSE_ENDING and not _scared:
		await _prewarm()                              # пока экран чёрный — финал рисуется один раз заранее
	create_tween().tween_property(black, "color:a", 0.0, 0.35)
	L._sfx3d("lock_tick", plate_pos(), -8.0, 0.8, true)
	await get_tree().create_timer(0.35).timeout
	_busy = false


func _stop() -> void:
	_busy = true
	var tw := create_tween()
	tw.tween_property(black, "color:a", 1.0, 0.25)
	await tw.finished
	if is_instance_valid(pick):
		pick.hide()
	var held = R.get("held")
	if held is Node3D:
		(held as Node3D).visible = true
	cam.queue_free()
	_old_cam.make_current()
	L.player.frozen = false
	L.busy = false
	_on = false
	var fading_ui := ui
	var tw2 := create_tween()
	tw2.tween_property(black, "color:a", 0.0, 0.3)
	await tw2.finished
	fading_ui.queue_free()


func _make_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 50
	L.add_child(ui)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	help = Label.new()
	help.text = tr("LP_HELP2")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_top = -60
	help.offset_bottom = -24
	help.modulate = Color(0.85, 0.8, 0.7, 0.8)
	help.add_theme_font_size_override("font_size", 18)
	ui.add_child(help)


## Камера крупного плана — перед скважиной замка i, чуть снизу.
func _cam_spot(i: int) -> Array:
	var kh: Vector3 = (locks[i]["plug"] as Node3D).global_position
	return [kh + normal * CAM_D + Vector3.DOWN * 0.02, kh]


func _cam_to(i: int) -> void:
	var s := _cam_spot(i)
	_cam_base = s[0]
	_cam_look = s[1]
	cam.global_position = _cam_base
	cam.look_at(_cam_look, Vector3.UP)


## Камера плавно переезжает к замку i.
func _glide_to(i: int) -> void:
	var a0 := cam.global_position
	var l0 := _cam_look
	var s := _cam_spot(i)
	var t := 0.0
	while t < 0.6:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := _smooth(minf(t / 0.6, 1.0))
		cam.global_position = a0.lerp(s[0], k)
		cam.look_at(l0.lerp(s[1], k), Vector3.UP)
	_cam_base = s[0]
	_cam_look = s[1]


## Лёгкий толчок камеры (щелчок, срыв, удар изнутри) — и обратно.
func _nudge(amp: float) -> void:
	if not is_instance_valid(cam) or _scared:
		return
	cam.global_position = _cam_base + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-0.3, 1.0)) * amp
	if _nudge_tw and _nudge_tw.is_valid():
		_nudge_tw.kill()
	_nudge_tw = create_tween()
	_nudge_tw.tween_property(cam, "global_position", _cam_base, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Шпилька (невидимка из модели): корень — в скважине, «рука» крутится вокруг оси скважины.
func _make_pick() -> void:
	if is_instance_valid(pick):
		return
	pick = Node3D.new()
	pick_arm = Node3D.new()
	pick.add_child(pick_arm)
	add_child(pick)
	pick_mesh.reparent(pick_arm, false)
	pick_mesh.transform = Transform3D.IDENTITY
	pick_mesh.visible = true


func _attach_pick(i: int) -> void:
	var plug := locks[i]["plug"] as Node3D
	if pick.get_parent() != plug:
		pick.reparent(plug, false)
	pick.transform = Transform3D.IDENTITY
	pick.visible = true


func _new_sweet() -> void:
	_sweet = randf_range(-1.05, 1.05)
	while absf(_sweet - _ang) < 0.45:
		_sweet = randf_range(-1.05, 1.05)
	_in_win = false
	_grace = 0.0


func _input(e: InputEvent) -> void:
	if not _on:
		return
	get_viewport().set_input_as_handled()
	if _busy:
		return
	if e is InputEventMouseMotion:
		var old := _ang
		_ang = clampf(_ang + e.relative.x * 0.004, -1.3, 1.3)
		_moved(old, _ang)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_try()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_stop()
	elif e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode == KEY_E or e.physical_keycode == KEY_SPACE):
		_try()


## Шпилька сдвинулась: тиканье штифтов (чем ближе к нужному месту — тем чаще и громче) и щелчок,
## когда попала (или проскочила его за одно движение).
func _moved(old: float, now: float) -> void:
	var w: float = WIN[mini(_lock, 2)]
	var d0 := old - _sweet
	var d1 := now - _sweet
	var near := clampf(1.0 - absf(d1) / NEAR, 0.0, 1.0)
	_tick_t += absf(now - old)
	if _tick_t > lerpf(0.11, 0.045, near):
		_tick_t = 0.0
		L._sfx3d("lock_tick", plate_pos(), lerpf(-26.0, -13.0, near), randf_range(0.92, 1.08) * lerpf(1.0, 1.22, near), true)
	var crossed := signf(d0) != signf(d1) and absf(d0) < .3
	if _lock == 2:
		crossed = crossed and absf(d1) <= .08
	if not _in_win and (absf(d1) <= w or crossed):
		_in_win = true
		_click()
	elif _in_win and absf(d1) > w * 2.2:
		_in_win = false


## Поймал: отчётливый щелчок, шпилька и личинка вздрагивают.
func _click() -> void:
	_grace = GRACE[_lock]
	_jolt = 0.07
	L._sfx3d("lock_click", plate_pos(), -3.0, randf_range(0.95, 1.06), true)
	var pl := locks[_lock]["plug"] as Node3D
	var tw := create_tween()
	tw.tween_property(pl, "rotation:z", -0.07, 0.03)
	tw.tween_property(pl, "rotation:z", 0.0, 0.12)
	_nudge(0.0012)


func _try() -> void:
	if _lockout > 0.0:
		return
	if _grace > 0.0:
		_unlock()
	else:
		_jam()


## Промах выдаёт только механический дребезг.
func _jam() -> void:
	_lockout = 0.5
	_in_win = false
	L._sfx3d("lock_jam", plate_pos(), -4.0, randf_range(0.92, 1.08), true)
	var slip := randf_range(0.22, 0.38) * (1.0 if randf() < 0.5 else -1.0)
	create_tween().tween_property(self, "_ang", clampf(_ang + slip, -1.3, 1.3), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sweet = clampf(_sweet + randf_range(-0.15, 0.15), -1.1, 1.1)
	var pl := locks[_lock]["plug"] as Node3D
	var tw := create_tween()
	for k in 4:
		tw.tween_property(pl, "rotation:z", randf_range(-0.06, 0.06), 0.025)
	tw.tween_property(pl, "rotation:z", 0.0, 0.05)
	_nudge(0.002)


## На последнем замке нет lock_turn, lock_pop и предварительной задержки.
func _unlock() -> void:
	_busy = true
	_in_win = false
	_grace = 0.0
	var i := _lock
	if HOUSE_ENDING and i == locks.size() - 1:
		_scared = true
		opened = true
		_lock += 1
		_last_mistake()
		return
	var lk: Dictionary = locks[i]
	var kh := plate_pos()
	var plug := lk["plug"] as Node3D
	var sh := lk["shackle"] as Node3D
	L._sfx3d("lock_turn", kh, -1.0, randf_range(0.95, 1.05), true)
	var turn := .21
	create_tween().tween_property(plug, "rotation:z", -PI / 2, turn).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(turn).timeout
	L._sfx3d("lock_pop", kh, -3.0, randf_range(0.95, 1.05), true)
	create_tween().tween_property(sh, "position:y", sh.position.y + 0.011, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lock += 1
	var root := lk["root"] as Node3D
	var tb := create_tween()                             # замок осел на пробое
	tb.tween_property(root, "position:y", root.position.y - 0.0025, 0.05)
	_nudge(0.0015)
	await get_tree().create_timer(0.2).timeout
	await _take_off(i)
	if _lock >= locks.size():
		_open()
		return
	await _glide_to(_lock)
	_attach_pick(_lock)
	pick.position.z = 0.025
	var ti := create_tween()
	ti.tween_property(pick, "position:z", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	L._sfx3d("lock_tick", plate_pos(), -10.0, 0.75, true)
	await ti.finished
	_new_sweet()
	_busy = false


## Открытый замок снимается: шпильку — из скважины, дужку — в сторону, замок соскальзывает с пробоя
## и падает на пол; накладка откидывается.
func _take_off(i: int) -> void:
	var lk: Dictionary = locks[i]
	var root := lk["root"] as Node3D
	var sh := lk["shackle"] as Node3D
	var hasp := lk["hasp"] as Node3D
	var tp := create_tween()
	tp.tween_property(pick, "position:z", 0.025, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tp.finished
	if lk.get("gone", false):
		return
	pick.visible = false
	create_tween().tween_property(sh, "rotation:y", 1.5, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.13).timeout
	if lk.get("gone", false):
		return
	_drop(lk)
	await get_tree().create_timer(0.12).timeout
	if hasp:
		L._sfx3d("creak", hasp.global_position, -14.0, 2.2, true)
		var th := create_tween()
		th.tween_property(hasp, "rotation:y", -1.95, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await th.finished


## Замок падает с пробоя: чуть вперёд и вниз, кувыркаясь; лёг на пол (или на тумбу) — звон.
func _drop(lk: Dictionary) -> void:
	lk["gone"] = true
	var root := lk["root"] as Node3D
	root.reparent(L, true)
	var p0 := root.global_position
	var b0 := root.global_basis
	var sc := b0.get_scale()
	var floor_y: float = L.player.global_position.y
	var q := PhysicsRayQueryParameters3D.create(p0 + normal * 0.06, p0 + normal * 0.06 + Vector3.DOWN * 4.0)
	q.exclude = [L.player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		floor_y = (hit["position"] as Vector3).y
	var h := maxf(p0.y - floor_y, 0.05)
	var sec := sqrt(2.0 * h / 9.8)
	var spin := Vector3(randf_range(4.0, 7.0), randf_range(-3.0, 3.0), randf_range(-5.0, 5.0))
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		if not is_instance_valid(root):
			return
		t = minf(t + get_process_delta_time(), sec)
		root.global_position = p0 + normal * (0.1 * t / sec) + Vector3.DOWN * 4.9 * t * t
		root.global_basis = b0 * Basis.from_euler(spin * t)
	L._sfx3d("lock_drop", root.global_position, -1.0, randf_range(0.92, 1.08), true)
	var rest := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2)   # лёг на спину, скважиной вверх
	root.global_transform = Transform3D(rest.scaled(sc), Vector3(root.global_position.x, floor_y + 0.0075 * sc.x, root.global_position.z))


## Дверцы распахнулись — оставшиеся замки срывает с пробоев: летят в комнату; накладки болтаются.
func _burst_locks() -> void:
	for lk in locks:
		var hp := lk["hasp"] as Node3D
		if hp:
			create_tween().tween_property(hp, "rotation:y", randf_range(-2.4, -1.6), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if lk.get("gone", false):
			continue
		lk["gone"] = true
		var root := lk["root"] as Node3D
		root.reparent(L, true)
		var side := normal.cross(Vector3.UP).normalized()
		var v := normal * 1.35 + Vector3.DOWN * 1.35 + side * 1.7
		_fling(root, v, Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14)), 0.7)


func _fling(n: Node3D, v: Vector3, spin: Vector3, sec: float) -> void:
	var p0 := n.global_position
	var b0 := n.global_basis
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		if not is_instance_valid(n):
			return
		t += get_process_delta_time()
		n.global_position = p0 + v * t + Vector3.DOWN * 4.9 * t * t
		n.global_basis = b0 * Basis.from_euler(spin * t)
	n.visible = false


func _process(delta: float) -> void:
	# фоновая подготовка финала: по одному куску за кадр, когда модели догрузились (не во время мини-игры)
	if _warm and _prep_step < 4 and not _on:
		var waiting_for := HOUSE if _prep_step == 1 else REMY
		if _prep_step in [0, 2] or ResourceLoader.load_threaded_get_status(waiting_for) == ResourceLoader.THREAD_LOAD_LOADED:
			_prep_next()
	_tt += delta
	if _scared or not _on or not is_instance_valid(pick_arm):
		return
	if is_instance_valid(lamp) and not _scared:            # свеча в руке подрагивает
		lamp.light_energy = LAMP_E * (0.86 + 0.08 * sin(_tt * 11.0) * sin(_tt * 7.3 + 1.0) + randf() * 0.05)
	var off := absf(_ang - _sweet)
	_near = clampf(1.0 - off / NEAR, 0.0, 1.0)
	_jolt = move_toward(_jolt, 0.0, delta * 0.45)
	pick_arm.rotation.z = _ang + sin(_tt * 53.0) * 0.007 * _near * _near + _jolt * sin(_tt * 85.0)
	if _busy:
		return
	if _in_win and off <= WIN[mini(_lock, 2)]:
		_grace = GRACE[_lock]
	else:
		_grace = maxf(_grace - delta, 0.0)
	_lockout = maxf(_lockout - delta, 0.0)


## Модели и звуки готовятся, пока игрок идёт к тайнику.
## Перед мини-игрой модели один раз выводятся под чёрной шторкой.
const REMY := "res://models/player/remy.fbx"
const HOUSE := "res://scenes/house_entity.tscn"
var _warm := false
var _prep_step := 0
var _tt := 0.0
var _hole := Vector3.ZERO
var house: Node3D
var cold: OmniLight3D
var mask_light: OmniLight3D

func _prepare_ending() -> void:
	while _prep_step < 4:
		_prep_next()


## Загрузку, инициализацию скелетов и освещения разнесли по кадрам.
func _prep_next() -> void:
	_hole = global_position + normal * 0.01
	match _prep_step:
		0:
			for n in SOUNDS:
				L._stream(n)
		1:
			var resource: Resource = ResourceLoader.load_threaded_get(HOUSE) if _warm else load(HOUSE)
			house = (resource as PackedScene).instantiate()
			house.hide()
			L.add_child(house)
			house.prepare_grab(_hole, normal)
		2:
			cold = OmniLight3D.new()
			cold.light_color = Color(.65, .79, 1.0)
			cold.omni_range = .86
			cold.light_specular = .4
			cold.hide()
			L.add_child(cold)
			mask_light = OmniLight3D.new()
			mask_light.light_color = Color(1.0, .31, .15)
			mask_light.light_energy = .128
			mask_light.omni_range = .54
			mask_light.light_specular = .14
			mask_light.hide()
			L.add_child(mask_light)
		3:
			_stage_cast()
	_prep_step += 1

const SOUNDS := ["scream_cabinet", "cabinet_bang", "thump", "breath_dark", "scratch",
	"drag", "drone", "creak", "lock_tick", "lock_click", "lock_turn", "lock_pop", "lock_drop", "lock_jam"]
const BOLT := preload("res://audio/lock_click.wav")
const FALL := preload("res://audio/foyer/fall.wav")
const FLOOR_Y := -3.4
const ANKLES := 1.52
const YANK := 1.79
const TURN := 2.18
const CANDLE := 2.22
const CUT := 3.18
var _hips_rest: Vector3
var _legs: Node3D
var _sk: Skeleton3D
var _joints: Array[PackedInt32Array] = []
var _ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _vera: Node3D
var _wax: Node3D
var _glow: OmniLight3D
var _room_light: OmniLight3D
var _basis: Basis
var _origin: Vector3


## Локальные метры от пола под дверцами, +Z в комнату.
func _at(x: float, y: float, z: float) -> Vector3:
	return _origin + _basis * Vector3(x, y, z)


func _stage_cast() -> void:
	_origin = Vector3(_hole.x, FLOOR_Y, _hole.z)
	_basis = global_basis.orthonormalized()
	var resource: Resource = ResourceLoader.load_threaded_get(REMY) if _warm else load(REMY)
	_legs = (resource as PackedScene).instantiate()
	_legs.hide()
	L.add_child(_legs)
	for m: MeshInstance3D in _legs.find_children("*", "MeshInstance3D", true, false):
		m.visible = m.name in ["Bottoms", "Shoes", "Body", "Tops"]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 1.0
		if m.name in ["Shoes", "Bottoms"]:
			var source := m.get_active_material(0) as BaseMaterial3D
			if source:
				var cloth := source.duplicate() as BaseMaterial3D
				cloth.albedo_color *= Color(.52, .5, .47) if m.name == "Shoes" else Color(.8, .77, .76)
				m.material_override = cloth
	_sk = _legs.get_node("Skeleton3D")
	_sk.reset_bone_poses()
	_hips_rest = _legs.to_local(_sk.to_global(_sk.get_bone_global_rest(_sk.find_bone("mixamorig_Hips")).origin))
	_sk.set_bone_pose_scale(_sk.find_bone("mixamorig_Neck"), Vector3.ONE * .001)
	for side in ["Left", "Right"]:
		var chain := PackedInt32Array()
		for part in ["UpLeg", "Leg", "Foot"]:
			chain.append(_sk.find_bone("mixamorig_" + side + part))
		_joints.append(chain)
	_vera = preload("res://scripts/vera.gd").new()
	_vera.hide()
	L.add_child(_vera)
	_vera.global_position = _at(1.56, .008, 2.39)
	_vera.freeze("idle", .48)
	_vera.set_dread(.54)
	_wax = (load("res://models/bedroom/vera_candle.glb") as PackedScene).instantiate()
	_wax.hide()
	L.add_child(_wax)
	var flame := R.floor_flame.duplicate() as MeshInstance3D
	_wax.add_child(flame)
	flame.layers = 1
	flame.show()
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, .59, .26)
	_glow.omni_range = 3.35
	_glow.omni_attenuation = 1.25
	_wax.add_child(_glow)
	_glow.position = Vector3(.0, .215, .0)
	_room_light = OmniLight3D.new()
	_room_light.hide()
	L.add_child(_room_light)
	_room_light.omni_range = 4.6
	_room_light.light_color = Color(.55, .7, 1.)
	_room_light.light_specular = .0


## Камера движется независимо от бёдер. Ступни и пальцы Дома используют одни и те же цели.
func _pose_legs(t: float, pull: float, lift: float) -> void:
	var crawl := smoothstep(.77, 1.05, t) + smoothstep(1.12, 1.4, t)
	var reach := smoothstep(ANKLES - .03, 1.76, t)
	var hip := _at(.015 * sin(t * 11.), .151 + .84 * lift, 1.91 + crawl * .172 - pull * 1.76)
	var base := _basis * Basis(Vector3.RIGHT, PI / 2.) * Basis(Vector3.UP, PI)
	var b := base.scaled(Vector3.ONE * .46)
	_legs.global_transform = Transform3D(b, hip - b * _hips_rest)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var chain := _joints[i]
		var kick := sin(t * 12.0 + i * PI) * (1.0 - reach)
		var knee := .48 + .24 * kick - .28 * reach
		var lateral := sx * (.198 + .082 * (1.0 - reach))
		var ankle := _at(lateral, .16 + .16 * maxf(kick, .0) + .31 * reach + 1.22 * lift,
			1.241 + crawl * .15 + .055 * kick - pull * 1.50 - .051 * reach)
		_ankles[i] = ankle
		var a := _sk.get_bone_global_rest(chain[0]).origin
		var target := _sk.to_local(ankle)
		var axis := (target - a).normalized()
		var pole := _sk.global_basis.orthonormalized().inverse() * (_basis * Vector3(-sx * .2, 1., 0.))
		var length := _sk.get_bone_global_rest(chain[1]).origin.distance_to(a)
		var mid := (a + target) * .5 + pole.slide(axis).normalized() * maxf(knee * .54, sqrt(maxf(.0, length * length - a.distance_squared_to(target) * .25)))
		for j in 2:
			var bone := _sk.get_bone_global_rest(chain[j])
			var dir := _sk.get_bone_global_rest(chain[j + 1]).origin - bone.origin
			var delta := mid - a if j == 0 else target - mid
			var rot := Basis(Quaternion(dir.normalized(), delta.normalized()))
			_sk.set_bone_global_pose(chain[j], Transform3D(rot * bone.basis, a if j == 0 else mid))
		var foot := _sk.get_bone_global_rest(chain[2])
		foot.origin = target
		foot.basis = Basis(Vector3.UP, -sx * .19) * Basis(Vector3.RIGHT, -.17 + kick * .24) * foot.basis
		_sk.set_bone_global_pose(chain[2], foot)


func _pose_candle(t: float) -> void:
	var f := clampf(t - CANDLE, .0, .54)
	var land := smoothstep(.39, .52, f)
	var y := maxf(.056, .865 + f * .23 - 4.905 * f * f)
	y += .032 * sin(land * PI)
	_wax.global_position = _at(.76 + f * .91, y, 1.27 + .65 * f)
	_wax.global_basis = _basis * Basis(Vector3.UP, .23) * Basis(Vector3.BACK, -.21 - 2.92 * f + .29 * land)
	_glow.light_energy = (1.22 + .16 * sin(47.0 * t)) * (1. - .7 * smoothstep(.43, .54, f))

func _pose_ending(t: float) -> void:
	var impact := smoothstep(0., .087, t)
	var fall := smoothstep(.155, .67, t)
	var knock := sin(fall * PI)
	var floor_hit := maxf(.0, t - .67)
	var bounce := sin(floor_hit * 33.) * exp(-floor_hit * 11.)
	var crawl := smoothstep(.77, 1.05, t) + smoothstep(1.12, 1.4, t)
	var grab := smoothstep(1.32, ANKLES, t)
	var hold := smoothstep(ANKLES, ANKLES + .1, t)
	var pull := smoothstep(YANK + .072, 2.27, t)
	var lift := smoothstep(YANK, 2.20, t)
	var turn := smoothstep(TURN - .23, TURN + .19, t)
	var swallow := smoothstep(2.36, CUT, t)
	var glare := smoothstep(.13, .39, t)
	var start := _hole.y - FLOOR_Y
	# Удар в объектив, затылок ударяется о пол. Две короткие попытки отползти.
	var strain := sin((t - .77) * 17.) * (smoothstep(.7, .86, t) - hold)
	var eye_z := lerpf(.37, 2.50, fall) + .168 * crawl - 2.13 * pull - .625 * swallow
	var eye_y := lerpf(start - .065, .432, fall * fall) + .079 * bounce + .047 * strain + .094 * crawl
	eye_y += .84 * smoothstep(YANK, 2.2, t) + .28 * swallow
	var eye := _at(.064 * strain + .047 * pull, eye_y, eye_z)
	var pitch := .096 - .113 * fall + .98 * knock + .21 * bounce + .079 * strain - .056 * crawl + .049 * lift
	var roll := -.13 * sin(impact * PI) + .28 * knock + .078 * strain - .17 * pull + .14 * sin(turn * PI) + .055 * swallow
	var yaw := lerpf(.04 * strain, -2.37 + .1 * swallow, turn)
	pitch = lerpf(pitch, -.285 - .046 * swallow, turn)
	cam.global_position = eye
	cam.global_basis = _basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	cam.fov = 78. - 10. * impact + 11. * fall - 14. * turn
	_legs.visible = t >= .43 and t < TURN - .025
	if _legs.visible:
		_pose_legs(t, pull, lift)
	# До рывка в стену ладони остаются на лодыжках, даже если Миша дёргает ногами.
	house.visible = t < TURN - .025
	var face_z := .045 + .128 * impact - .088 * glare + .065 * grab - .25 * pull
	var center := _at(.01 * sin(8. * t), start - .035 - .028 * grab, face_z)
	var look := Basis.looking_at(center - eye, Vector3.UP)
	var tilt := -.14 + .37 * smoothstep(.92, 1.005, t) - .23 * grab
	var face := look * Basis(Vector3.BACK, tilt)
	var elbows := []
	var wrists := []
	for i in 2:
		var side := -1. if i == 0 else 1.
		var folded := _at(side * .13, start - .08, -.37)
		var caught := _ankles[i] + _basis * Vector3(side * .043, .121, -.081)
		var sweep := Vector3(side * .18, .11, .31) * sin(grab * PI)
		wrists.append(folded.lerp(caught, grab) + _basis * sweep)
		elbows.append(_at(side * (.115 + (.35 + side * .04) * grab - .15 * lift), start - .08 - .565 * grab + .61 * lift, -.29 + 1.215 * grab - 1.14 * pull))
	if house.visible:
		house.pose_grab(Transform3D(face.scaled(Vector3.ONE * .68), center), _basis.scaled(Vector3.ONE * .68), elbows, wrists, hold, grab)
	cold.global_position = center + _basis * Vector3(.156, .174, .246)
	mask_light.global_position = center + _basis * Vector3(-.19, -.115, .166)
	cold.light_energy = (.19 - .051 * glare) * (1. - turn)
	mask_light.light_energy = (.12 - .035 * glare) * (1. - turn)
	_room_light.global_position = _at(-.61 + turn * 1.05, .94 + .65 * turn, 1.83 - .98 * turn)
	_room_light.light_energy = (.66 * glare + .28 * turn) * (1. - .45 * swallow)
	lamp.light_energy = (.16 + .055 * fall) * (1. - turn)
	_vera.visible = t >= TURN - .10
	if _vera.visible:
		var toward := eye - _vera.global_position
		_vera.rotation.y = atan2(toward.x, toward.z)
	_wax.visible = t >= CANDLE
	if _wax.visible:
		_pose_candle(t)


## Рисуем оба ракурса под чёрной шторкой, пока игрок входит в мини-игру.
func _prewarm() -> void:
	_prepare_ending()
	var saved := cam.global_transform
	var fov := cam.fov
	for t in [1.64, 2.55]:
		_pose_ending(t)
		for i in 2:
			await RenderingServer.frame_post_draw
	_hide_ending()
	cam.global_transform = saved
	cam.fov = fov
	lamp.light_energy = LAMP_E


func _hide_ending() -> void:
	for n in [house, cold, mask_light, _legs, _vera, _wax, _room_light]:
		n.hide()


func _play_clip(clip: AudioStream, pitch: float, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = clip
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _last_mistake() -> void:
	# Всё было подготовлено до первого движения шпильки.
	if _nudge_tw and _nudge_tw.is_valid():
		_nudge_tw.kill()
	help.hide()
	if R.candle:
		R.candle.hide()
	for item in [L.obj_label, L.hint_label, L.aim_dot, L.msg_label]:
		item.hide()
	pick.hide()
	glint.hide()
	lamp.shadow_enabled = false
	lamp.light_color = Color(.69,.78,.94)
	lamp.position = Vector3(-.105, .03, .155)
	lamp.omni_range = 1.35
	lamp.light_specular = .08
	for lf in leaves:
		var sg: float = lf.get_meta("sgn")
		lf.rotation.y = sg * .84
		create_tween().tween_property(lf, "rotation:y", sg * 2.13, .066).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_burst_locks()
	cold.show()
	mask_light.show()
	_room_light.show()
	_pose_ending(0.0)
	L._sfx("cabinet_bang", -2., .91, true)
	L._sfx("scream_cabinet", 1., .96, true)
	var t := 0.0
	while t < CUT:
		await get_tree().process_frame
		var prev := t
		t += minf(get_process_delta_time(), .05)
		if prev < .655 and t >= .655:
			_play_clip(FALL, .87, -3.)
		if prev < .8 and t >= .8:
			L._sfx("breath_dark", -6., 1.27, true)
		if prev < 1.29 and t >= 1.29:
			L._sfx("scratch", -7., 1.12, true)
		if prev < ANKLES and t >= ANKLES:
			L._sfx("thump", -3., .89, true)
		if prev < YANK and t >= YANK:
			L._sfx("drag", 0., 1.07, true)
		if prev < CANDLE + .44 and t >= CANDLE + .44:
			L._sfx("lock_drop", -9., .74, true)
		_pose_ending(t)
	black.color.a = 1.
	_hide_ending()
	L._say("", .1)
	for sound in L.find_children("*", "AudioStreamPlayer", true, false) + L.find_children("*", "AudioStreamPlayer3D", true, false):
		sound.stop()
	# Теперь Миша слышит, как снаружи запирают все три замка.
	for i in 3:
		await get_tree().create_timer([.68, .74, 1.06][i]).timeout
		_play_clip(BOLT, [.9, .77, .61][i], [-5., -4., -3.][i])
	await get_tree().create_timer(1.48).timeout
	await _title_card()
	get_tree().change_scene_to_file(MENU)


static func _smooth(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


func _title_card() -> void:
	var t := Label.new()
	t.text = tr("MENU_05")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.add_theme_font_size_override("font_size", 66)
	preload("res://scripts/flicker.gd").style(t)
	t.modulate.a = 0.0
	ui.add_child(t)
	L._sfx("drone", -10.0, 0.8, true)
	var tw := create_tween()
	tw.tween_property(t, "modulate:a", 1.0, 2.0)
	tw.tween_interval(3.0)
	tw.tween_property(t, "modulate:a", 0.0, 1.5)
	await tw.finished
	await get_tree().create_timer(0.5).timeout


# ---------------------------------------------------------------- открыто
## Все три замка открыты (без скримера, HOUSE_ENDING = false): дверцы медленно открываются.
func _open() -> void:
	opened = true
	await get_tree().create_timer(0.4).timeout
	L.inv.remove("v_hairpin")
	L.targets.erase(_target)
	await _stop()
	L._sfx3d("creak", global_position, -6.0, 1.3, true)
	for lf in leaves:
		var sg: float = lf.get_meta("sgn", 1.0)
		create_tween().tween_property(lf, "rotation:y", sg * 1.7, 1.2).set_trans(Tween.TRANS_SINE)
	_on_open()


## Тайник открыт. Что внутри — дальше придумаем.
func _on_open() -> void:
	pass

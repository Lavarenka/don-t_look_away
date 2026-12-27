extends Node3D
## Тайник за картиной в спальне Веры: картина упала (vera_call.gd) — за ней в стене старый шкафчик:
## наличник с профилем, две филёнчатые дверцы на кованых петлях-стрелах, три накладки — и на каждой
## навесной замок. Модель — models/bedroom/vera_safe.glb (tools/blender/make_vera_safe.py).
##
## Мини-игра «поймай щелчок» (шпилькой-невидимкой, крупным планом):
##   мышь влево-вправо — шпилька ходит в скважине, как стрелка; где-то спрятано «нужное место».
##   Чем ближе к нему — тем чаще и громче тикают штифты и дрожит шпилька. Попал — отчётливый щелчок,
##   шпилька вздрагивает: жми ЛКМ (или E / пробел; есть ещё полсекунды) — личинка проворачивается,
##   дужка выскакивает, замок падает на пол, накладка откидывается — камера к следующему замку.
##   Нажал мимо — шпилька срывается с дребезгом, «нужное место» чуть сдвигается, а изнутри бьют
##   в дверцу. ПКМ — отойти (открытые замки так и остаются открытыми).
## Скример — на успешном открытии третьего замка. Дом вырывается из тайника,
## хватает Мишу и после двух попыток вырваться затягивает его за дверцы.
## ARMS_ENDING = false — без скримера: три замка — и дверцы открываются (_open → _on_open).
## Прежний тайник (простые дверцы, «держи ЛКМ», обманка) — scripts/vera_safe_v10.gd,
## переключатель SAFE_V2 в vera_call.gd.

const ARMS_ENDING := true            ## false — без скримера: три замка — и тайник открыт
const WIN := [0.07, 0.06, 0.05]      ## «нужное место» шпильки у замков 1..3: ± рад
const GRACE := 0.5                   ## после щелчка столько секунд можно жать ЛКМ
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
var _fails := 0
var ui: CanvasLayer
var black: ColorRect
var help: Label
var lamp: OmniLight3D
var glint: OmniLight3D       ## блик на металле — только слой GLINT_LAYER (дерево от него не бликует)
# финал с руками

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
	if ARMS_ENDING:                                   # модели финала грузятся в фоне, пока игрок идёт к замку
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
	if ARMS_ENDING and not _scared:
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
	create_tween().tween_property(cam, "global_position", _cam_base, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	if not _in_win and (absf(d1) <= w or (signf(d0) != signf(d1) and absf(d0) < 0.3)):
		_in_win = true
		_click()
	elif _in_win and absf(d1) > w * 2.2:
		_in_win = false


## Поймал: отчётливый щелчок, шпилька и личинка вздрагивают.
func _click() -> void:
	_grace = GRACE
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


## Нажал мимо: шпилька срывается с дребезгом, нужное место чуть сдвигается — и изнутри удар в дверцу.
func _jam() -> void:
	_lockout = 0.5
	_fails += 1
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
	if ARMS_ENDING and not _scared:
		_bang_inside()


## Изнутри — удар в дверцу (каждый третий раз — всем телом и шёпот); дверцы вздрагивают.
func _bang_inside() -> void:
	await get_tree().create_timer(0.18).timeout
	if _scared or not _on:
		return
	var at := global_position - normal * 0.05
	if _fails % 3 == 0:
		L._sfx3d("cabinet_bang", at, -2.0, randf_range(0.95, 1.1), true)
		L._sfx3d("whisper_harsh", at, -10.0, 0.9, true)
	else:
		L._sfx3d("thump", at, -3.0, randf_range(0.9, 1.15), true)
	_kill_breathe()
	for lf in leaves:
		var sg: float = lf.get_meta("sgn", 1.0)
		var tl := create_tween()
		_breathe_tw.append(tl)
		tl.tween_property(lf, "rotation:y", sg * 0.045, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tl.tween_property(lf, "rotation:y", 0.0, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_nudge(0.006)


## Поймал и нажал: личинка проворачивается, дужка выскакивает. На последнем — финал.
func _unlock() -> void:
	_busy = true
	_in_win = false
	_grace = 0.0
	var i := _lock
	var lk: Dictionary = locks[i]
	var kh := plate_pos()
	var plug := lk["plug"] as Node3D
	var sh := lk["shackle"] as Node3D
	L._sfx3d("lock_turn", kh, -1.0, randf_range(0.95, 1.05), true)
	var last := ARMS_ENDING and i == locks.size() - 1
	var turn := .085 if last else .21
	create_tween().tween_property(plug, "rotation:z", -PI / 2, turn).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(turn).timeout
	L._sfx3d("lock_pop", kh, -3.0, randf_range(0.95, 1.05), true)
	create_tween().tween_property(sh, "position:y", sh.position.y + 0.011, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lock += 1
	if last:
		_scared = true
		opened = true
		_arms_ending()
		return
	var root := lk["root"] as Node3D
	var tb := create_tween()                             # замок осел на пробое
	tb.tween_property(root, "position:y", root.position.y - 0.0025, 0.05)
	_nudge(0.0015)
	if _lock == 1 and ARMS_ENDING:                       # тише и страшнее: сердце, дыхание чаще
		L._sfx("heartbeat", -12.0, 1.05, true)
		_breath_t = 0.8
		_dread_t = randf_range(1.5, 2.5)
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
		_grace = GRACE
	else:
		_grace = maxf(_grace - delta, 0.0)
	_lockout = maxf(_lockout - delta, 0.0)
	if ARMS_ENDING and not _scared:
		_dread(delta)


# ---------------------------------------------------------------- финал: руки из тайника
## Модели и звуки готовятся, пока игрок идёт к тайнику.
## Перед мини-игрой обе модели один раз выводятся под чёрной шторкой.
const REMY := "res://models/player/remy.fbx"
const HOUSE := "res://scenes/house_entity.tscn"
const SOUNDS := ["scream_cabinet", "cabinet_riser", "cabinet_final", "breath_dark", "scratch", "whisper_harsh",
	"thump", "drag", "drone", "giggle", "cabinet_strain", "cabinet_bang", "heartbeat", "whisper_old", "creak", "click",
	"lock_tick", "lock_click", "lock_turn", "lock_pop", "lock_drop", "lock_jam"]
var _warm := false
var _prep_step := 0
var mask_light: OmniLight3D
var _hole := Vector3.ZERO
var house: Node3D
var me_body: Node3D              ## руки Миши (Remy без головы)
var me_sk: Skeleton3D
var _me_head_local := Vector3.ZERO
var _me_k := 0.46
var _me_t: Array[Node3D] = []    ## цели кистей Миши: [левая, правая]
var _me_p: Array[Node3D] = []
var _me_mod: SkeletonModifier3D
var _me_on := false
var cold: OmniLight3D
# борьба и затягивание (всё — плавные величины; камера и руки ставятся по ним каждый кадр)
const GRIP_D := 0.115            ## Миша хватает руку Дома на столько выше кисти (м)
var _pull := 0.0                 ## 0..1 — Миша отдирает руки Дома от себя
var _strain := 0.0               ## дрожь от усилия
var _e := 0.0                    ## путь затягивания: 0 — лежит на полу, 1 — у самых дверец
var _me_reach := 0.0             ## 0 — его руки внизу, вне кадра; 1 — держат руки Дома
var _me_palm := 0.09             ## от запястья до костяшек, м
var _me_fp := [[Vector3.RIGHT, Vector3.DOWN], [Vector3.LEFT, Vector3.DOWN]]   ## [пальцы, ладонь] кистей Миши (мир)
var _tt := 0.0
var _dread_t := 4.0              ## тихие звуки изнутри, пока ковыряешь замок
var _breath_t := 2.0
var _breathe_tw: Array[Tween] = []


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
			_spawn_me()
	_prep_step += 1


## Один таймер для камеры, костей и звуков. Время в секундах от удара по дверцам.
const SNAP := 0.105
const GRAB := 0.49
const RUSH := 1.64
const IMPACT := 1.88
const CUT := 2.04
var _impact_from := Vector3.ZERO
var _elbows: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _wrists: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _arms_ending() -> void:
	_prepare_ending()
	help.hide()
	for item in [L.obj_label, L.hint_label, L.aim_dot, L.msg_label]:
		item.hide()
	_kill_breathe()
	pick.hide()
	lamp.shadow_enabled = false
	lamp.light_color = Color(.69,.78,.94)
	lamp.position = Vector3(-.105, .03, .155)
	lamp.omni_range = 1.35
	lamp.light_energy = .17
	lamp.light_specular = .08
	glint.hide()
	for lf in leaves:
		var sg: float = lf.get_meta("sgn")
		create_tween().tween_property(lf, "rotation:y", sg * 2.05, .067).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_burst_locks()
	_impact_from = cam.global_position
	_pose_ending(0.0)
	cold.show()
	mask_light.show()
	L._sfx3d("cabinet_bang", _hole, 2.0, .84, true)
	L._sfx("scream_cabinet", 3.0, .93, true)
	L._sfx("cabinet_riser", -3.0, 1.12, true)
	var t := 0.0
	while t < CUT:
		await get_tree().process_frame
		var prev := t
		# Даже при просадке FPS не перескакиваем через весь крупный план.
		t += minf(get_process_delta_time(), .05)
		if prev < .33 and t >= .33:
			L._sfx3d("scratch", _hole, 1.0, .69, true)
		if prev < GRAB and t >= GRAB:
			L._sfx("thump", 2.0, .74, true)
			L._sfx3d("giggle", _hole, -3.0, .52, true)
			L._sfx("breath_dark", -3.0, 1.32, true)
			_me_on = true
			me_body.show()
		for beat in [.81, 1.23]:
			if prev < beat and t >= beat:
				L._sfx("cabinet_strain", .0, .98 if beat < 1.0 else 1.12, true)
			if prev < beat + .255 and t >= beat + .255:
				L._sfx("thump", 1.0, .7, true)
		if prev < RUSH and t >= RUSH:
			L._sfx("drag", 2.0, .77, true)
		if prev < IMPACT - .055 and t >= IMPACT - .055:
			L._sfx("cabinet_final", 4.0, 1.0, true)
		_pose_ending(t)
	black.color.a = 1.0
	house.hide()
	cold.hide()
	mask_light.hide()
	me_body.hide()
	_me_on = false
	L._say("", .1)
	var shriek: AudioStream = L._stream("cabinet_final")
	for a2 in L.find_children("*", "AudioStreamPlayer", true, false) + L.find_children("*", "AudioStreamPlayer3D", true, false):
		if a2.get("stream") != shriek:
			a2.stop()
	await get_tree().create_timer(2.2).timeout         # визг обрывается — и долгая тишина
	L._sfx("whisper_old", 4.0, 0.85, true)
	_end_line("VERA_END", 2.4)
	await get_tree().create_timer(3.2).timeout
	await _title_card()
	get_tree().change_scene_to_file(MENU)


## Дом рвётся из проёма, Миша отшатывается, хватается за запястья и дважды пытается вырваться.
func _pose_ending(t: float) -> void:
	var hit := smoothstep(.012, SNAP, t)
	house.visible = t >= .047
	var recoil := smoothstep(SNAP, .375, t)
	var reach := smoothstep(.305, GRAB, t)
	var grip := smoothstep(GRAB - .03, GRAB + .09, t)
	var rush := smoothstep(RUSH, IMPACT, t)
	_e = .075 * grip + .13 * smoothstep(1.064, 1.154, t) + .145 * smoothstep(1.484, 1.574, t)
	_e = lerpf(_e, 1.0, rush)
	_pull = smoothstep(.81, 1.04, t) - smoothstep(1.06, 1.14, t)
	_pull += smoothstep(1.23, 1.46, t) - smoothstep(1.48, 1.56, t)
	_strain = _pull * _pull
	var jolt := sin(46.0 * t) * exp(-8.0 * t) + sin(57.0 * t) * .17 * (_strain + rush)
	var jerk := sin(29.0 * t) * _strain
	var back := _hole + normal * .81 + Vector3.DOWN * .29
	var end := _hole + normal * .36 + Vector3.DOWN * .039
	var shot := _impact_from.lerp(_hole + normal * .355 + Vector3.DOWN * .082, hit)
	cam.global_position = shot.lerp(back, recoil).lerp(end, _e) + Vector3.UP * (.009 * jolt + .004 * jerk)
	cam.fov = 47.0 + hit * 27.0 - recoil * 10.0 + rush * 4.0
	var target := _cam_look.lerp(_hole + Vector3.DOWN * (.026 + .018 * rush), hit)
	_look(cam, target, -.105 * jolt + .127 * recoil * (1.0 - _e) - .061 * _pull)
	cam.rotate_object_local(Vector3.RIGHT, .04 * _pull + jerk * .009)
	var axis := Basis(Vector3.UP.cross(normal), Vector3.UP, normal)
	var extension := lerpf(-.16, .143, hit) + .023 * recoil - .085 * reach + .071 * rush
	var center := _hole + normal * extension + Vector3.UP * (-.023 - .066 * (1.0 - hit) + .012 * recoil - .014 * rush)
	var tilt := -.15 + .39 * smoothstep(.42, .495, t) - .49 * smoothstep(1.084, 1.154, t) + .32 * rush
	var turn := Basis.looking_at(center - cam.global_position, Vector3.UP)
	var face := turn * Basis(Vector3.BACK, tilt + .038 * jolt + .035 * jerk)
	var k := .68
	var g := _grab_points()
	var release := smoothstep(1.66, 1.85, t)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var tucked := _hole + axis * Vector3(side * .116, -.062, -.316)
		_wrists[i] = tucked.lerp(g[i], reach) + axis * Vector3(side * .145, -.16, .16) * release
		_elbows[i] = _hole + axis * Vector3(side * (.126 + .015 * _pull), -.017, -.50 + .254 * reach - .14 * _e)
	house.pose_grab(Transform3D(face.scaled(Vector3.ONE * k), center), axis.scaled(Vector3.ONE * k), _elbows, _wrists, grip, smoothstep(.75, 1.62, t))
	cold.global_position = center + axis * Vector3(.156, .174, .246)
	cold.light_energy = .17 + .044 * absf(jolt) + .023 * rush
	mask_light.global_position = center + axis * Vector3(-.19, -.115, .166)
	if _me_on:
		_me_reach = smoothstep(GRAB, .695, t) * (1.0 - release)
		_me_mod.set("orient", _me_reach)
		_me_mod.set("grip", smoothstep(.607, .77, t) * (1.0 - release))
		_update_me()


## Пока ковыряешь замки — изнутри тихие звуки; после первого замка Миша дышит всё чаще.
func _dread(delta: float) -> void:
	_dread_t -= delta
	_breath_t -= delta
	if _lock >= 1 and _breath_t <= 0.0:
		_breath_t = randf_range(1.6, 2.4)
		L._sfx("breath_dark", -17.0, 1.3, true)
	if _dread_t > 0.0:
		return
	_dread_t = randf_range(2.5, 4.5) if _lock >= 1 else randf_range(3.5, 6.0)
	var sv := normal.cross(Vector3.UP).normalized()
	var inside: Vector3 = global_position - normal * 0.2 + sv * randf_range(-0.12, 0.12)
	match randi() % 3:
		0:
			L._sfx3d("scratch", inside, -20.0, randf_range(0.5, 0.65), true)
		1:
			L._sfx3d("breath_dark", inside, -22.0, 0.75, true)
		_:
			_doors_breathe()


## Дверцы чуть выгибаются наружу — будто изнутри на них навалились — и обратно.
func _doors_breathe() -> void:
	_kill_breathe()
	L._sfx3d("creak", plate_pos(), -18.0, 1.5, true)
	for lf in leaves:
		var sg: float = lf.get_meta("sgn", 1.0)
		var tl := create_tween()
		_breathe_tw.append(tl)
		tl.tween_property(lf, "rotation:y", sg * 0.035, 0.3).set_trans(Tween.TRANS_SINE)
		tl.tween_property(lf, "rotation:y", 0.0, 0.45).set_trans(Tween.TRANS_SINE)


func _kill_breathe() -> void:
	for tw in _breathe_tw:
		if tw and tw.is_valid():
			tw.kill()
	_breathe_tw.clear()
	for lf in leaves:
		lf.rotation.y = 0.0


## Строчка в темноте (поверх чёрного экрана).
func _end_line(key: String, sec: float) -> void:
	var l := Label.new()
	l.text = tr(key)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.offset_left = -520
	l.offset_right = 520
	l.offset_top = -150
	l.offset_bottom = -100
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(0.8, 0.76, 0.7))
	preload("res://scripts/fonts.gd").subtitle(l)
	l.modulate.a = 0.0
	ui.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.4)
	tw.tween_interval(sec)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


## Под чёрной шторкой (начало мини-игры): всё, что появится в финале, один раз рисуется перед камерой —
## шейдеры и текстуры собираются заранее, в скримере ничего не подгружается и не подтормаживает.
func _prewarm() -> void:
	_prepare_ending()
	var saved := cam.global_transform
	var fov := cam.fov
	_impact_from = cam.global_position
	_me_on = true
	_pose_ending(.8)
	house.show()
	cold.show()
	mask_light.show()
	me_body.show()
	for i in 3:
		await RenderingServer.frame_post_draw
	house.hide()
	cold.hide()
	mask_light.hide()
	me_body.hide()
	_me_on = false
	_me_reach = 0.0
	_me_mod.set("grip", 0.0)
	_me_mod.set("orient", 0.0)
	_e = 0.0
	cam.global_transform = saved
	cam.fov = fov


static func _smooth(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## Куда вцепились руки Дома: Мише в плечи и грудь — когти видны внизу, по краям кадра.
## Когда он их отдирает (_pull) — кисти отходят наружу и от него; от усилия всё дрожит.
func _grab_points() -> Array:
	var b := cam.global_basis
	var o := cam.global_position
	var pl := _pull
	var tr := Vector3(sin(_tt * 41.0), sin(_tt * 37.0 + 1.0), 0.0) * 0.005 * _strain
	var zf := .251 + .023 * _strain
	return [o + b * (Vector3(-0.221 - 0.046 * pl, -0.161 + 0.022 * pl, -zf - 0.05 * pl) + tr),
		o + b * (Vector3(0.221 + 0.046 * pl, -0.161 + 0.022 * pl, -zf - 0.05 * pl) - tr)]


static func _look(c: Camera3D, at: Vector3, roll: float) -> void:
	c.look_at(at, Vector3.UP)
	c.rotate_object_local(Vector3.BACK, roll)


## Свои руки Миши: Remy без головы, тело — за камерой; кисти вцепляются в руки Дома чуть выше запястий.
func _spawn_me() -> void:
	var resource: Resource = ResourceLoader.load_threaded_get(REMY) if _warm else load(REMY)
	me_body = (resource as PackedScene).instantiate()
	me_body.visible = false
	L.add_child(me_body)
	me_body.scale = Vector3.ONE * _me_k
	for mi in me_body.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.name in ["Hair", "Eyes", "Eyelashes", "Bottoms", "Shoes"]:
			m.visible = false
	var ap: AnimationPlayer = me_body.get_node("AnimationPlayer")
	ap.play("mixamo_com")
	ap.seek(0.3, true)
	ap.pause()
	me_sk = me_body.get_node("Skeleton3D")
	# где голова — в осях тела (тело переставляется за камерой каждый кадр)
	var MS := me_sk.global_transform
	var hw: Vector3 = MS * me_sk.get_bone_global_rest(me_sk.find_bone("mixamorig_Head")).origin
	_me_head_local = me_body.global_transform.affine_inverse() * hw
	_me_palm = (MS * me_sk.get_bone_global_rest(me_sk.find_bone("mixamorig_LeftHandMiddle1")).origin
		- MS * me_sk.get_bone_global_rest(me_sk.find_bone("mixamorig_LeftHand")).origin).length()
	me_body.global_position = _hole - normal * 1.5             # пока — за стеной (рисуется, но не видно)
	for side in ["Left", "Right"]:
		var t := Node3D.new()
		t.top_level = true
		L.add_child(t)
		t.global_position = _hole - normal * 1.0
		var po := Node3D.new()
		po.top_level = true
		L.add_child(po)
		var ik := TwoBoneIK3D.new()
		ik.setting_count = 1
		ik.set_root_bone_name(0, "mixamorig_%sArm" % side)
		ik.set_middle_bone_name(0, "mixamorig_%sForeArm" % side)
		ik.set_end_bone_name(0, "mixamorig_%sHand" % side)
		me_sk.add_child(ik)
		ik.set_target_node(0, ik.get_path_to(t))
		ik.set_pole_node(0, ik.get_path_to(po))
		_me_t.append(t)
		_me_p.append(po)
	_me_mod = _MeGrip.new()
	_me_mod.set("owner_safe", self)
	me_sk.add_child(_me_mod)


## Каждый кадр: тело Миши — под камерой; его кисти обхватывают руки Дома сверху, чуть выше кистей,
## пальцы — поперёк руки Дома, внутрь кадра. Пока руки поднимаются (_me_reach) — идут снизу, из-за кадра.
func _update_me() -> void:
	if not _me_on or not is_instance_valid(me_body) or not is_instance_valid(cam):
		return
	var b := cam.global_basis.orthonormalized()
	var bb := Basis(-b.x, b.y, -b.z) * Basis.from_scale(Vector3.ONE * _me_k)
	var want_head := cam.global_position + b * Vector3(0, -0.05, 0.02)
	me_body.global_transform = Transform3D(bb, want_head - bb * _me_head_local)
	var fp := []
	for i in 2:
		var gp := _wrists[i]
		var root := _elbows[i]
		var sx := 1.0 if i == 0 else -1.0
		var A := (root - gp).normalized()
		var G := gp + A * GRIP_D
		var P := -b.y
		P = (P - A * A.dot(P)).normalized()                 # ладонь — на руку Дома сверху
		var F0: Vector3 = b.x * sx                          # пальцы — поперёк руки Дома, внутрь кадра
		var F := (F0 - A * A.dot(F0) - P * P.dot(F0)).normalized()
		var wrist := G - P * 0.042 - F * _me_palm * 0.45
		var low := cam.global_position + b * Vector3(-0.22 * sx, -0.6, -0.1)
		_me_t[i].global_position = low.lerp(wrist, _me_reach)
		_me_p[i].global_position = cam.global_position + b * Vector3(-0.5 * sx, -0.45, 0.0)
		fp.append([F, P])
	_me_fp = fp


## Чёрный экран — название игры, мерцает, гаснет.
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


## Руки Миши: голова скрыта; кисти повёрнуты так, как задал хозяин (_me_fp: пальцы и ладонь в мире),
## пальцы сжаты на руках Дома (grip), от усилия дрожат (_strain).
class _MeGrip extends SkeletonModifier3D:
	var owner_safe: Node
	var orient := 0.0
	var grip := 0.0
	var _hands := []             ## [кисть, предплечье, пальцы в осях кисти, ладонь в осях кисти]
	var _f := []                 ## [кость, фаланга (−1 — большой), знак сгиба]
	var _head := -1
	var _t := 0.0

	static func _frame(a: Vector3, b: Vector3) -> Basis:
		var x := a.normalized()
		var y := (b - x * x.dot(b)).normalized()
		return Basis(x, y, x.cross(y))

	func _setup(sk: Skeleton3D) -> void:
		_head = sk.find_bone("mixamorig_Head")
		for side in ["Left", "Right"]:
			var h := sk.find_bone("mixamorig_%sHand" % side)
			var hr := sk.get_bone_global_rest(h)
			var mr := sk.get_bone_global_rest(sk.find_bone("mixamorig_%sHandMiddle1" % side))
			var ir := sk.get_bone_global_rest(sk.find_bone("mixamorig_%sHandIndex1" % side))
			var pr := sk.get_bone_global_rest(sk.find_bone("mixamorig_%sHandPinky1" % side))
			var f_sk := (mr.origin - hr.origin).normalized()
			var l_sk := ir.origin - pr.origin
			l_sk = (l_sk - f_sk * f_sk.dot(l_sk)).normalized()
			var p_sk := f_sk.cross(l_sk).normalized()       # левая — из ладони; правая — из тыльной стороны
			if side == "Right":
				p_sk = -p_sk
			var hb := hr.basis.orthonormalized().inverse()
			_hands.append([h, sk.get_bone_parent(h), (hb * f_sk).normalized(), (hb * p_sk).normalized()])
			# в какую сторону крутить фаланги, чтобы пальцы сгибались к ладони
			for g in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
				for k in [1, 2, 3]:
					var fb := sk.find_bone("mixamorig_%sHand%s%d" % [side, g, k])
					var cb := sk.find_bone("mixamorig_%sHand%s%d" % [side, g, k + 1])
					if fb < 0 or cb < 0:
						continue
					var fg := sk.get_bone_global_rest(fb)
					var d := (sk.get_bone_global_rest(cb).origin - fg.origin).normalized()
					var xg := fg.basis.orthonormalized() * Vector3.RIGHT
					var sgn := 1.0 if xg.cross(d).dot(p_sk) >= 0.0 else -1.0
					_f.append([fb, -1 if g == "Thumb" else k - 1, sgn])

	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		if _hands.is_empty():
			_setup(sk)
		_t += 1.0 / 60.0
		sk.set_bone_pose_scale(_head, Vector3.ONE * 0.001)
		if orient > 0.001 and owner_safe:
			var fp: Array = owner_safe.get("_me_fp")
			var Si := sk.global_transform.basis.orthonormalized().inverse()
			for i in 2:
				var h: Array = _hands[i]
				var want := _frame(Si * (fp[i][0] as Vector3), Si * (fp[i][1] as Vector3)) * _frame(h[2], h[3]).inverse()
				var cur := sk.get_bone_global_pose(h[0]).basis.orthonormalized()
				var tgt := Basis(Quaternion(cur).slerp(Quaternion(want.orthonormalized()), clampf(orient, 0.0, 1.0)))
				var fg := sk.get_bone_global_pose(h[1]).basis.orthonormalized()
				sk.set_bone_pose_rotation(h[0], Quaternion((fg.inverse() * tgt).orthonormalized()))
		var st: float = owner_safe.get("_strain") if owner_safe else 0.0
		for e in _f:
			var a: float = 0.55 if e[1] < 0 else [0.9, 1.03, 0.86][e[1]]
			a = a * lerpf(0.12, 1.0, grip) + sin(_t * 47.0 + e[0]) * 0.035 * st
			var r := sk.get_bone_pose_rotation(e[0])
			sk.set_bone_pose_rotation(e[0], r * Quaternion(Vector3.RIGHT, a * e[2]))


# ---------------------------------------------------------------- открыто
## Все три замка открыты (без скримера, ARMS_ENDING = false): дверцы медленно открываются.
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

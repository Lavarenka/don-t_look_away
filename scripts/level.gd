extends Node3D
## Тестовый уровень: прихожая → зал (головоломка с телевизором) → коридор (головоломка со свечами).
## Никто не гоняется за игроком: только призраки, которые появляются и исчезают, загадки и скримеры.

var CHANNEL_CODE := [3, 7, 5]        ## «шоу Гостя»: каналы с оборотов фото 1975→1976→1977 (каждую игру новые)
const CANDLE_CODE := [2, 3, 1]       ## Степан (1991) → Аня (2004) → Вера (2026)
const VINTAGE = preload("res://scripts/vintage.gd")
const SETTINGS = preload("res://scripts/settings.gd")
const FONTS = preload("res://scripts/fonts.gd")

@onready var player: CharacterBody3D = $Player
@onready var guest: Node3D = $Guest
@onready var shade: Node3D = $GhostBlood
@onready var girl: Node3D = $GhostGirl
@onready var mask: Node3D = $Player/Head/Camera3D/ScareMask
@onready var hall_lamp: OmniLight3D = $HallLamp
@onready var candle_light: OmniLight3D = $CandleLight
@onready var tv_screen: MeshInstance3D = $TV/Screen
@onready var tv_light: OmniLight3D = $TV/TVLight
@onready var tv_label: Label3D = $TV/ChannelLabel
@onready var servant_door: Node3D = $ServantDoor
@onready var servant_door2: Node3D = $ServantDoor2
@onready var key_node: Node3D = $Key
@onready var door1: Node3D = $Door1
@onready var exit_door: Node3D = $ExitDoor
@onready var bulb: OmniLight3D = $CorridorBulb
var sconce_bounce: SpotLight3D
var door_spill: OmniLight3D
@onready var zombie: Node3D = $Zombie
var zombie_anim: AnimationPlayer
var zombie_run := false
var zombie_step_t := 0.0

var phase := "intro"
var time_now := 0.0
var busy := false
var lamp_done := false
var has_key := false
var door1_open := false
var exit_unlocked := false
var tv_on := false
var channel := 1
var dwell := 0.0
## Передачи Гостя: видео на его трёх каналах (по порядку лет на фото 1975 → 1976 → 1977), звук — living_audio.gd.
## Откатить: TV_SHOWS = false — на его каналах снова просто цветные пятна, как на остальных.
const TV_SHOWS := true
const TV_SHOW_VIDEO := ["res://video/tvshow_a.ogv", "res://video/tvshow_b.ogv", "res://video/tvshow_c.ogv"]
var tv_videos: Array[VideoStreamPlayer] = []
var tv_show := -1            ## какая передача сейчас на экране (-1 — никакая)
var tv_scare := false        ## во время скримера экран не трогаем
var dwell_done := false
var code_progress := 0
var tv_found := []          ## какие «его» каналы уже найдены
var candle_progress := 0
var candles_lit := [false, false, false]
var next_amb := 10.0
var scare_t := -1.0
var scare_done: Callable
var extra_hints := {}        ## подсказки для целей из haunts.gd
var bulb_dead := false
var exit_lamp_on := true
var corr_glow: StandardMaterial3D
var hall_glow: StandardMaterial3D
var exit_glow: StandardMaterial3D
var haunts: Node
var nursery: Node
var attic: Node
var floor2: Node
var furn: Node             ## мебель с механикой (furniture.gd)
var hallp: Node            ## загадки зала и коридора, осколок зеркала
var inv: Node              ## инвентарь (Tab)
var bath: Node             ## ванная второго этажа
var doors: Node            ## двери, которые открываются и закрываются по E
var bedroom: Node          ## спальня бабушки Веры
var thoughts: Node         ## мысли и воспоминания Миши (thoughts.gd)
var hush := false          ## в спальне Веры: все звуки дома выключены (bedroom.gd); свои звуки там — с force = true
var events := {}            ## какие сценки уже случились
var shade_mode := ""        ## что сейчас делает призрак
var shade_t := 0.0
var shade_seen_t := 0.0
var watcher: Node3D
var _beam_t := 0.0
var _can_step := false
var guest_hidden_t := -1.0

# HUD
var hud: CanvasLayer
var obj_label: Label
var hint_label: Label
var msg_label: Label
var msg_timer := 0.0
var note_panel: PanelContainer
var note_label: Label
var fade: ColorRect
var scare_rect: TextureRect
var aim_dot: ColorRect
var red_flash: ColorRect
var grain_mat: ShaderMaterial
var end_box: VBoxContainer
var end_title: Label
var end_text: Label

var drone: AudioStreamPlayer
var amb_layers := {}
var foyer: Node
var memories: Node
var living_audio: Node
var tension: Node
var sfx_cache := {}
var last_loud := -100.0      ## когда звучал последний громкий звук (крик, скример, удар)
const RUNNER_ON := false     ## бегущий призрак в коридоре (пока выключен)
const TEST_GRAB := false     ## ПРОБНЫЙ скример в прихожей: новая Аня держит за голову и кричит в лицо (scripts/test_grab.gd)
## ТЕСТ: в начале игры в прихожей стоит Аня v3 и по кругу показывает позы, движения, челюсть и лицо, волосы
## (scripts/anya_showcase.gd; F7/F6 — номера, F5 — пауза, F4 — подсветка). Для релиза — false.
const ANYA_TEST := false
const LIVING_ROOM_V2 := true  # false — исходные модели, свет и материалы зала
const LOUD := ["scream", "scream_mask", "scream_cabinet", "cabinet_riser", "cabinet_final", "sting", "bang", "whisper_harsh", "girl_appear", "phone_call", "gurgle", "pipes", "heartbeat", "far_moan", "far_whisper", "far_scream"]
var tv_mat: ShaderMaterial

const NOTE_TEXT := "FP_NOTE"
const NOTE2_TEXT := "FP_CAB"

var targets := []
const HINTS := {
	"note": "LVL_03",
	"note2": "LVL_03",
	"photo1": "LVL_04",
	"photo2": "FP_HIDE",
	"photo3": "FP_HIDE",
	"tv": "LVL_05",
	"tv_off": "LVL_06",
	"servant": "LVL_07",
	"key": "LVL_08",
	"door1": "LVL_09",
	"candle1": "LVL_10",
	"candle2": "LVL_10",
	"candle3": "LVL_10",
	"exit": "LVL_09",
}


## Озвучка: если в res://voice/<язык>/ лежит файл с именем ключа — проиграть его.
var voice_player: AudioStreamPlayer


func _voice(key: String) -> void:
	if living_audio and living_audio.first_floor():
		return
	var st := SETTINGS.voice(key)
	if st == null:
		return
	if voice_player == null:
		voice_player = AudioStreamPlayer.new()
		voice_player.bus = "Master"
		add_child(voice_player)
	voice_player.stream = st
	voice_player.play()


## Надписи и картинки с текстом под выбранный язык.
func _localize_scene() -> void:
	for i in 3:
		var pl := get_node_or_null("Portrait%d/Plaque" % (i + 1)) as Label3D
		if pl:
			pl.text = tr("LVL_PORTRAIT_%d" % (i + 1))
	# надписи кровью — вплотную к обоям: декаль тонкая (±10 см), иначе ложится и на то, что стоит у стены (тоньше — не рисуется)
	for n in ["DecalNeSmotri", "DecalOnZdes"]:
		var d := get_node_or_null(n) as Decal
		if d and preload("res://scripts/wall_text.gd").ENABLED:
			var right: bool = n == "DecalNeSmotri"
			d.position = Vector3(1.098, 1.68, -9.83) if right else Vector3(-1.098, 1.73, -13.5)
			d.rotation.z = -0.055 if right else 0.04
			d.size = Vector3(1.73, 0.2, 0.47)
			d.modulate = Color(1.0, 0.52, 0.42, 1.8)
			d.texture_orm = preload("res://scripts/wall_text.gd").matte(0.45)   # кровь чуть блестит в луче фонаря
			d.texture_emission = d.texture_albedo                  # еле заметно «тлеет» красным: видна и в полутьме
			d.emission_energy = 0.92
			d.upper_fade = 0.3
			d.lower_fade = 0.3
	if not TranslationServer.get_locale().begins_with("en"):
		return
	for n in ["DecalNeSmotri", "DecalOnZdes"]:
		var d := get_node_or_null(n) as Decal
		if d and d.texture_albedo:
			d.texture_albedo = load(d.texture_albedo.resource_path.replace(".png", "_en.png"))
			if d.texture_emission:
				d.texture_emission = d.texture_albedo
	for i in 5:
		var s := get_node_or_null("Drawing%d" % (i + 1)) as Sprite3D
		if s and s.texture:
			s.texture = load(s.texture.resource_path.replace(".png", "_en.png"))


## Подсказка может быть ключом или парой [ключ формата, ключ аргумента].
func _hint_text(h) -> String:
	if h is Array:
		return tr(h[0]) % tr(h[1])
	return tr(str(h))


## Журнал загрузки: сколько заняла каждая часть (user://load_log.txt, путь — в конце журнала).
var _lt_prev := 0
var _lt_lines: PackedStringArray = []
func _lt(what: String) -> void:
	var now := Time.get_ticks_msec()
	_lt_lines.append("%6d ms  %s" % [now - _lt_prev, what])
	_lt_prev = now


func _lt_save() -> void:
	var total := 0
	for l in _lt_lines:
		total += int(l.strip_edges().split(" ")[0])
	_lt_lines.append("------ итого в _ready: %d ms" % total)
	if Engine.has_meta("load_scene_ms"):
		_lt_lines.append("загрузка сцены в меню (main.tscn): %d ms" % int(Engine.get_meta("load_scene_ms")))
	var f := FileAccess.open("user://load_log.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_lt_lines) + "\n")
		f.close()
	print("\n".join(_lt_lines))
	print("load log: ", ProjectSettings.globalize_path("user://load_log.txt"))


func _ready() -> void:
	_lt_prev = Time.get_ticks_msec()
	SETTINGS.apply_lang()
	FONTS.apply_default()
	FONTS.label3d(get_node_or_null("TV/ChannelLabel") as Label3D, FONTS.MONO)
	randomize()
	# три разных канала Гостя (не первый — на нём телевизор включается)
	var chans := [2, 3, 4, 5, 6, 7, 8, 9]
	chans.shuffle()
	CHANNEL_CODE = chans.slice(0, 3)
	# портреты в коридоре висят каждый раз в другом порядке (годы те же — порядок свечей тот же)
	var spots: Array = [$Portrait1.position, $Portrait2.position, $Portrait3.position]
	spots.shuffle()
	for i in 3:
		get_node("Portrait%d" % (i + 1)).position = spots[i]
	_localize_scene()
	_build_hud()
	SETTINGS.apply($WorldEnvironment.environment, grain_mat, SETTINGS.get_quality())
	_lt("старт, интерфейс, графика")
	# у каждой лампочки свой материал свечения, чтобы гасить их отдельно
	corr_glow = _own_mat($CorrBulbMesh)
	hall_glow = _own_mat($HallBulbMesh)
	exit_glow = _own_mat($ExitLampPanel)
	add_child(preload("res://scripts/pause.gd").new())
	if TEST_GRAB:
		var tg := preload("res://scripts/test_grab.gd").new()
		tg.L = self
		add_child(tg)
	# ключ в серванте — модель из Blender вместо кольца и стержня
	for nm in ["Ring", "Shaft"]:
		(key_node.get_node(nm) as Node3D).visible = false
	var km: Node3D = load("res://models/props/key_hall.glb").instantiate()
	km.name = "KeyModel"
	key_node.add_child(km)
	# осколок стекла рядом с ключом — тоже из Blender
	var old_shard := key_node.get_node("Shard") as Node3D
	old_shard.visible = false
	var gs: Node3D = preload("res://scripts/inventory.gd").glass_shard()
	gs.transform = old_shard.transform
	key_node.add_child(gs)
	inv = preload("res://scripts/inventory.gd").new()
	inv.L = self
	add_child(inv)
	_lt("ключ, осколок, инвентарь")
	living_audio = preload("res://scripts/living_audio.gd").new()
	add_child(living_audio)
	living_audio.setup(self)
	_setup_audio()
	_lt("звук")
	player.step.connect(_on_step)
	player.action.connect(_interact)
	player.toggled_light.connect(func(): _sfx("click", -6.0))
	guest.visible = false
	preload("res://scripts/door_kit.gd").apply_all(self)     # двери из набора вместо фанерных
	_lt("двери")
	_setup_house()
	_lt("материалы дома, обои")
	_setup_girl()
	_lt("девочка")
	shade.visible = false
	tv_mat = ShaderMaterial.new()
	tv_mat.shader = preload("res://shaders/crt.gdshader")
	_tv_pic(Color(0.02, 0.02, 0.025))
	tv_screen.material_override = tv_mat
	tv_light.light_energy = 0.0
	tv_label.visible = false
	_setup_tv_shows()
	targets = [
		{"id": "note", "pos": $Note.global_position, "th": 0.4, "dist": 2.2},
		{"id": "note2", "pos": $Note2.global_position, "th": 0.35, "dist": 2.0},
		{"id": "photo1", "pos": preload("res://scripts/foyer_props.gd").PHOTO_TARGET, "th": 0.27, "dist": 2.2},
		{"id": "photo2", "pos": $Photo2.global_position, "th": 0.29, "dist": 2.2},
		{"id": "photo3", "pos": $Photo3.global_position, "th": 0.29, "dist": 2.6},
		{"id": "tv", "pos": tv_screen.global_position, "th": 0.3, "dist": 2.6},
		{"id": "tv_off", "pos": $TV/PowerButton.global_position, "th": 0.25, "dist": 2.6},
		{"id": "servant", "pos": $Servant.global_position + Vector3(0, 1.0, 0), "th": 0.45, "dist": 2.2},
		{"id": "key", "pos": key_node.global_position, "th": 0.35, "dist": 2.0},
		{"id": "door1", "pos": Vector3(0, 1.1, -6), "th": 0.5, "dist": 2.2},
		{"id": "candle1", "pos": $Portrait1/Candle.global_position, "th": 0.35, "dist": 1.8},
		{"id": "candle2", "pos": $Portrait2/Candle.global_position, "th": 0.35, "dist": 1.8},
		{"id": "candle3", "pos": $Portrait3/Candle.global_position, "th": 0.35, "dist": 1.8},
		{"id": "exit", "pos": Vector3(0, 1.1, -18), "th": 0.5, "dist": 2.2},
	]
	_set_objective("LVL_11")
	haunts = preload("res://scripts/haunts.gd").new()
	haunts.L = self
	add_child(haunts)
	_lt("haunts")
	nursery = preload("res://scripts/nursery.gd").new()
	nursery.L = self
	add_child(nursery)
	_lt("детская")
	attic = preload("res://scripts/attic.gd").new()
	attic.L = self
	add_child(attic)
	_lt("чердак")
	var distant := preload("res://scripts/distant.gd").new()
	distant.L = self
	add_child(distant)
	hallp = preload("res://scripts/hall_puzzle.gd").new()
	hallp.L = self
	add_child(hallp)
	_lt("загадка холла")
	floor2 = preload("res://scripts/floor2.gd").new()
	add_child(floor2)
	floor2.setup(self)
	_lt("второй этаж")
	bath = preload("res://scripts/bathroom.gd").new()
	add_child(bath)
	bath.setup(self)
	_lt("ванная")
	doors = preload("res://scripts/doors.gd").new()
	doors.L = self
	add_child(doors)
	doors.add("door1", door1, 0.0, 1.6, Vector3(0, 1.1, -6), func(): return door1_open)
	doors.add("exit", exit_door, 0.0, 1.6, Vector3(0, 1.1, -18), func(): return events.has("nursery_open"))
	doors.add("land", get_node("F2LandPivot"), 0.0, 1.6, Vector3(3.0, -2.4, -34.2), func(): return phase == "floor2")
	doors.add("bath", bath.door_pivot, 0.0, bath.door_angle, Vector3(-0.8, -2.4, -36.8), func(): return bath.unlocked)
	doors.add("bath_in", bath.inner_pivot, bath.INNER_CLOSED, bath.INNER_OPEN, bath.INNER_C, func(): return phase == "floor2")
	bedroom = preload("res://scripts/bedroom.gd").new()
	add_child(bedroom)
	bedroom.setup(self)
	_lt("спальня Веры")
	thoughts = preload("res://scripts/thoughts.gd").new()
	thoughts.setup(self)
	var atmo := preload("res://scripts/atmosphere.gd").new()     # туман по полу, пыль, облака на луне, мелкие события
	add_child(atmo)
	atmo.setup(self)
	_lt("атмосфера")
	furn = preload("res://scripts/furniture.gd").new()          # мебель чердака и полочки холла (ящики, дверцы, крышки)
	add_child(furn)
	furn.setup(self)
	_lt("мебель")
	var dec := preload("res://scripts/decals.gd").new()          # подтёки, пятна, плесень по дому
	add_child(dec)
	dec.setup(self)
	_lt("декали")
	# тяжёлый подсвечник в прихожей издалека (со второго этажа сквозь стены) не нужен — экономим отрисовку
	for mi in get_node("HallCandlestick").find_children("*", "GeometryInstance3D", true, false):
		mi.visibility_range_end = 20.0
	_setup_zombie()
	if LIVING_ROOM_V2:
		var room := preload("res://scripts/living_room.gd").new()
		room.name = "LivingRoom"
		add_child(room)
		room.setup(self)
	tension = preload("res://scripts/living_tension.gd").new()
	add_child(tension)
	tension.setup(self)
	foyer = preload("res://scripts/foyer.gd").new()
	foyer.name = "Foyer"
	add_child(foyer)
	foyer.setup(self)
	memories = preload("res://scripts/foyer_case.gd").new()
	add_child(memories)
	memories.setup(self)
	preload("res://scripts/house_sightings.gd").new().setup(self)
	player.mouse_sens *= SETTINGS.get_sens()
	SETTINGS.apply_general()
	_lt("бегущая девочка, настройки")
	_lt_save()
	if (ANYA_TEST or "--anya-showcase" in OS.get_cmdline_user_args()) and not Engine.has_meta("chapter"):
		events["doorway"] = true             # пролёт призрака в проёме зала — не мешать показу
		var show := preload("res://scripts/anya_showcase.gd").new()
		add_child(show)
		show.setup(self)
	# выбрана глава в меню — переносим в её начало
	if Engine.has_meta("chapter"):
		var ch: int = Engine.get_meta("chapter")
		Engine.remove_meta("chapter")
		jump_chapter.call_deferred(ch)


## В коридоре на тебя бежит не зомби, а девочка-призрак (spirit.gd, анимация бега).
var run_girl: Node3D
func _setup_zombie() -> void:
	zombie.visible = false
	for c in zombie.get_children():
		c.queue_free()
	run_girl = preload("res://scripts/spirit.gd").new()
	zombie.add_child(run_girl)
	zombie_anim = null


func _zombie_start() -> void:
	events["zombie"] = true
	zombie_run = true
	zombie.global_position = Vector3(0, 0, -17.2)
	zombie.rotation.y = 0.0
	zombie.visible = true
	run_girl.play("run", 2.0, 0.0)
	run_girl.set_blood(0.8)
	_sfx("scream", -2.0, 1.35)
	run_girl.scream(1.2)
	player.flicker = 0.15
	bulb.light_energy = 0.0


## Коридор со свечами (CORRIDOR_RUN): вошёл и посмотрел вглубь с фонарём — Аня выбегает из темноты в конце
## коридора и, не сбавляя хода, бежит прямо в Мишу: влетает в него — удар, фонарь мигает, и её нет. Без крика.
## Вместо двух прежних появлений (стоит в конце коридора, после мигания — ближе). false — как было
## (метка в git до правки — corridor-before-run; бег с остановкой в шаге — коммит 41c803e).
const CORRIDOR_RUN := true
const CORR_RUN_FROM := Vector3(0.0, 0.0, -17.2)
const CORR_RUN_SPEED := 6.5          ## м/с (анимация бега ускоряется вместе с ней)
const CORR_RUN_HIT := 0.35           ## ближе — влетела в Мишу (лицо у самого объектива): исчезает, пока камера не вошла в голову
const CORR_LEAP := 1.7               ## с этого расстояния — прыжок в лицо: на бегу пригнулась, а тут взлетает
const CORR_LEAP_UP := 0.15           ##   на столько вверх (лицо — к глазам Миши)
const CORR_LEAP_TILT := 0.15         ##   и откидывается назад (рад) — лицом в объектив, а не макушкой
var corr_run := false
var _corr_step_t := 0.0
var _corr_pause := 0.0
var _corr_lamp: OmniLight3D


func _corridor_run() -> void:
	events["zombie"] = true                  # прежний бегущий призрак (RUNNER_ON) — уже был этот бег
	var g := run_girl
	zombie.global_position = CORR_RUN_FROM
	_face(zombie, player.global_position)
	if g.v3:
		g.hair_sim.reset()
		if g.skirt:
			g.skirt.reset()
	g.set_blood(0.6)
	g.set_shiver(0.0)
	_corr_pause = 0.52 if g.motion else 0.0
	if g.motion:
		g.begin_watch(-0.24)
	else:
		g.play("run", 1.3 * CORR_RUN_SPEED / 4.4, 0.0)
	if _corr_lamp == null:                   # еле заметный холодный отсвет — силуэт видно и вдали от фонаря
		_corr_lamp = OmniLight3D.new()
		_corr_lamp.light_color = Color(0.6, 0.7, 1.0)
		_corr_lamp.omni_range = 1.8
		_corr_lamp.position = Vector3(0, 1.3, 0.4)
		zombie.add_child(_corr_lamp)
	_corr_lamp.light_energy = 0.4
	zombie.visible = true
	corr_run = true
	_corr_step_t = 0.0
	player.flicker = 0.15
	_sfx3d("whisper", CORR_RUN_FROM + Vector3(0, 1.3, 0), -10.0, 1.2)


func _update_corr_run(delta: float) -> void:
	if not corr_run:
		return
	if _corr_pause > 0.0:
		_corr_pause -= delta
		if _corr_pause > 0.0:
			return
		run_girl.end_watch()
		run_girl.play("run", 1.3 * CORR_RUN_SPEED / 4.4, 0.045)
	var to: Vector3 = player.global_position - zombie.global_position
	to.y = 0.0
	var d := to.length()
	zombie.rotation.y = atan2(to.x, to.z)
	var left := d - minf(CORR_RUN_SPEED * delta, d)        # сколько останется после этого шага (по полу)
	if left <= CORR_RUN_HIT:
		# влетела: исчезает в этом же кадре — иначе камера оказалась бы внутри её головы
		corr_run = false
		_corr_hit()
		return
	zombie.global_position += to / maxf(d, 0.001) * (d - left)
	var k := smoothstep(0.0, 1.0, clampf((CORR_LEAP - left) / (CORR_LEAP - CORR_RUN_HIT), 0.0, 1.0))
	zombie.global_position.y = CORR_RUN_FROM.y + (CORR_LEAP_UP + (0.09 if run_girl.motion else 0.0)) * k
	zombie.rotation.x = -CORR_LEAP_TILT * k
	_corr_step_t -= delta
	if _corr_step_t <= 0.0 and k < 0.3:     # в прыжке шагов уже нет
		_corr_step_t = 0.14
		_sfx3d("thump", zombie.global_position, -6.0, randf_range(1.3, 1.5))
	player.shake = maxf(player.shake, clampf(1.0 - d / 10.0, 0.0, 1.0) * 0.3)


## Влетела в Мишу: удар, фонарь гаснет на миг — её нет.
func _corr_hit() -> void:
	var g := run_girl
	zombie.visible = false
	zombie.rotation.x = 0.0
	zombie.global_position.y = CORR_RUN_FROM.y
	_corr_lamp.light_energy = 0.0
	g.play("idle", 1.0, 0.0)                 # волосы снова живые (на бегу их физика стояла)
	g.ap.stop()
	player.flicker = 0.45
	player.shake = 1.0
	_sfx("whoosh", -2.0, 0.85)
	_sfx("thump", -6.0, 0.7)
	_sfx("whisper", -10.0, 1.1)


func _update_zombie(delta: float) -> void:
	_update_corr_run(delta)
	if not zombie_run:
		return
	var to: Vector3 = player.global_position - zombie.global_position
	to.y = 0
	var d := to.length()
	zombie.rotation.y = atan2(to.x, to.z)
	zombie.global_position += to / max(d, 0.001) * 7.5 * delta
	zombie_step_t -= delta
	if zombie_step_t <= 0.0:
		zombie_step_t = 0.27
		_sfx3d("thump", zombie.global_position, -2.0, randf_range(1.3, 1.5))
	player.shake = max(player.shake, clamp(1.0 - d / 10.0, 0.0, 1.0) * 0.4)
	if d < 1.3:
		# в последний момент исчезает
		zombie_run = false
		zombie.visible = false
		if zombie_anim:
			zombie_anim.stop()
		player.flicker = 0.35
		player.shake = 1.0
		red_flash.color.a = 0.6
		create_tween().tween_property(red_flash, "color:a", 0.0, 0.8)
		_sfx("sting", 0.0)
		_sfx("scream", -6.0, 0.8)


# ---------------- HUD ----------------
func _build_hud() -> void:
	var post := CanvasLayer.new()
	post.layer = 1
	add_child(post)
	var grain := ColorRect.new()
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grain_mat = ShaderMaterial.new()
	grain_mat.shader = load("res://shaders/grain.gdshader")
	grain.material = grain_mat
	post.add_child(grain)

	hud = CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	obj_label = _label(18, Color(0.6, 0.57, 0.5))
	obj_label.position = Vector2(20, 16)
	hud.add_child(obj_label)
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.45)
	dot.size = Vector2(4, 4)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position -= Vector2(2, 2)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(dot)
	aim_dot = dot
	hint_label = _label(18, Color(0.85, 0.82, 0.75))
	hint_label.set_anchors_preset(Control.PRESET_CENTER)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.position = Vector2(-200, 30)
	hint_label.size = Vector2(400, 30)
	FONTS.subtitle(hint_label)
	hud.add_child(hint_label)
	msg_label = _label(22, Color(0.9, 0.87, 0.8))
	msg_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	msg_label.position = Vector2(-400, -120)
	msg_label.size = Vector2(800, 80)
	FONTS.subtitle(msg_label)
	hud.add_child(msg_label)

	note_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.8, 0.69)
	sb.set_content_margin_all(28)
	note_panel.add_theme_stylebox_override("panel", sb)
	note_panel.set_anchors_preset(Control.PRESET_CENTER)
	note_panel.position = Vector2(-300, -230)
	note_panel.size = Vector2(600, 460)
	note_label = _label(19, Color(0.17, 0.13, 0.09))
	FONTS.set_font(note_label, FONTS.HAND, 1.35)          # записки — от руки
	note_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	note_label.custom_minimum_size = Vector2(544, 0)
	note_panel.add_child(note_label)
	note_panel.visible = false
	hud.add_child(note_panel)

	red_flash = ColorRect.new()
	red_flash.color = Color(0.6, 0, 0, 0)
	red_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	red_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(red_flash)
	scare_rect = TextureRect.new()
	scare_rect.texture = load("res://textures/scare_face.png")
	scare_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scare_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scare_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	scare_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scare_rect.visible = false
	hud.add_child(scare_rect)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(fade)
	create_tween().tween_property(fade, "color:a", 0.0, 2.0)

	end_box = VBoxContainer.new()
	end_box.set_anchors_preset(Control.PRESET_CENTER)
	end_box.position = Vector2(-300, -80)
	end_box.size = Vector2(600, 160)
	end_title = _label(48, Color(0.64, 0.08, 0.05))
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_text = _label(20, Color(0.7, 0.66, 0.6))
	end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preload("res://scripts/flicker.gd").apply_font(end_title)
	end_box.add_child(end_title)
	end_box.add_child(end_text)
	end_box.visible = false
	hud.add_child(end_box)


func _label(sz: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _set_objective(t: String) -> void:
	obj_label.text = tr("LVL_12") + tr(t)
	grain_mat.set_shader_parameter("gallery", 1.0 if phase == "corridor" else 0.0)
	# Тёплая бумага и медь на фоне холодной дымки. В следующих комнатах — штатные цвета.
	if phase == "corridor":
		obj_label.add_theme_color_override("font_color", Color("d4b99a"))
		obj_label.add_theme_color_override("font_outline_color", Color("1a0e0d"))
		obj_label.add_theme_constant_override("outline_size", 4)
		hint_label.add_theme_color_override("font_color", Color("ffddae"))
		hint_label.add_theme_color_override("font_outline_color", Color("210d0b"))
		msg_label.add_theme_color_override("font_color", Color("eee2cf"))
	elif obj_label.has_theme_constant_override("outline_size"):
		obj_label.remove_theme_constant_override("outline_size")
		obj_label.remove_theme_color_override("font_outline_color")
		obj_label.add_theme_color_override("font_color", Color(0.6, 0.57, 0.5))
		hint_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
		FONTS.subtitle(hint_label)
		msg_label.add_theme_color_override("font_color", Color(0.9, 0.87, 0.8))


func _say(t: String, sec := 3.5) -> void:
	if thoughts:
		thoughts.on_say(t)
	msg_label.text = tr(t)
	_voice(t)
	msg_label.modulate.a = 1.0
	msg_timer = sec
	# есть озвучка — субтитр держится, пока звучит голос
	var st := SETTINGS.voice(t)
	if st:
		msg_timer = maxf(sec, st.get_length() - 0.5)


# ---------------- звук ----------------
func _setup_audio() -> void:
	SETTINGS.master_fx(true)                     # одна реверберация + лимитер (не копятся при перезагрузке)
	# Фон следующих глав, на первом этаже его заменяют записи living_audio.
	drone = AudioStreamPlayer.new()
	drone.stream = _loop_stream("dread")
	drone.volume_db = -8.0
	add_child(drone)
	# дом «живёт»: дождь по окнам, ветер в трубе, гул старой проводки
	for l in [["rain_window", -13.0], ["chimney", -15.0], ["house_hum", -16.0]]:
		var a := AudioStreamPlayer.new()
		a.stream = _loop_stream(l[0])
		a.volume_db = l[1]
		add_child(a)
		amb_layers[l[0]] = a
	living_audio._set_floor(living_audio.first_floor())


func _loop_stream(n: String) -> AudioStream:
	var st: AudioStreamOggVorbis = load("res://audio/house/%s.ogg" % n)
	st.loop = true
	return st


## Вокруг тихо уже sec секунд: нет громких звуков, катсцен и скримеров.
func quiet_for(sec: float) -> bool:
	return time_now - last_loud > sec and not busy and scare_t < 0.0 and not shade.visible \
		and (not tension or not tension.blocks_house())


## Звук по имени; если есть варианты (giggle_2.wav, giggle_3.wav…) — каждый раз случайный.
func _stream(n: String) -> AudioStream:
	if phase == "attic":
		var sample: AudioStream = attic.audio.recording(n)
		if sample: return sample
	if living_audio and living_audio.first_floor():
		var take: AudioStream = living_audio.recording(n)
		if take:
			return take
	if not sfx_cache.has(n):
		var v := [load("res://audio/%s.wav" % n)]
		for i in range(2, 6):
			var pth := "res://audio/%s_%d.wav" % [n, i]
			if ResourceLoader.exists(pth):
				v.append(load(pth))
		sfx_cache[n] = v
	var arr: Array = sfx_cache[n]
	return arr[randi() % arr.size()]


func _sfx(n: String, db := 0.0, pitch := 1.0, force := false) -> void:
	if hush and not force:
		return
	if n == "sting" and (not living_audio or living_audio.attenuation <= 0.5):                  # скрипичный «удар» при испуге убран — вместо него шёпот у самого уха
		n = "whisper"
		db -= 3.0
	if n in LOUD and db > -12.0:
		last_loud = time_now
	if living_audio and living_audio.attenuation > 0.5:
		match n:
			"click": living_audio.near("switch", -14, clampf(pitch, 0.83, 1.14))
			"pickup": living_audio.near("key", -10)
			"page": living_audio.paper()
			"door": living_audio.at("door", Vector3(0, 1.1, -5.87), -7)
			"bang": living_audio.at("bang", Vector3(0,1.1,-5.87),-5,pitch)
			"knock": living_audio.at(living_audio.variant("tap", 3), Vector3(0, 1.1, -5.87), -10)
			"whisper", "whisper_harsh": living_audio.close_breath()
			"heartbeat": living_audio.near("pulse", -13)
			"sting": living_audio.near("shade", -11)
			"drag": living_audio.at("drag", shade.global_position, -10)
			"scream": living_audio.near("rupture", -6)
		return
	var p := AudioStreamPlayer.new()
	p.stream = _stream(n)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _sfx3d(n: String, pos: Vector3, db := 0.0, pitch := 1.0, force := false) -> void:
	if n == "sting":
		n = "whisper"
		db -= 3.0
	if hush and not force:
		return
	if n in LOUD and db > -12.0:
		last_loud = time_now
	if living_audio and living_audio.attenuation > 0.5:
		match n:
			"step0", "step1", "step2", "step3": living_audio.at(living_audio.variant("floor", 4), pos, db - 4.0, pitch)
			"knock": living_audio.at(living_audio.variant("tap", 3), pos, db - 8.0)
			"whisper": living_audio.at(living_audio.variant("breath", 2), pos, db - 6.0, pitch)
			"whoosh": living_audio.at("shade", pos, db - 5.0, pitch)
			"breath_dark": living_audio.close_breath()
			"door": living_audio.at("door", pos, db)
			"creak": living_audio.at(living_audio.variant("board", 3), pos, db - 4.0, maxf(0.75, pitch))
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _stream(n)
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 3.0
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func _on_step() -> void:
	if phase == "floor2" and not hush and not bedroom.sealed:
		var tiled := player.global_position.z < -38.42
		var step: String = living_audio.variant("step" if tiled else "floor",4)
		_sfx("floor1/"+step,-7. if tiled else -8.,randf_range(1.08,1.17) if tiled else randf_range(.93,1.02))
		return
	if phase == "attic":
		_sfx(living_audio.variant("step",4), -9.0, randf_range(.96,1.04), true)
		return
	if foyer and player.global_position.z > 0.46 and player.global_position.z < 6.0:
		foyer.foley.step()
		return
	if living_audio.first_floor():
		living_audio.step()
		return
	_sfx("step%d" % (randi() % 4), -10.0, randf_range(0.9, 1.1), true)     # свои шаги слышны всегда
	if randf() < 0.07:
		_sfx("creak", -18.0, randf_range(0.8, 1.2))


# ---------------- взаимодействие ----------------
func _target() -> String:
	var cam_pos: Vector3 = player.cam.global_position
	var fwd: Vector3 = player.forward()
	var best := ""
	var best_a := 9.0
	for t in targets:
		if not _target_ok(t.id):
			continue
		var d: Vector3 = t.pos - cam_pos
		if d.length() > t.dist:
			continue
		var a: float = fwd.angle_to(d)
		if a < t.th and a < best_a:
			if memories and (t.id.begins_with("photo") or t.id.begins_with("fp_") or t.id=="h_clock"):
				if not memories.can_reach(t.id,t.pos):
					continue
			best_a = a
			best = t.id
	return best


func _target_ok(id: String) -> bool:
	if id.begins_with("n_"):
		return nursery.target_ok(id)
	if id.begins_with("a_"):
		return attic.target_ok(id)
	if id.begins_with("fn_"):
		return furn.target_ok(id)
	if id.begins_with("f_"):
		return floor2.target_ok(id)
	if id.begins_with("h_"):
		return hallp.target_ok(id)
	if id.begins_with("b_"):
		return bath.target_ok(id)
	if id.begins_with("d_"):
		return doors.target_ok(id)
	if id.begins_with("v_"):
		return bedroom.vroom.target_ok(id)
	match id:
		"tv_off": return tv_on
		"servant": return phase == "intro" or phase == "hall"
		"key": return key_node.visible and phase == "key"
		"note2": return phase != "intro" and phase != "hall"
		"door1": return not door1_open
		"phone": return extra_hints.has("phone")
		"exit": return not events.has("nursery_open")
		"candle1", "candle2", "candle3": return phase == "corridor" and not candles_lit[int(id.right(1)) - 1]
	return true


func _interact() -> void:
	if busy:
		return
	if note_panel.visible:
		note_panel.visible = false
		return
	var t := _target()
	match t:
		"note":
			_show_note(NOTE_TEXT)
		"note2":
			_show_note(NOTE2_TEXT)
		"photo1", "photo2", "photo3", "fp_gram", "fp_glass":
			memories.open(t)
		"tv":
			_tv_next()
		"tv_off":
			_tv_power(false)
		"servant":
			living_audio.at("latch", $Servant.global_position + Vector3.UP, -12, 0.84)
			_say("LVL_16")
		"key":
			key_node.visible = false
			has_key = true
			inv.add("key")
			_sfx("pickup", -6.0)
			_say("LVL_17")
			hallp.got_shard()
			phase = "door"
			memories.refresh()
		"door1":
			if not has_key:
				_sfx("knock", -10.0)
				_say("LVL_19")
			else:
				door1_open = true
				inv.remove("key")
				living_audio.open_door(Vector3(0,1.1,-5.87),1.18)
				create_tween().tween_property(door1, "rotation:y", 1.6, 1.6).set_trans(Tween.TRANS_SINE)
				phase = "corridor"
				SETTINGS.reach(2)
				_set_objective("LVL_20")
		"candle1", "candle2", "candle3":
			if not hallp.need_matches():
				_light_candle(int(t.right(1)))
		"exit":
			if not exit_unlocked:
				_sfx("knock", -10.0)
				_say("LVL_21")
			else:
				_open_nursery()
		_:
			haunts.interact(t)
			nursery.interact(t)
			attic.interact(t)
			floor2.interact(t)
			hallp.interact(t)
			bath.interact(t)
			doors.interact(t)
			bedroom.vroom.interact(t)
			furn.interact(t)


## Записка целиком помещается на экран: шрифт уменьшается под длинный текст, лист — по центру.
func _fit_note() -> void:
	var f: Font = note_label.get_theme_font("font")
	var w: float = note_label.custom_minimum_size.x
	var maxh := 560.0                                   # экран 720 по высоте, поля листа — 56
	var sz := 25 if FONTS.ENABLED else 19
	var h := 0.0
	while true:
		h = f.get_multiline_string_size(note_label.text, HORIZONTAL_ALIGNMENT_LEFT, w, sz).y * 1.08   # интервал Label чуть больше
		if h <= maxh or sz <= 14:
			break
		sz -= 1
	note_label.add_theme_font_size_override("font_size", sz)
	# лист привязан к центру экрана: отступы от центра, высота — по тексту
	var ph: float = maxf(h + 56.0, 200.0)
	note_panel.offset_left = -300.0
	note_panel.offset_right = 300.0
	note_panel.offset_top = -ph * 0.5
	note_panel.offset_bottom = ph * 0.5


func _show_note(text: String) -> void:
	inv.add_note(text)
	note_label.text = tr(text)
	_fit_note()
	_sfx("page", -6.0)
	_voice(text)
	note_panel.visible = true
	_sfx("creak", -20.0, 1.5)


# ---------------- призрак: появления и исчезновения ----------------
func _sees(p: Vector3, max_angle := 0.5, need_light := true) -> bool:
	var to: Vector3 = p - player.cam.global_position
	if player.forward().angle_to(to) > max_angle:
		return false
	var q := PhysicsRayQueryParameters3D.create(player.cam.global_position, p)
	q.exclude = [player.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	return player.is_light_lit() or not need_light or to.length() < 2.0


## Призрак «краем глаза»: сбоку, в поле зрения, но не там, куда смотришь.
## Шёпот с его стороны и мигание фонаря цепляют взгляд; посмотрел прямо — исчез.
func _glance_ghost() -> void:
	if shade.visible or busy or phase != "hall" or code_progress >= CHANNEL_CODE.size():
		return
	# За правым или левым косяком со стороны прихожей. Не появляться в поле зрения.
	if watcher.motion and player.global_position.z < -1.45:
		var side := -1.0 if player.global_position.x > 0.0 else 1.0
		var jamb := Vector3(side * 0.57, 0.0, 0.34)
		if player.forward().angle_to(jamb + Vector3.UP * 1.4 - player.cam.global_position) > 1.48:
			_shade_show(jamb, "jamb")
			living_audio.at("breath1", jamb + Vector3.UP * 1.4, -7.0, 0.86)
			return
	var fwd: Vector3 = player.forward()
	fwd.y = 0.0
	fwd = fwd.normalized()
	var best := Vector3.ZERO
	var best_room := 0.0
	for a in [0.62, -0.62, 0.5, -0.5, 0.75, -0.75]:
		var dir := fwd.rotated(Vector3.UP, a)
		var r := _room_toward(dir, 2.8)
		if r > best_room + 0.05:
			best_room = r
			best = dir
	if best_room < 1.2:
		return
	var pos := player.global_position + best * best_room
	_shade_show(Vector3(pos.x, player.global_position.y, pos.z), "glance")
	living_audio.at("breath0", pos + Vector3(0, 1.4, 0), -8.0, 0.92)
	player.flicker = 0.2


## Первое появление: за проёмом зала, сгорбившись, медленно проходит полупрозрачная фигура
## (через весь проём, слева направо) и растворяется. Отдельный призрак — shade не трогаем.
## Создаётся заранее (_prep_pass_ghost), чтобы в момент появления не было подгрузки и компиляции шейдера.
var pass_g: Node3D
var pass_lamp: OmniLight3D
const PASS_A := Vector3(-1.4, 0, -1.6)
const PASS_B := Vector3(1.6, 0, -1.6)


func _prep_pass_ghost() -> void:
	pass_g = preload("res://scripts/spirit.gd").new()
	add_child(pass_g)
	pass_g.set_ghostly(0.55)
	pass_g.set_blood(0.2)
	pass_g.set_eyes(0.0)
	pass_g._p("rim", 0.18)
	pass_lamp = OmniLight3D.new()          # еле заметный холодный отсвет — видно и без фонаря
	pass_lamp.light_color = Color(0.6, 0.7, 1.0)
	pass_lamp.light_energy = 0.0
	pass_lamp.omni_range = 1.8
	pass_lamp.position = Vector3(0, 1.3, 0.3)
	pass_g.add_child(pass_lamp)
	# «прогрев»: пару кадров рисуем её крошечной в проёме — шейдер скомпилируется сейчас, а не в момент появления
	pass_g.global_position = PASS_A.lerp(PASS_B, 0.5) + Vector3(0, 1.2, 0)
	pass_g.scale = Vector3.ONE * 0.001
	pass_g.play("walk", 0.9, 0.0)
	for i in 3:
		await get_tree().process_frame
	pass_g.visible = false
	pass_g.scale = Vector3.ONE
	pass_g.set_process(false)
	pass_g.ap.stop()


func _shade_show(pos: Vector3, mode: String) -> void:
	watcher.end_watch()
	_shade_light(mode == "glance")
	shade.global_position = pos
	shade.visible = true
	_face(shade, player.global_position)
	shade_mode = mode
	_beam_t = 0.0
	_can_step = mode != "behind"
	if watcher.motion and mode in ["jamb", "peek", "glance", "behind"]:
		var lean := -signf(pos.x) if mode == "jamb" else 0.36
		watcher.begin_watch(lean)
		_shade_lamp.light_energy = 0.12 if mode != "glance" else 0.23
	shade_t = 0.0
	shade_seen_t = 0.0


## Слабый холодный свет на призраке — чтобы его было видно вне луча фонаря.
var _shade_lamp: OmniLight3D
func _shade_light(on: bool) -> void:
	if _shade_lamp == null:
		_shade_lamp = OmniLight3D.new()
		_shade_lamp.light_color = Color(0.6, 0.7, 1.0)
		_shade_lamp.omni_range = 2.2
		_shade_lamp.position = Vector3(0, 1.5, 0.5)
		shade.add_child(_shade_lamp)
	_shade_lamp.light_energy = 0.7 if on else 0.0


func _shade_hide(sting := false, flicker := true) -> void:
	watcher.end_watch()
	if flicker:
		player.flicker = 0.25
		_sfx("click", -8.0)
	shade.visible = false
	shade_mode = ""
	_shade_light(false)
	if sting:
		_sfx("sting", -4.0)
		player.shake = 0.5


## Один шаг за спину, только когда обе точки вне кадра и есть место для фигуры.
func _step_behind() -> void:
	var pos := _behind_player(1.75)
	if pos.z < -5.6 or pos.z > -0.45 or player.global_position.distance_to(pos) < 1.15:
		return
	if player.forward().angle_to(pos + Vector3.UP * 1.4 - player.cam.global_position) < 1.65:
		return
	var shape := CapsuleShape3D.new()
	shape.radius = 0.27
	shape.height = 1.58
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform.origin = pos + Vector3.UP * 0.85
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return
	_shade_show(pos, "behind")
	living_audio.at("floor2", pos, -8.0, 0.81)


func _update_watcher(delta: float, dist: float) -> void:
	if busy or phase != "hall" or tv_scare or code_progress >= CHANNEL_CODE.size():
		_shade_hide(false, false)
		return
	var head: Vector3 = watcher.watch_point
	var looked := _sees(head, 0.44, false)
	watcher.in_beam = looked and player.is_light_lit() and player.forward().angle_to(head - player.cam.global_position) < 0.26
	_beam_t = move_toward(_beam_t, 1.0 if watcher.in_beam else 0.0, delta)
	if looked:
		shade_seen_t += delta
	if dist < 0.95 or _beam_t >= 0.85 or shade_seen_t > (0.98 if shade_mode == "behind" else 2.2):
		living_audio.at("sigh", head, -12.0, 0.82)
		_shade_hide(shade_mode == "behind")
	elif shade_t > 10.0:
		_shade_hide(false, false)
	elif _can_step and shade_seen_t > 0.16 and player.forward().angle_to(head - player.cam.global_position) > 1.65:
		# Проверка физики ровно один раз за появление, даже если место занято.
		_can_step = false
		_step_behind()


func _update_shade(delta: float) -> void:
	if not shade.visible:
		return
	shade_t += delta
	if watcher.motion and shade_mode in ["glance", "peek", "behind", "jamb"]:
		_update_watcher(delta, shade.global_position.distance_to(player.global_position))
		return
	var head: Vector3 = shade.global_position + Vector3(0, 1.5, 0)
	var seen := _sees(head, 0.55)
	if seen:
		shade_seen_t += delta
	var dist: float = (shade.global_position - player.global_position).length()
	match shade_mode:
		"doorway":
			# стоит в проёме зала, исчезает, когда на него посветили или подошли
			if shade_seen_t > 0.7 or dist < 2.8:
				_shade_hide(false)
				_sfx("whisper", -10.0)
		"behind":
			# стоит за спиной: исчезает, как только игрок обернулся
			if _sees(head, 0.6, false):
				_shade_hide(true)
			elif shade_t > 7.0:
				_shade_hide(false, false)
				_sfx("whisper", -6.0)
		"corridor_far":
			# в конце коридора; при мигании фонаря становится ближе, потом исчезает
			if shade_seen_t > 1.2 and not events.has("corridor_step"):
				events["corridor_step"] = true
				player.flicker = 0.5
				_sfx("click", -8.0)
				shade.global_position = Vector3(0, 0, -12.5)
				_face(shade, player.global_position)
				shade_seen_t = 0.0
				_sfx("drag", -4.0)
			elif events.has("corridor_step") and (shade_seen_t > 0.8 or dist < 3.0):
				_shade_hide(true)
		"flash":
			if shade_t > 1.6 or dist < 2.0:
				_shade_hide(false)
		"glance":
			# краем глаза: посмотрел прямо — исчез со щелчком фонаря
			if _sees(head, 0.3, false):
				_shade_hide(true)
			elif shade_t > 8.0:
				_shade_hide(false, false)
		"peek":
			if shade_seen_t > 0.35:
				_shade_hide(false)
				_sfx("whisper", -6.0)
			elif shade_t > 12.0:
				_shade_hide(false, false)
	_face(shade, player.global_position)


func _face(n: Node3D, target: Vector3) -> void:
	var d := target - n.global_position
	n.rotation.y = atan2(d.x, d.z)


func _behind_player(d := 1.3) -> Vector3:
	var back: Vector3 = -player.forward()
	back.y = 0
	back = back.normalized()
	# не ставить призрака в стену: сзади стена близко — пробуем чуть вбок, где больше места
	var best := back
	var room := _room_toward(back, d)
	if room < d:
		for a in [0.7, -0.7, 1.2, -1.2]:
			var dir := back.rotated(Vector3.UP, a)
			var r := _room_toward(dir, d)
			if r > room + 0.05:
				room = r
				best = dir
	return player.global_position + best * clampf(room, 0.45, d)


## Сколько места (до стены) в направлении dir, не больше d.
func _room_toward(dir: Vector3, d: float) -> float:
	var from: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (d + 0.45))
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return d
	return from.distance_to(hit.position) - 0.45


func _check_events() -> void:
	# 3. зомби: игрок светит в конец коридора — он с рёвом несётся из темноты
	if RUNNER_ON and phase == "corridor" and events.has("corridor_step") and not shade.visible and not events.has("zombie") \
			and player.global_position.z > -11.0 and player.forward().z < -0.85 and player.is_light_lit():
		if not events.has("zombie_wait"):
			events["zombie_wait"] = time_now
		elif time_now - float(events["zombie_wait"]) > 1.5:
			_zombie_start()
	# 2. в коридоре: фигура в самом конце (CORRIDOR_RUN — Аня бежит на тебя из темноты)
	if phase == "corridor" and not events.has("corridor") and player.global_position.z < -6.6:
		if CORRIDOR_RUN:
			# ждём, пока посмотрит вглубь коридора с фонарём (полсекунды) — иначе бег пройдёт мимо глаз;
			# ушёл далеко вглубь, так и не посмотрев, — бега уже не будет (разбежаться негде)
			var far: Vector3 = CORR_RUN_FROM + Vector3(0, 1.2, 0)
			if player.global_position.z < -12.5:
				events["corridor"] = true
			elif player.forward().angle_to(far - player.cam.global_position) < 0.4 and player.is_light_lit() and not busy:
				if not events.has("corr_run_wait"):
					events["corr_run_wait"] = time_now
				elif time_now - float(events["corr_run_wait"]) > 0.5:
					events["corridor"] = true
					_corridor_run()
			else:
				events.erase("corr_run_wait")
		else:
			events["corridor"] = true
			_shade_show(Vector3(0, 0, -16.8), "corridor_far")
			_sfx("sting", -8.0)


# ---------------- телевизор и Гость ----------------
## Видео передач крутятся в невидимом SubViewport (только как текстура для экрана), звук — из самого телевизора.
func _setup_tv_shows() -> void:
	if not TV_SHOWS:
		return
	var holder := SubViewport.new()
	holder.size = Vector2i(4, 4)
	holder.disable_3d = true
	add_child(holder)
	for path in TV_SHOW_VIDEO:
		var v := VideoStreamPlayer.new()
		if ResourceLoader.exists(path):
			v.stream = load(path)
		v.loop = true
		v.volume_db = -80.0                   # озвучку ведёт living_audio.gd
		holder.add_child(v)
		tv_videos.append(v)


## Включить передачу i (0..2) или выключить (-1).
func _tv_set_show(i: int) -> void:
	if not TV_SHOWS or i == tv_show:
		return
	tv_show = i
	for k in tv_videos.size():
		if k == i and tv_videos[k].stream:
			tv_videos[k].play()
		else:
			tv_videos[k].stop()
	if i < 0:
		_tv_img(null)


func _tv_next() -> void:
	if tension.pending or tension.active != "":
		tension.cancel()
	if not tv_on:
		_tv_power(true)
	else:
		channel = channel % 9 + 1
		living_audio.tune(channel)
	dwell = 0.0
	dwell_done = false
	memories.on_switch()
	tv_label.text = str(channel)


func _tv_power(on: bool) -> void:
	if not on and phase == "hall":
		tension.cancel()
	dwell = 0.0
	dwell_done = false
	memories.on_switch()
	living_audio.switch(on)
	tv_on = on
	tv_label.visible = on
	tv_label.text = str(channel)
	tv_light.light_energy = 0.0
	if on:
		if phase == "intro":
			phase = "hall"
			memories.refresh()
			if not memories.ready_for_tv():
				_say("FP_BEFORE",3.5)
	else:
		_tv_set_show(-1)
		_tv_pic(Color(0.02, 0.02, 0.025))


## Картинка на экране телевизора: цвет передачи и сколько «снега».
func _tv_pic(col: Color, noise := 0.0) -> void:
	tv_mat.set_shader_parameter("tint", col)
	tv_mat.set_shader_parameter("noise_amt", noise)


## Изображение на экране телевизора; null — убрать.
func _tv_img(tex: Texture2D) -> void:
	tv_mat.set_shader_parameter("img", tex)
	tv_mat.set_shader_parameter("has_img", 1.0 if tex else 0.0)


func _update_tv(delta: float) -> void:
	if not tv_on or tv_scare:
		return
	if dwell_done and dwell < memories.SHOW_TIME:
		# Краткая помеха после ошибки должна закончиться даже на принятом канале.
		dwell += delta
	elif not dwell_done and not (busy or player.frozen or note_panel.visible or inv.is_open):
		if memories.watching():
			dwell += delta
		else:
			dwell = 0.0
	if dwell < memories.SHOW_TIME:
		_tv_set_show(-1)
		var g := randf_range(0.25, 0.7)
		_tv_pic(Color(g, g, g * 1.05), 1.0)
		tv_light.light_energy = g * 1.5
		return
	var si: int = CHANNEL_CODE.find(channel) if TV_SHOWS else -1
	if si >= 0 and si < tv_videos.size() and tv_videos[si].stream:
		# его передача: чёрно-белая запись 70-х и музыка
		_tv_set_show(si)
		_tv_img(tv_videos[si].get_video_texture())
		_tv_pic(Color(0.62, 0.62, 0.6), 0.07)
		tv_light.light_energy = 0.75 + 0.15 * sin(Time.get_ticks_msec() * 0.004)
	else:
		_tv_set_show(-1)
		_tv_pic(Color.from_hsv(channel / 9.0, 0.35, 0.55), 0.12)
		tv_light.light_energy = 0.9
	if dwell_done or busy or player.frozen or note_panel.visible or inv.is_open:
		return
	dwell_done = true
	if code_progress >= CHANNEL_CODE.size():
		return
	if not memories.ready_for_tv():
		memories.received(tr("FP_BEFORE"))
		return
	if channel == CHANNEL_CODE[code_progress]:
		# его передача (по порядку лет на фото): пустое кресло поворачивается к экрану
		tv_found.append(channel)
		code_progress = tv_found.size()
		living_audio.at("latch", $Servant.global_position + Vector3.UP, -7, 0.94 + 0.05*code_progress)
		hallp.tv_found(code_progress)
		memories.received(tr("FP_ONAIR")%code_progress)
		memories.refresh()
		if code_progress >= CHANNEL_CODE.size():
			_solve_tv()
		else:
			tension.on_channel(code_progress)
	elif channel in tv_found:
		memories.received(tr("FP_KEEP"))
	else:
		# Шум или чужая передача могут напугать, но принятые передачи сохраняются.
		memories.received(tr("FP_LATER" if channel in CHANNEL_CODE else "FP_OFFAIR"))
		hallp.tv_mistake()


func _update_guest(delta: float) -> void:
	return
	if not guest.visible and guest_hidden_t < 0.0:
		return
	# после второго верного канала: кресло пустеет, пока на него не смотрят, и Гость возвращается, когда отвернёшься
	if guest_hidden_t >= 0.0:
		var chair := Vector3(-0.3, 1.0, -3)
		var looking: bool = player.forward().angle_to(chair - player.cam.global_position) < 0.7
		if guest_hidden_t == 0.0 and not looking:
			guest.visible = false
			guest_hidden_t = 0.001
		elif guest_hidden_t > 0.0:
			if looking:
				guest_hidden_t += delta
			elif guest_hidden_t > 1.2:
				guest.visible = true
				guest_hidden_t = -1.0
				_sfx3d("creak", chair, -6.0, 0.8)


# Два пика крика в tv_scream.wav. Захват начинается через 0,36 с, обрыв на 2,28 с.
const TV_FLIGHT := 0.36
const TV_ATTACK := 2.28


## Используем уже загруженную Аню из дверного проёма. К этому моменту её проход завершён.
func _tv_lunge() -> void:
	var g := pass_g
	var cam: Camera3D = player.cam
	var screen := tv_screen.global_position
	var eye := cam.global_position
	var ahead := -cam.global_basis.z
	var right := cam.global_basis.x
	var origin := screen + tv_screen.global_basis.z * 0.09
	# Если игрок отвернулся, Аня врывается в кадр сбоку, не пролетая через камеру.
	var from_glass := (origin - eye).dot(ahead) >= 0.32
	if not from_glass:
		var side := 1.0 if right.dot(origin - eye) > 0.0 else -1.0
		origin = eye + ahead * 0.85 + right * side * 1.05
	var yaw := atan2(eye.x - origin.x, eye.z - origin.z)
	var goal_yaw := atan2(-ahead.x, -ahead.z)
	g.set_ghostly(0.0)
	if from_glass and g.v3:
		# Проём чуть меньше стекла из-за скруглений кинескопа и рамки.
		var glass := tv_screen.mesh as QuadMesh
		g._p("tv_from_world", Projection(tv_screen.global_transform.affine_inverse()))
		g._p("tv_half_size", glass.size * 0.42)
	g.set_blood(0.8)
	g.set_eyes(0.36)
	g.play_from("reach", 1.2, 0.8)
	g.set_process(true)
	g.visible = true
	g.watch_head = false
	g.murmur = false
	g.scream(TV_ATTACK)
	var roll := cam.rotation.z
	var near_plane := cam.near
	cam.near = minf(near_plane, 0.016) # пальцы у висков попадают ближе обычной плоскости отсечения
	var up := cam.global_basis.y
	var pitch := asin(ahead.y)
	var snap := func(sec: float):
		return exp(-maxf(sec, 0.0) * 8.0) * sin(maxf(sec, 0.0) * 21.0)

	var hands: Array[SkeletonModifier3D] = []
	if g.v3:
		for side in ["R", "L"]:
			var hand := preload("res://scripts/spirit3_reach.gd").new()
			hand.side = side
			g.sk.add_child(hand)
			g.sk.move_child(hand, g.face.get_index())
			hands.append(hand)
	var move := func(sec: float):
		var t := minf(sec / TV_FLIGHT, 1.0)
		var k := t * (0.65 + 0.35 * t)
		var grab := smoothstep(0.29, 0.48, sec)
		var pull := smoothstep(0.43, 0.63, sec) - smoothstep(0.89, 1.19, sec)
		var second := smoothstep(1.16, 1.34, sec)
		var jerk: float = snap.call(sec - TV_FLIGHT) - 0.55 * snap.call(sec - 1.22)
		cam.rotation.z = roll + 0.084 * jerk + grab * (0.017 * sin(9.0 * sec) + 0.009 * sin(31.0 * sec))
		var size := lerpf(0.56, 1.0, smoothstep(0.0, 0.84, t))
		var tilt := lerpf(0.93, 0.06 + pitch, smoothstep(0.30, 1.0, t))
		tilt += grab * (0.026 * sin(17.0 * sec) - 0.065 * second)
		var facing := lerp_angle(yaw, goal_yaw, k)
		if from_glass:
			facing = lerp_angle(tv_screen.global_rotation.y, facing, smoothstep(0.06, 0.62, t))
		var rot := Basis(Vector3.UP, facing) * Basis(Vector3.RIGHT, tilt)
		var cant := -0.16 + 0.24 * t + grab * (0.059 * sin(7.0 * sec) - 0.17 * second)
		rot = rot * Basis(Vector3.BACK, cant)
		# Ведём по дуге лицо, а не ступни. В начале тело скрыто за стеклом.
		var depth := 0.335 - 0.068 * pull - 0.088 * second - 0.028 * jerk
		var target := eye + ahead * depth + up * 0.026
		target += right * grab * (0.008 * sin(15.0 * sec) - 0.012)
		if grab > 0.0:
			g.mouth = 1.0 - 0.38 * (smoothstep(1.01, 1.17, sec) - second)
			g.set_shiver(0.42 + 0.36 * second)
			if g.v3:
				g.face.claw = 0.32 + 0.19 * second
		var face := origin.lerp(target, k) + Vector3.UP * (0.095 * sin(t * PI))
		if from_glass:
			# На первом кадре скелет ещё меняет позу. Начинаем за стеклом.
			face -= tv_screen.global_basis.z * (0.52 * (1.0 - smoothstep(0.085, 0.24, t)))
		if g.hair_sim:
			g.hair_sim.influence = 0.38 * smoothstep(0.20, 0.65, t)
		g.global_transform = Transform3D(rot.scaled(Vector3.ONE * size), face - rot * Vector3(0, 1.44, 0.13) * size)
		var key := face + rot.z * 0.41 + rot.y * 0.17 - rot.x * 0.12
		pass_lamp.global_position = key.lerp(eye - up * 0.049 - right * 0.028 + ahead * 0.025, grab)
		pass_lamp.light_energy = lerpf(0.22 + 0.38 * k, 0.94 + 0.09 * sin(19.0 * sec), grab)
		tv_light.light_energy = lerpf(1.12, 0.24, smoothstep(0.0, 0.45, t))
		for i in hands.size():
			var outward := rot.x * (-1.0 if i == 0 else 1.0)
			var reach := smoothstep(0.25 + i * 0.08, 0.88, t)
			var spread := 0.19 + 0.075 * sin(reach * PI)
			var height := lerpf(-0.11, 0.06 - i * 0.15, reach)
			var wrist := face + (outward * spread + rot.z * 0.21 + rot.y * height) * size
			# Кисти следуют за висками игрока, даже когда Аня дёргает головой.
			var side := cam.global_basis.x * (-1.0 if i == 0 else 1.0)
			var temple := eye + side * (0.127 + i * 0.005) + ahead * (0.158 - 0.008 * pull)
			temple -= cam.global_basis.y * (0.029 + 0.012 * i - 0.008 * second)
			hands[i].target = wrist.lerp(temple, grab)
			hands[i].fingers = -ahead + cam.global_basis.y * 0.42 - side * 0.12
			hands[i].palm = -side
			hands[i].grip = smoothstep(0.20, 0.42, sec)
			hands[i].pole = outward - rot.y * 0.55
			hands[i].weight = 1.0
	move.call(0.0)
	var jump := create_tween()
	jump.tween_method(move, 0.0, TV_FLIGHT, TV_FLIGHT)
	jump.tween_callback(func():
		g.set_speed(0.0)
		player.shake = 0.23
		living_audio.near("pulse", -14))
	jump.tween_method(move, TV_FLIGHT, TV_ATTACK, TV_ATTACK - TV_FLIGHT)
	await jump.finished
	cam.rotation.z = roll
	cam.near = near_plane
	g.visible = false
	g.set_process(false)
	g.ap.stop()
	if from_glass and g.v3:
		g._p("tv_half_size", Vector2.ZERO)
	pass_lamp.light_energy = 0.0
	for hand in hands:
		hand.queue_free()


func _solve_tv() -> void:
	busy = true
	tv_scare = true
	tension.cancel()
	events["doorway"] = true
	if shade.visible:
		_shade_hide(false, false)
	# Последняя передача обрывается. На экране — пустой коридор этого дома.
	await get_tree().create_timer(0.38, false).timeout
	_tv_set_show(-1)
	tv_label.visible = false
	_tv_img(preload("res://textures/tv_corridor.png"))
	_tv_pic(Color(0.35, 0.4, 0.46), 0.025)
	tv_light.light_energy = 0.42
	await get_tree().create_timer(0.48, false).timeout
	_tv_img(preload("res://textures/tv_anya_far.png"))
	await get_tree().create_timer(1.18, false).timeout
	_tv_pic(Color(0.36, 0.40, 0.44), 0.46)
	living_audio.at("sputter", tv_screen.global_position, -17)
	await get_tree().create_timer(0.085, false).timeout
	_tv_img(preload("res://textures/tv_anya_near.png"))
	_tv_pic(Color(0.30, 0.36, 0.42), 0.014)
	await get_tree().create_timer(randf_range(0.85, 1.52), false).timeout

	# Игрок может отвернуться до самого броска.
	player.frozen = true
	var was_visible := hud.visible
	hud.visible = false
	last_loud = time_now
	_tv_img(preload("res://textures/tv_corridor.png"))
	living_audio.at("rupture", tv_screen.global_position, -13)
	# Крик у головы не должен затихать, если игрок отошёл к порогу.
	var scream: AudioStreamPlayer = living_audio.near("tv_scream", -10)
	scream.bus = &"Master"
	await _tv_lunge()
	_tv_img(null)
	_tv_power(false)
	tv_scare = false
	hud.visible = was_visible
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.42).set_delay(0.14)
	player.frozen = false
	living_audio.at("cabinet", $Servant.global_position + Vector3.UP, -3)
	create_tween().tween_property(servant_door, "rotation:y", 1.7, 1.2)
	create_tween().tween_property(servant_door2, "rotation:y", -1.7, 1.2)
	_set_objective("LVL_24")
	phase = "key"
	busy = false


# ---------------- свечи в коридоре ----------------
func _set_candle(i: int, on: bool) -> void:
	candles_lit[i - 1] = on
	get_node("Portrait%d/Flame" % i).visible = on
	get_node("Portrait%d/Light" % i).light_energy = 0.7 if on else 0.0


func _light_candle(i: int) -> void:
	_set_candle(i, true)
	_sfx("click", -10.0, 0.6)
	if i == CANDLE_CODE[candle_progress]:
		candle_progress += 1
		if candle_progress == 2 and not events.has("candle_flash"):
			events["candle_flash"] = true
			await get_tree().create_timer(0.8).timeout
			_shade_show(Vector3(0.3, 0, -17.0), "flash")
		elif candle_progress >= CANDLE_CODE.size():
			_solve_candles()
	else:
		busy = true
		await get_tree().create_timer(0.6).timeout
		for k in 3:
			_set_candle(k + 1, false)
		candle_progress = 0
		hallp.candle_mistake()
		busy = false


func _solve_candles() -> void:
	busy = true
	_sfx3d("knock", Vector3(0, 1.2, -18), -2.0, 1.5)
	exit_unlocked = true
	inv.remove("matches")             # свечи горят — спички больше не нужны
	hallp.candles_solved()
	_set_objective("LVL_27")
	drone.volume_db = -40.0
	await get_tree().create_timer(2.0).timeout
	busy = false
	# главный скример: стоит обернуться — и он прямо перед лицом
	events["wait_turn"] = true


func _check_turn_scare() -> void:
	if not events.has("wait_turn") or events.has("turn_done"):
		return
	if player.forward().z > 0.5:   # игрок посмотрел назад, в сторону зала
		events["turn_done"] = true
		_shade_show(player.global_position + player.forward() * 0.7, "flash")
		await get_tree().create_timer(0.15).timeout
		_screamer(func():
			shade.visible = false
			drone.volume_db = -8.0
			_say("LVL_28")
		)


# ---------------- скримеры и финал ----------------
func _screamer(after: Callable) -> void:
	busy = true
	player.frozen = true
	scare_t = 0.0
	scare_done = after
	mask.visible = true
	fade.color.a = 0.0
	_sfx("scream_mask", -4.0)
	player.shake = 1.0


func _update_scare(delta: float) -> void:
	if scare_t < 0.0:
		return
	scare_t += delta
	var s := 1.0 + scare_t * 0.35 + randf_range(-0.03, 0.03)
	mask.position = Vector3(randf_range(-0.012, 0.012), -0.03 + randf_range(-0.012, 0.012), -0.4 + scare_t * 0.12)
	mask.rotation = Vector3(randf_range(-0.06, 0.06), randf_range(-0.08, 0.08), randf_range(-0.1, 0.1))
	mask.scale = Vector3.ONE * s
	red_flash.color.a = randf_range(0.1, 0.35)
	if scare_t > 1.4:
		scare_t = -1.0
		mask.visible = false
		red_flash.color.a = 0.0
		player.frozen = false
		busy = false
		if scare_done.is_valid():
			scare_done.call()


## Дверь в конце коридора ведёт в детскую Ани.
func _open_nursery() -> void:
	events["nursery_open"] = true
	busy = true
	living_audio.open_door(Vector3(0,1.1,-18),0.92)
	create_tween().tween_property(exit_door, "rotation:y", 1.6, 2.2).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(1.5).timeout
	phase = "nursery"
	SETTINGS.reach(3)
	busy = false
	_set_objective("LVL_29")
	nursery.start_dance()


## Старый финал (девочка за дверью) — сейчас не используется.
func _finale() -> void:
	# дверь в конце коридора медленно открывается, за ней темнота и девочка
	busy = true
	player.frozen = true
	_sfx("door", -4.0, 0.8)
	create_tween().tween_property(exit_door, "rotation:y", 1.5, 3.0).set_trans(Tween.TRANS_SINE)
	girl.global_position = Vector3(0, 0, -18.9)
	_face(girl, player.global_position)
	girl.visible = true
	_sfx("girl_appear", -1.0)
	_girl_anim(0.0)
	await get_tree().create_timer(2.2).timeout
	_sfx("whisper", 0.0)
	_girl_anim(0.5)
	await get_tree().create_timer(1.6).timeout
	bulb.light_energy = 0.0
	exit_lamp_on = false
	_sfx3d("buzz", $ExitLamp.global_position, -4.0)
	door1_open = false          # лампочка больше не мигает
	player.flicker = 0.8
	_sfx("click", -6.0)
	await get_tree().create_timer(0.5).timeout
	girl.visible = false
	drone.stop()
	await get_tree().create_timer(1.2).timeout
	_screamer(func():
		player.frozen = true
		fade.color.a = 1.0
		end_title.text = tr("LVL_30")
		end_text.text = tr("LVL_31")
		end_box.visible = true
		phase = "end"
	)


# ---------------- дом из пака Vintage Living Room ----------------
func _own_mat(mi: MeshInstance3D) -> StandardMaterial3D:
	var m: StandardMaterial3D = mi.get_surface_override_material(0).duplicate()
	mi.set_surface_override_material(0, m)
	return m


func _setup_house() -> void:
	# материалы для всех моделей пака
	for n in find_children("*", "Node3D", true, false):
		if n.scene_file_path.contains("/vintage/"):
			VINTAGE.apply(n)
	# дверные полотна из модулей стен становятся настоящими дверями на петлях
	_hinge("Door1Wall", door1)
	_hinge("ExitWall", exit_door)
	# в межкомнатных проёмах дверей нет
	for w in ["DwHall", "DwLiving", "DwCorr", "DwNursery"]:
		get_node(w + "/small_door").visible = false
	# прихожая и зал: советские обои, старение стен, грязь (interior.gd; ENABLED = false — как было)
	var it := preload("res://scripts/interior.gd").new()
	add_child(it)
	it.setup(self)
	sconce_bounce = bulb.get_node_or_null("SconceBounce")
	door_spill = $ExitLamp.get_node_or_null("DoorSpill")


func _hinge(wall: String, pivot: Node3D) -> void:
	var leaf: Node3D = get_node(wall + "/small_door")
	pivot.global_position = leaf.global_position
	leaf.reparent(pivot, true)


## Девочка-призрак: вместо старой модели — spirit.gd (лицензия CC BY).
var girl_sp: Node3D
func _setup_girl() -> void:
	girl.visible = false
	for c in girl.get_children():
		c.queue_free()
	girl_sp = preload("res://scripts/spirit.gd").new()
	girl.add_child(girl_sp)
	# призрак, который мелькает в доме (shade) — та же девочка, того же роста
	for c in shade.get_children():
		c.queue_free()
	var sh: Node3D = preload("res://scripts/spirit.gd").new()
	shade.add_child(sh)
	watcher = sh
	sh.play("idle", 0.4)
	sh.set_blood(0.35)
	_prep_pass_ghost()


func _girl_anim(speed: float) -> void:
	girl_sp.set_speed(speed)


# ---------------- цикл ----------------
func _process(delta: float) -> void:
	time_now += delta
	if msg_timer > 0.0:
		msg_timer -= delta
		if msg_timer < 1.0:
			msg_label.modulate.a = max(0.0, msg_timer)

	# вступление: через пару секунд выбивает свет
	if not lamp_done and time_now > 2.5:
		if time_now < 3.4:
			hall_lamp.light_energy = 0.83 if randf() > 0.4 else 0.0
		else:
			lamp_done = true
			hall_lamp.light_energy = 0.0
			foyer.foley.at("fuse",foyer.foley.FUSE,-7.5)
			last_loud = time_now
			_say("LVL_32")
			memories.refresh()

	if door1_open and not bulb_dead:
		bulb.light_energy = 0.0 if randf() < 0.05 else 0.82 * randf_range(0.8, 1.0)

	# свечение лампочек повторяет их свет; аварийная лампа иногда мигает
	corr_glow.emission_energy_multiplier = bulb.light_energy * 6.0
	hall_glow.emission_energy_multiplier = hall_lamp.light_energy * 3.0
	var el: SpotLight3D = $ExitLamp
	el.light_energy = (0.0 if randf() < 0.025 else 1.6 * randf_range(0.9, 1.0)) if exit_lamp_on else 0.0
	exit_glow.emission_energy_multiplier = el.light_energy * 4.0
	if sconce_bounce and door_spill:
		sconce_bounce.light_energy = bulb.light_energy * 1.85
		door_spill.light_energy = el.light_energy * 0.48

	# случайные звуки дома
	if phase not in ["attic","floor2"] and not living_audio.first_floor() and time_now > next_amb and phase != "end" and player.global_position.z < 0.0 and living_audio.attenuation < 0.5:
		next_amb = time_now + randf_range(10.0, 20.0)
		var r := randf()
		var p: Vector3 = player.global_position + Vector3(randf_range(-6, 6), 1.5, randf_range(-6, 6))
		if r < 0.22:
			_sfx3d("knock", p, -8.0, randf_range(0.9, 1.1))
		elif r < 0.44:
			_sfx3d("creak", p, -8.0, randf_range(0.8, 1.2))
		elif r < 0.56:
			_sfx3d("whisper", p, -10.0)
		elif r < 0.70:
			# кто-то ходит в соседней комнате: 3–4 шага подряд
			for k in randi_range(3, 4):
				get_tree().create_timer(k * 0.55).timeout.connect(func(): _sfx3d("step%d" % (randi() % 4), p + Vector3(k * 0.5, 0, 0), -2.0, 0.85))
		elif r < 0.80:
			_sfx("thunder_far", -6.0, randf_range(0.9, 1.05))
		elif r < 0.88:
			_sfx3d("scratch", p, -8.0, randf_range(0.8, 1.0))
		elif r < 0.95 and phase != "intro":
			_sfx3d("cry", p + Vector3(0, 0, -4), -10.0)
		else:
			_sfx3d("giggle", p, -12.0, randf_range(0.95, 1.1))

	tension.tick(delta)
	_check_events()
	_check_turn_scare()
	_update_tv(delta)
	_update_guest(delta)
	_update_shade(delta)
	_update_zombie(delta)
	_update_scare(delta)

	if not busy and not note_panel.visible:
		var tg := _target()
		# Вблизи шкатулки строка под прицелом перекрывает ряд клавиш.
		var hint_y := 128.0 if tg == "n_box" or tg.begins_with("n_k") else 30.0
		if not is_equal_approx(hint_label.offset_top, hint_y):
			hint_label.position.y += hint_y - hint_label.offset_top
		hint_label.text = _hint_text(HINTS.get(tg, extra_hints.get(tg, "")))
	else:
		hint_label.text = ""


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if phase == "end" and e.physical_keycode == KEY_R:
		get_tree().reload_current_scene()
	elif e.physical_keycode == KEY_F10 and not busy and phase != "nursery" and phase != "end":
		jump_chapter(3)
	elif e.physical_keycode == KEY_F11 and not busy and phase != "attic" and phase != "end":
		jump_chapter(4)
	elif e.physical_keycode == KEY_F9 and not busy and phase != "corridor" and phase != "end":
		jump_chapter(2)


## Перейти в начало главы (меню «Главы» и тестовые клавиши F9/F10/F11).
func jump_chapter(n: int) -> void:
	match n:
		2:
			_cheat_corridor()
		3:
			_cheat_corridor()
			exit_unlocked = true
			events["nursery_open"] = true
			events["wait_turn"] = true
			events["turn_done"] = true
			exit_door.rotation.y = 1.6
			phase = "nursery"
			SETTINGS.reach(3)
			player.teleport(Vector3(0, 0.05, -18.9), 0.0)
			_set_objective("LVL_29")
			_say("LVL_34", 2.0)
			inv.add("mb_key", null, false)
			nursery.start_dance()
		4:
			_cheat_corridor()
			events["nursery_open"] = true
			exit_door.rotation.y = 0.0
			_say("LVL_41", 2.0)
			attic.enter()
		5:
			_cheat_corridor()
			events["nursery_open"] = true
			exit_door.rotation.y = 0.0
			floor2.enter_direct()
		6:      # спальня бабушки: стоишь у её двери с ключом Веры
			_cheat_corridor()
			events["nursery_open"] = true
			exit_door.rotation.y = 0.0
			floor2.enter_direct()
			bath.skip_solved()
			inv.add("bedkey", null, false)
			player.teleport(Vector3(-3.4, -3.35, -35.5), PI / 2)
			_set_objective("B_OBJ4")
		7:      # ТЕСТ: спальня бабушки, последний этап — тайник за картиной, шпилька в кармане
			_cheat_corridor()
			events["nursery_open"] = true
			exit_door.rotation.y = 0.0
			floor2.enter_direct()
			bath.skip_solved()
			bedroom.unlocked = true
			player.teleport(Vector3(-6.3, -3.35, -35.5), PI / 2)    # в коридор спальни — дверь захлопнется
			bedroom.vroom.cheat_safe()

## Чит для теста: F9 — сразу в коридор со свечами.
func _cheat_corridor() -> void:
	shade.visible = false
	shade_mode = ""
	note_panel.visible = false
	lamp_done = true
	hall_lamp.light_energy = 0.0
	key_node.visible = false
	has_key = true
	hallp.got_shard(false)
	# Старт с контрольной точки пропускает поиск времени и спичек в первой главе.
	hallp.clock_open = true
	inv.add("matches",null,false)
	door1_open = true
	door1.rotation.y = 1.6
	servant_door.rotation.y = 1.7
	servant_door2.rotation.y = -1.7
	player.frozen = false
	player.teleport(Vector3(0, 0.05, -6.8), 0.0)
	phase = "corridor"
	SETTINGS.reach(2)
	_set_objective("LVL_20")
	_say("LVL_35", 2.0)


# ---------------- автоснимки для проверки (запуск с аргументом -- shots) ----------------
func _enter_tree() -> void:
	if "shots" in OS.get_cmdline_user_args():
		_shots.call_deferred()
	if "trailer" in OS.get_cmdline_user_args():       # режим трейлера (scripts/trailer.gd)
		var tr := preload("res://scripts/trailer.gd").new()
		tr.L = self
		add_child.call_deferred(tr)


func _shot(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://%s.png" % n)


func _shots() -> void:
	await get_tree().create_timer(3.5).timeout
	var cams := [
		["a_prihozhaya", Vector3(0, 0.05, 5.3), 0.0, -0.05],
		["b_zal_vhod", Vector3(0.3, 0.05, 0.9), deg_to_rad(15), -0.12],
		["c_zal_tv", Vector3(0.6, 0.05, -1.4), deg_to_rad(55), -0.15],
		["d_zal_servant", Vector3(-0.9, 0.05, -1.6), deg_to_rad(-60), -0.1],
		["e_zal_sever", Vector3(-0.2, 0.05, -1.0), deg_to_rad(5), -0.1],
		["f_koridor", Vector3(0.3, 0.05, -7.0), deg_to_rad(8), -0.05],
	]
	for c in cams:
		player.teleport(c[1], c[2])
		player.head.rotation.x = c[3]
		await get_tree().create_timer(0.6).timeout
		_shot(c[0])
	# финал: дверь открыта, за ней девочка
	player.teleport(Vector3(0, 0.05, -16.3), 0.0)
	exit_door.rotation.y = 1.5
	girl.global_position = Vector3(0, 0, -18.9)
	_face(girl, player.global_position)
	girl.visible = true
	await get_tree().create_timer(0.6).timeout
	_shot("g_final")
	get_tree().quit()

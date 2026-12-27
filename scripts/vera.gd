extends Node3D
## Вера. The Haggard Witch, Azura_SQ (CC BY). Исходный риг сохранён в vera.glb.
## Вторая версия использует тот же набор имён, но новые плечи, локти, запястья и челюсть.
const ANIMS := ["idle", "zidle", "walk", "run", "reach"]
const TINT := Color(0.84, 0.84, 0.86)       ## чуть темнее и холоднее, «в тени»

const REACH := {
	"LeftArm": Vector3(-.12, -.08, .52),
	"LeftForeArm": Vector3(-.1, -.14, .94),
	"LeftHand": Vector3(.06, .16, -.17),
	"LeftHandIndex1": Vector3(0, 0, .08),
}
static var _library: AnimationLibrary

var model: Node3D
var sk: Skeleton3D
var ap: AnimationPlayer
var life: SkeletonModifier3D
var jaw: SkeletonModifier3D
var pose: SkeletonModifier3D      ## доп. повороты костей (тянет руку)
var mat: ShaderMaterial
var float_h := 0.0
var _float := 0.0
var _t := 0.0


func _ready() -> void:
	model = load("res://models/vera/VeraV2.glb").instantiate()
	add_child(model)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	ap = AnimationPlayer.new()
	sk.get_parent().add_child(ap)
	ap.root_node = ap.get_path_to(sk.get_parent())
	ap.add_animation_library("g", _clips())
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var src := (mi as MeshInstance3D).get_active_material(0) as BaseMaterial3D
		mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/vera.gdshader")
		mat.set_shader_parameter("albedo_tex", src.albedo_texture)
		mat.set_shader_parameter("orm_tex", src.roughness_texture)
		mat.set_shader_parameter("normal_tex", src.normal_texture)
		mat.set_shader_parameter("tint", TINT)
		(mi as MeshInstance3D).material_override = mat
	life = preload("res://scripts/spirit_life.gd").new()
	sk.add_child(life)
	jaw = preload("res://scripts/jaw_open.gd").new()
	sk.add_child(jaw)
	pose = preload("res://scripts/menu_pose.gd").new()
	pose.speed = 2.5
	sk.add_child(pose)
	play("idle")


## Перенесённые с Ани повороты рук рассчитаны на другой локоть.
## Остальные дорожки оставляем. Копии для всех появлений Веры готовим один раз.
func _clips() -> AnimationLibrary:
	if _library != null:
		return _library
	_library = AnimationLibrary.new()
	for n in ANIMS:
		var a: Animation = load("res://models/vera/anim_%s.res" % n).duplicate()
		a.loop_mode = Animation.LOOP_NONE if n == "reach" else Animation.LOOP_LINEAR
		_arms(a, n)
		_library.add_animation(n, a)
	return _library


func _arms(a: Animation, clip: String) -> void:
	for side in ["Left", "Right"]:
		var prefix: String = "Skeleton3D:mixamorig_" + side
		var leg := a.find_track(NodePath(prefix + "UpLeg"), Animation.TYPE_ROTATION_3D)
		var stride := clip in ["walk", "run"] and leg >= 0
		var hip_rest := sk.get_bone_rest(sk.find_bone("mixamorig_" + side + "UpLeg")).basis
		for part in ["Shoulder", "Arm", "ForeArm", "Hand"]:
			var path := NodePath(prefix + part)
			var track := a.find_track(path, Animation.TYPE_ROTATION_3D)
			if track >= 0:
				a.remove_track(track)
				if track < leg:
					leg -= 1
			track = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(track, path)
			var bone := sk.find_bone("mixamorig_" + side + part)
			var rest := sk.get_bone_rest(bone).basis.get_rotation_quaternion()
			var samples := ceili(a.length * 20.0) if stride or clip == "reach" else 0
			for k in samples + 1:
				var t := a.length * k / maxi(samples, 1)
				var offset := Vector3.ZERO
				if clip == "reach" and side == "Left":
					offset = REACH.get(side + part, Vector3.ZERO) * smoothstep(0.0, 1.08, t)
				elif stride:
					var thigh := Basis(a.rotation_track_interpolate(leg, t))
					var swing := clampf((thigh * hip_rest.inverse()).get_euler().x, -.65, .65)
					var sign_side := 1.0 if side == "Left" else -1.0
					if part == "Arm":
						offset.z = sign_side * (.13 + .68 * swing)
					elif part == "ForeArm":
						offset.z = sign_side * ((.77 if clip == "run" else .26) + .2 * swing)
				a.rotation_track_insert_key(track, t, rest * Quaternion.from_euler(offset))


## Тянет к игроку левую руку (скрюченные пальцы вперёд) / опускает.
## Своя поза, не анимация Ани: у той руки «под рукава» и на Вере выходят перекрученными.
func reach(on := true) -> void:
	pose.target = REACH.duplicate() if on else {}


## Нагнетание 0..1: темнеет, ореол по краю ярче.
func set_dread(v: float) -> void:
	mat.set_shader_parameter("dread", v)


func play(n: String, speed := 1.0, blend := 0.25) -> void:
	ap.play("g/" + n, blend)
	ap.speed_scale = speed


func freeze(n: String, t: float) -> void:
	ap.play("g/" + n, 0.0)
	ap.seek(t, true)
	ap.speed_scale = 0.0


func play_from(n: String, t: float, speed := 0.8) -> void:
	ap.play("g/" + n, 0.0)
	ap.seek(t, true)
	ap.speed_scale = speed


func set_speed(s: float) -> void:
	ap.speed_scale = s


## Рот: 0 — закрыт, 1 — раскрыт в крике. С анимацией (время — сек.).
func set_mouth(v: float, sec := 0.0) -> void:
	if sec <= 0.0:
		jaw.open = v
	else:
		create_tween().tween_property(jaw, "open", v, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Крик: рот резко распахивается, голову чуть откидывает, потом медленно закрывается.
func scream(hold := 0.8) -> void:
	var tw := create_tween()
	tw.tween_property(jaw, "open", 0.8, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(jaw, "open", 0.15, 0.9).set_trans(Tween.TRANS_SINE)
	life.shiver = 1.0
	set_dread(1.0)
	get_tree().create_timer(hold + 0.3).timeout.connect(func(): life.shiver = 0.0; set_dread(0.0))


func set_layer(mask: int) -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = mask
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_t += delta
	_float = move_toward(_float, float_h, delta * 0.6)
	model.position.y = _float + (sin(_t * 1.4) * 0.035 if _float > 0.01 else 0.0)

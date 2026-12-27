@tool
extends Node3D
## Дом смотрит вдоль локальной оси +Z. Точка опоры находится на полу.
## Doorway и Idle зациклены. Reach и Lunge завершаются возвратом к ожиданию.

@export_enum("Idle", "Doorway", "Reach", "Lunge") var initial_pose := "Idle"

const REGIONS := ["Visage", "Flesh", "Cloth", "Horn", "Glass"]
const SURFACE := preload("res://shaders/house_entity.gdshader")
const TEXTURES := {
	"face_map": preload("res://models/ghosts/ghost_mask_0.png"),
	"face_bump": preload("res://models/ghosts/ghost_mask_2.png"),
	"paper": preload("res://textures/wallpaper/wallpaper_hall_albedo.png"),
	"chalk": preload("res://textures/pbr/rusty_metal_03_diff_2k.jpg"),
	"flakes": preload("res://textures/pbr/rusty_metal_03_nor_gl_2k.jpg"),
}

@onready var player: AnimationPlayer = $Rig.find_child("AnimationPlayer", true, false)

var _face: ShaderMaterial
var _rig: Skeleton3D
var _head: int
var _arms: Array[PackedInt32Array] = []
var _fingers: Array[PackedInt32Array] = []

func _ready() -> void:
	for mesh: MeshInstance3D in $Rig.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var region := REGIONS.find(mesh.mesh.surface_get_material(i).resource_name)
			if region < 0:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = SURFACE
			mat.set_shader_parameter("region", region)
			for key in TEXTURES:
				mat.set_shader_parameter(key, TEXTURES[key])
			mesh.set_surface_override_material(i, mat)
			if region == 0:
				_face = mat
	if Engine.is_editor_hint():
		return
	for pose in [&"Idle", &"Doorway"]:
		player.get_animation(pose).loop_mode = Animation.LOOP_LINEAR
	player.animation_finished.connect(_on_finished)
	play_pose(initial_pose, 0.0)

func play_pose(pose: StringName, blend := 0.15) -> void:
	if not player.has_animation(pose):
		push_warning("Неизвестная анимация Дома: " + str(pose))
		return
	player.play(pose, blend)
	player.seek(0.0, true)

func _on_finished(_pose: StringName) -> void:
	play_pose(&"Idle", 0.2)

## Постановка в тайнике. Останавливаем клип один раз, дальше цели задаёт камера.
func prepare_grab(opening: Vector3, normal: Vector3) -> void:
	player.stop()
	_rig = $Rig.find_children("*", "Skeleton3D", true, false)[0]
	_rig.reset_bone_poses()
	_head = _rig.find_bone("Head")
	for side in ["R", "L"]:
		var arm := PackedInt32Array()
		for joint in ["Shoulder", "Elbow", "Wrist"]:
			arm.append(_rig.find_bone(joint + side))
		_arms.append(arm)
		var digits := PackedInt32Array()
		for digit in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			for joint in range(1, 4):
				digits.append(_rig.find_bone(digit + side + str(joint)))
		_fingers.append(digits)
	for mesh: MeshInstance3D in $Rig.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin = 1.5
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_surface_override_material(i) as ShaderMaterial
			if mat:
				mat.set_shader_parameter("threshold", Vector4(normal.x, normal.y, normal.z, -opening.dot(normal)))


## face — центр улыбки и глаз в мировом пространстве. Основание шеи остаётся в проёме.
func pose_grab(face: Transform3D, axis: Basis, elbows: Array, wrists: Array, grip: float, smile: float) -> void:
	var head := _rig.get_bone_global_rest(_head)
	var pivot := face.origin - face.basis.z * 0.115
	global_transform = Transform3D(axis, pivot - axis * head.origin)
	var inv := _rig.global_transform.affine_inverse()
	_rig.set_bone_global_pose(_head, inv * Transform3D(face.basis, pivot))
	_face.set_shader_parameter("smile", smile)
	for i in 2:
		var arm := _arms[i]
		var sign_x := -1.0 if i == 0 else 1.0
		var elbow: Vector3 = inv * (elbows[i] as Vector3)
		var wrist: Vector3 = inv * (wrists[i] as Vector3)
		var root := _rig.get_bone_global_rest(arm[0]).origin
		root.x *= 0.73
		root.y += 0.11
		_aim_segment(arm[0], arm[1], root, elbow)
		_aim_segment(arm[1], arm[2], elbow, wrist)
		var hand := Basis(Vector3.RIGHT, -1.32 + grip * .68) * Basis(Vector3.BACK, -sign_x * .17)
		_rig.set_bone_global_pose(arm[2], Transform3D(hand, wrist))
		for j in _fingers[i].size():
			var bend := grip * (.33 if j < 12 else .18) - .08
			var spread := (floorf(j / 3.0) - 1.5) * .11 if j % 3 == 0 and j < 12 else 0.0
			_rig.set_bone_pose_rotation(_fingers[i][j], Quaternion.from_euler(Vector3(spread, 0, -sign_x * bend)))


func _aim_segment(bone: int, child: int, a: Vector3, b: Vector3) -> void:
	var rest := _rig.get_bone_global_rest(bone)
	var dir := _rig.get_bone_global_rest(child).origin - rest.origin
	var rot := Basis(Quaternion(dir.normalized(), (b - a).normalized()))
	_rig.set_bone_global_pose(bone, Transform3D(rot * rest.basis, a))

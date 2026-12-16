extends SkeletonModifier3D
## Коррекция походки до расчёта юбки. Высота пола задаётся в осях рига.
var walking := false
var phase := 0.0
var attack := 0.0
var lean := 0.0
var running := false
var _spine: int
var _neck: int
var _root: int
var _feet := PackedInt32Array()


func _ready() -> void:
	var sk := get_skeleton()
	_spine = sk.find_bone("spine03")
	_neck = sk.find_bone("neck01")
	_root = sk.find_bone("root")
	for side in ["L", "R"]:
		for part in ["foot_", "toe1_2_", "toe5_2_"]:
			_feet.append(sk.find_bone(part + side))


func _process_modification() -> void:
	var sk := get_skeleton()
	if walking or running:
		# По самой низкой точке опоры. В полёте не притягиваем ступни к полу.
		var depth := -1.0
		for i in _feet:
			var penetration := sk.get_bone_global_rest(i).origin.y - sk.get_bone_global_pose(i).origin.y
			depth = maxf(depth, penetration)
		var hips := sk.get_bone_pose_position(_root)
		hips.y += clampf(depth, 0.0 if running else -0.018, 0.052)
		sk.set_bone_pose_position(_root, hips)
	if walking:
		var swing := sin(phase * TAU)
		var roll := 0.042 * swing + 0.023 * absf(swing)
		sk.set_bone_pose_rotation(_spine, sk.get_bone_pose_rotation(_spine) * Quaternion(Vector3.BACK, roll))
	if absf(lean) > 0.001:
		sk.set_bone_pose_rotation(_spine, sk.get_bone_pose_rotation(_spine) * Quaternion(Vector3.BACK, lean * 0.38))
	if attack > 0.01 or absf(lean) > 0.001:
		sk.set_bone_pose_rotation(_neck, sk.get_bone_pose_rotation(_neck) * Quaternion(Vector3.BACK, lean * 0.29 - 0.11 * attack))

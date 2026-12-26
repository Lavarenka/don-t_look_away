extends RefCounted
## Повороты в пространстве модели. Локальная +Z направлена к зрителю.
const P := "mixamorig1_"
const POSES := {
	"stand": [["LeftArm", Vector3.BACK, -83], ["RightArm", Vector3.BACK, 84],
		["LeftForeArm", Vector3.RIGHT, -15], ["RightForeArm", Vector3.RIGHT, -7],
		["LeftHand",Vector3.RIGHT,12],["Head",Vector3.BACK,-5]],
	"tilt": [["LeftArm", Vector3.BACK, -86], ["RightArm", Vector3.BACK, 79],
		["LeftForeArm", Vector3.RIGHT, -9], ["RightForeArm", Vector3.RIGHT, -23],
		["RightHand",Vector3.RIGHT,25],["Neck", Vector3.BACK, 17], ["Head", Vector3.BACK, 33]],
	"point": [["LeftArm", Vector3.BACK, -86], ["LeftForeArm", Vector3.RIGHT, -10],
		["RightArm", Vector3.UP, 88], ["RightArm", Vector3.RIGHT, 12],
		["RightForeArm",Vector3.RIGHT,-15],["RightHand",Vector3.RIGHT,8]],
	"listen": [["Spine1",Vector3.RIGHT,6],["Spine2",Vector3.BACK,4],
		["LeftArm",Vector3.BACK,-78],["LeftForeArm",Vector3.RIGHT,-33],["LeftHand",Vector3.RIGHT,35],
		["RightArm",Vector3.UP,74],["RightArm",Vector3.RIGHT,54],["RightForeArm",Vector3.RIGHT,-86],
		["RightForeArm",Vector3.UP,22],["RightHand",Vector3.RIGHT,32],
		["Head",Vector3.RIGHT,-7],["Head",Vector3.BACK,-14]],
	"cocked": [["Spine1",Vector3.RIGHT,6],["Spine2",Vector3.BACK,-6],
		["LeftArm",Vector3.UP,-66],["LeftArm",Vector3.RIGHT,55],["LeftForeArm",Vector3.RIGHT,-46],
		["LeftHand",Vector3.RIGHT,39],["RightArm",Vector3.UP,65],["RightArm",Vector3.RIGHT,69],
		["RightForeArm",Vector3.RIGHT,-53],["RightHand",Vector3.RIGHT,20],
		["Neck",Vector3.BACK,12],["Head",Vector3.BACK,21]],
	"brace": [["Spine1",Vector3.RIGHT,5],["Spine2",Vector3.BACK,-3],
		["LeftArm",Vector3.UP,-91],["LeftArm",Vector3.RIGHT,38],
		["RightArm",Vector3.UP,88],["RightArm",Vector3.RIGHT,40],
		["LeftForeArm",Vector3.RIGHT,-117],["RightForeArm",Vector3.RIGHT,-125],
		["LeftHand",Vector3.RIGHT,32],["RightHand",Vector3.RIGHT,26],
		["Head",Vector3.RIGHT,-7],["Head",Vector3.BACK,4]],
	"reach": [["Spine",Vector3.RIGHT,7],["Spine1",Vector3.RIGHT,7],["Spine2",Vector3.RIGHT,3],
		["LeftArm",Vector3.UP,-81],["LeftArm",Vector3.RIGHT,16],
		["RightArm",Vector3.UP,78],["RightArm",Vector3.RIGHT,23],
		["LeftForeArm",Vector3.RIGHT,-37],["RightForeArm",Vector3.RIGHT,-33],
		["LeftHand",Vector3.RIGHT,-9],["RightHand",Vector3.RIGHT,7],
		["Head",Vector3.RIGHT,-19],["Head",Vector3.BACK,-7]],
	"slump": [["Spine", Vector3.RIGHT, 11], ["Spine1", Vector3.RIGHT, 9], ["Spine2", Vector3.RIGHT, 5],
		["LeftArm", Vector3.BACK, -87], ["RightArm", Vector3.BACK, 89],
		["LeftHand",Vector3.RIGHT,14],["Neck", Vector3.RIGHT, 19], ["Head", Vector3.RIGHT, 18]],
	"twist": [["LeftArm", Vector3.BACK, -84], ["RightArm", Vector3.BACK, 84],
		["LeftForeArm", Vector3.RIGHT, -6], ["RightForeArm", Vector3.RIGHT, -6],
		["Neck", Vector3.UP, 24], ["Head", Vector3.UP, 42], ["Head", Vector3.BACK, 12]],
}

var node: Node3D
var sk: Skeleton3D
var idx := {}
var motion: Tween
var joint_delay := {}
var base_neck: Quaternion
var base_head: Quaternion
var yaw := 0.0          ## текущий поворот головы к игроку (радианы, добавочный)
var pitch := 0.0


func _init(n: Node3D) -> void:
	node = n
	var ap := n.get_node_or_null("AnimationPlayer")
	if ap:
		ap.stop()
		ap.queue_free()             # движением управляем сами
	sk = n.get_node("Skeleton3D")
	for i in sk.get_bone_count():
		var key := String(sk.get_bone_name(i)).trim_prefix(P)
		idx[key] = i
		# Кисть запаздывает за локтем, а фаланги закрываются по очереди.
		var lag := 0.
		if "Arm" in key: lag = .11 if "Fore" in key else .04
		if "Hand" in key: lag = .18
		if key.ends_with("1") or key.ends_with("2") or key.ends_with("3"):
			if "Hand" in key: lag = .23 + .045*int(key.right(1))
		joint_delay[i] = lag


func _global(b: int) -> Basis:
	var chain := []
	var i := b
	while i != -1:
		chain.push_front(i)
		i = sk.get_bone_parent(i)
	var g := Basis()
	for c in chain:
		g = g * Basis(sk.get_bone_pose_rotation(c))
	return g


func _rot(bone: String, axis: Vector3, deg: float) -> void:
	var b: int = idx[bone]
	var p := sk.get_bone_parent(b)
	var pg := _global(p) if p != -1 else Basis()
	var ng := Basis(axis, deg_to_rad(deg)) * _global(b)
	sk.set_bone_pose_rotation(b, (pg.inverse() * ng).orthonormalized().get_rotation_quaternion())


func set_pose(name: String) -> void:
	if motion and motion.is_valid(): motion.kill()
	sk.reset_bone_poses()
	for r in POSES[name]:
		_rot(r[0], r[1], r[2])
	_fingers(name)
	base_neck = sk.get_bone_pose_rotation(idx["Neck"])
	base_head = sk.get_bone_pose_rotation(idx["Head"])
	_apply_head()


func _apply_head() -> void:
	sk.set_bone_pose_rotation(idx["Neck"], base_neck)
	sk.set_bone_pose_rotation(idx["Head"], base_head)
	_rot("Neck", Vector3.UP, rad_to_deg(yaw) * 0.35)
	_rot("Head", Vector3.UP, rad_to_deg(yaw) * 0.65)
	_rot("Head", Vector3.RIGHT, rad_to_deg(pitch))


## Куда нужно повернуть голову, чтобы смотреть на точку (в радианах, с ограничением).
func aim_at(world: Vector3) -> Vector2:
	var head: Vector3 = node.global_position + node.global_basis.y * 1.64
	var loc: Vector3 = node.global_basis.inverse() * (world - head)
	var y := clampf(atan2(loc.x, loc.z), -1.5, 1.5)
	var p := clampf(-atan2(loc.y, Vector2(loc.x, loc.z).length()), -0.5, 0.6)
	return Vector2(y, p)


## Плавно повернуть голову к цели со скоростью speed (рад/с).
func turn_head(target: Vector2, speed: float, delta: float) -> bool:
	var ny := move_toward(yaw, target.x, speed * delta)
	var np := move_toward(pitch, target.y, speed * delta)
	if is_equal_approx(ny, yaw) and is_equal_approx(np, pitch):
		return false
	yaw = ny
	pitch = np
	_apply_head()
	return true


func _fingers(pose: String) -> void:
	for side in ["Left","Right"]:
		var right: bool = side == "Right"
		var raised: bool = pose in ["cocked","reach","brace"] or (right and pose in ["listen","point"])
		var axis := Vector3.RIGHT if raised else (Vector3.BACK if right else Vector3.FORWARD)
		for j in 4:
			var finger: String = side+"Hand"+["Index","Middle","Ring","Pinky"][j]
			var bend := (7.0 + j*4.) if right else (12.+j*3.)
			if pose == "brace": bend = [11.,20.,31.,37.][j]
			if pose == "reach": bend = [19.,32.,38.,43.][j]
			if pose == "point" and right: bend = 0.0 if j == 0 else 61.
			if pose == "listen" and right: bend = [9.,26.,42.,53.][j]
			_rot(finger+"1",axis,bend*.76)
			_rot(finger+"2",axis,bend)
			_rot(finger+"3",axis,bend*.45)


# Запоминаем фактическую позу, включая незаконченный поворот. Один tween на скелет.
func transition(pose: String, duration: float, look := Vector2.ZERO) -> void:
	var origin := []
	for i in sk.get_bone_count(): origin.append(sk.get_bone_pose_rotation(i))
	yaw = look.x
	pitch = look.y
	set_pose(pose)
	var joints := []
	for i in sk.get_bone_count():
		var end := sk.get_bone_pose_rotation(i)
		if not end.is_equal_approx(origin[i]):
			joints.append([i,origin[i],end,joint_delay[i]])
			sk.set_bone_pose_rotation(i,origin[i])
	motion = node.create_tween()
	motion.tween_method(func(t: float):
		for j in joints:
			var blend := smoothstep(j[3],1.,t)
			sk.set_bone_pose_rotation(j[0],j[1].slerp(j[2],blend)),0.,1.,duration)


func moving() -> bool:
	return motion != null and motion.is_valid()
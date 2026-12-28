extends Node
## Без звука, без захвата камеры. Один актёр на весь дом, отдельный от финала.
const HOUSE := preload("res://scenes/house_entity.tscn")
const LAYER := 1 << 15
# Центр лица, направление корпуса, смещение за укрытие, наклон головы,
# размер, свет на маске, сколько ждать, если игрок не смотрит прямо на неё.
const SPOTS := {
	"entry": [Vector3(.34,1.57,-.23), Vector3.BACK, Vector3(.48,0,0), .55, .73, .29, 1.32],
	"parlour": [Vector3(-2.89,1.58,-.86), Vector3.RIGHT, Vector3(0,-.04,-.57), -.23, .77, .26, 1.85],
	"nursery": [Vector3(2.60,1.62,-21.46), Vector3.LEFT, Vector3(0,-.73,0), .38, .84, .09, 1.62],
	"beams": [Vector3(-.82,2.28,-39.47), Vector3.BACK, Vector3(0,1.52,0), PI-.19, .86, .43, 1.12],
	"landing": [Vector3(3.15,-1.89,-33.97), Vector3.FORWARD, Vector3(.65,-.09,0), .73, .72, .48, 1.36],
	"bath": [Vector3(1.30,-1.63,-41.28), Vector3.LEFT, Vector3(0,.04,-.86), -.42, .85, .20, 1.55],
	"vera": [Vector3(-14.35,-3.04,-28.63), Vector3.RIGHT, Vector3(0,.08,-.75), 1.36, .82, .47, 1.20],
}

var L: Node
var cam: Camera3D
var actor: Node3D
var mask: OmniLight3D
var rig: Skeleton3D
var head: int
var pivot: Vector3
var seen := {}
var active := ""
var elapsed := 0.
var glance := 0.
var patience := 0.
var retreat := -1.
var wait := 0.
var sample := 0.
var rng := RandomNumberGenerator.new()


func setup(level: Node) -> void:
	L = level
	cam = L.player.cam
	name = "HouseSightings"
	L.add_child(self)
	actor = HOUSE.instantiate()
	actor.hide()
	add_child(actor)
	rig = actor.find_children("*","Skeleton3D",true,false)[0]
	head = rig.find_bone("Head")
	actor.player.pause()
	for m: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		m.layers = LAYER
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Подсветка не выдаёт его на полу, шторах и стенах.
	mask = OmniLight3D.new()
	mask.hide()
	mask.light_cull_mask = LAYER
	mask.light_color = Color(.69,.79,.98)
	mask.light_volumetric_fog_energy = 0.
	mask.light_indirect_energy = 0.
	mask.omni_range = .84
	add_child(mask)


func _spot() -> String:
	var p := cam.global_position
	match L.phase:
		"intro", "hall", "key", "door":
			if L.lamp_done and L.haunts.phone_state != "ringing":
				if p.z > 1.48 and p.z < 5.1 and L.events.has("doorway"):
					return "entry"
				if p.z < -.08 and p.z > -3.5 and p.x > -1.96:
					return "parlour"
		"nursery":
			var n = L.nursery
			if not (n.dancing or n.solved or n.hiding or n.viewer.visible) and p.z < -18.6:
				return "nursery"
		"attic":
			var a = L.attic
			if not (a.viewer.visible or a.solved or a.look.dark or a.chase.active()) and p.z > -38. and p.z < -32.1:
				return "beams"
		"floor2":
			if L.bedroom.sealed:
				var v = L.bedroom.vroom
				if v.lit and v.peek_gone and not v.ward_open and not v.box_busy and not v.call_seq \
						and p.x > -13.1 and p.z > -32.3 and L.doors.is_open("bed_in"):
					return "vera"
			elif p.z < -38.83 and L.bath.unlocked and not L.bath.drained and not L.bath.panel.visible:
				return "bath"
			elif p.z > -36.75 and p.z < -34.6 and L.doors.is_open("land") \
					and L.bath.exit_scare in [0,3] and not L.bedroom.unlocked:
				return "landing"
	return ""


func _free() -> bool:
	return not (L.player.frozen or L.inv.is_open or L.note_panel.visible or L.memories.desk.visible \
			or L.hallp.holding or L.pass_g.visible or L.corr_run or L.tv_scare or L.fade.color.a > .02) \
			and cam.is_current() and L.quiet_for(2.4)


func _visible(id: String) -> bool:
	var pos: Vector3 = SPOTS[id][0]
	var delta := pos - cam.global_position
	if delta.length_squared() < 1.12 or not cam.is_position_in_frustum(pos):
		return false
	# Останавливаем луч перед стеклом (его коллизия сплошная).
	var normal: Vector3 = SPOTS[id][1]
	var facing := normal.dot(-delta.normalized())
	var pane := id in ["nursery","parlour","bath"]
	if facing < (.76 if pane else .42):
		return false
	var end := pos - delta.normalized() * (.52 / facing if pane else .06)
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, end, 1, [L.player.get_rid()])
	return cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _physics_process(dt: float) -> void:
	if active.is_empty():
		wait -= dt
		sample -= dt
		if wait > 0. or sample > 0.:
			return
		sample = .075
		var id := _spot()
		if id.is_empty() or seen.has(id) or not _free() or not _visible(id):
			return
		_begin(id)
	elif not _free() or _spot() != active:
		_finish()
	else:
		_update(dt)


func _begin(id: String) -> void:
	active = id
	actor.play_pose("Doorway" if id in ["entry","landing"] else "Idle", 0.)
	actor.player.pause()
	pivot = actor.to_local(rig.to_global(rig.get_bone_global_pose(head).origin))
	elapsed = 0.
	retreat = -1.
	glance = 0.
	patience = rng.randf_range(.8, 1.12) * SPOTS[id][6]
	# Вид сквозь запылённое стекло. Ограничиваем отблеск фонарика на фарфоре.
	var depth := -.023 if id == "nursery" else 1.
	actor._face.set_shader_parameter("threshold", Vector4(0,0,0,depth))
	_pose(0.)
	actor.show()
	mask.show()


func _update(dt: float) -> void:
	elapsed += dt
	var spot: Array = SPOTS[active]
	var delta: Vector3 = spot[0] - cam.global_position
	if not cam.is_position_in_frustum(spot[0]) or delta.length_squared() < .85:
		_finish()
		return
	var arrive := .24 if active == "nursery" else .15
	if active == "beams":
		arrive = .27
	if elapsed > arrive * .68 and not seen.has(active):
		seen[active] = true
	if seen.has(active) and -cam.global_basis.z.dot(delta.normalized()) > .975:
		glance += dt
	if retreat < 0. and (elapsed > patience or glance > (.18 if active == "beams" else .32)):
		retreat = elapsed
	if retreat >= 0. and elapsed - retreat >= .16:
		_finish()
		return
	var amount := 1. - pow(1. - minf(elapsed / arrive, 1.), 3.)
	if retreat >= 0.:
		amount = 1. - smoothstep(0., .16, elapsed - retreat)
	_pose(amount)


func _pose(amount: float) -> void:
	var s: Array = SPOTS[active]
	var normal: Vector3 = s[1]
	var pos: Vector3 = s[0] + s[2] * (1. - amount)
	var body := Basis.looking_at(-normal)
	if active == "beams":
		body *= Basis(Vector3.BACK, PI)
	elif active == "vera":
		# Туловище лежит поперёк коридора, вдоль пола за косяком.
		body *= Basis(Vector3.BACK, 1.58)
	elif active == "entry":
		body *= Basis(Vector3.BACK, .21)
	var gaze := normal.lerp(pos.direction_to(cam.global_position), .84).normalized()
	var tilt: float = s[3] + .11 * sin(elapsed * 2.5)
	var face := Basis.looking_at(-gaze) * Basis(Vector3.BACK, tilt)
	var scale_factor: float = s[4]
	var origin := pos - face.z * .115 * scale_factor
	actor.global_transform = Transform3D(body.scaled(Vector3.ONE * scale_factor), origin) * Transform3D(Basis.IDENTITY, -pivot)
	rig.set_bone_global_pose(head, rig.global_transform.affine_inverse() * Transform3D(face.scaled(Vector3.ONE * scale_factor), origin))
	actor._face.set_shader_parameter("smile", smoothstep(.07,.57,elapsed))
	mask.global_position = pos + gaze * .39 + Vector3(.065,.14,.06)
	mask.light_energy = s[5] * amount


func _finish() -> void:
	actor.hide()
	mask.hide()
	wait = rng.randf_range(19.,32.) if seen.has(active) else .48
	active = ""

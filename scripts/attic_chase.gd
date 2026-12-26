extends Node
## Событие второй примерки. Кадр и управление всегда остаются у игрока.
enum Stage { IDLE, FRAME, WATCH, CROUCH, RUN, QUIET, FALL, STILL, STRIKE, DONE }
const BANK = preload("res://scripts/living_audio.gd").BANK
const HEIGHT := .609
# Куклу с силой сбрасывают вниз. После толчка она падает с постоянным ускорением.
const THROW_SPEED := 4.85
const GRAVITY := 9.81
const CROUCH_TIME := .46
const TAKES := {
	"joint": preload("res://audio/attic_chase/joint.wav"),
	"pursuit": preload("res://audio/attic_chase/pursuit.wav"),
	"palm0": preload("res://audio/attic_chase/palm0.wav"),
	"palm1": preload("res://audio/attic_chase/palm1.wav"),
	"palm2": preload("res://audio/attic_chase/palm2.wav"),
	"floor": preload("res://audio/attic_chase/floor.wav"),
	"lunge": preload("res://audio/attic_chase/lunge.wav")
}
var voice: AudioStreamPlayer3D
var drop_time: float
var drop_height := 2.53
const STEP := .43
var stage := Stage.IDLE
var clock := 0.
var level: Node
var player: CharacterBody3D
var cam: Camera3D
var men: Array
var actor: Node3D
var q
var frame: Node3D
var fill: OmniLight3D
var anchor: Vector3
var facing: Vector3
var landing: Transform3D
var reminder := 0.
var returning: Array[Dictionary] = []
var retry_at := 0.
var travelled := 0.
var last_beat := -1
var floor_mark: Vector3
var sounds: Array[AudioStreamPlayer3D] = []
var except: Array[RID] = []


func active() -> bool:
	return stage != Stage.IDLE and stage != Stage.DONE


func hush() -> bool:
	return stage in [Stage.QUIET,Stage.FALL,Stage.STILL]


func _stage(next: Stage) -> void:
	stage = next
	clock = 0.


func start(l: Node, group: Array) -> void:
	if stage != Stage.IDLE or group.is_empty(): return
	level = l
	men = group
	player = l.player
	cam = l.player.cam
	except.append(player.get_rid())
	for m in men:
		except.append(m.body.get_rid())
		m.body.process_mode = Node.PROCESS_MODE_DISABLED
		m.q.node.visible = false
		m.q.yaw = 0.
		m.q.pitch = 0.
		m.q.set_pose(m.home_pose)
	q = men.back().q
	actor = q.node
	anchor = Vector3(clampf(player.position.x*.29,-.78,.78),0,-33.92)
	actor.global_position = anchor
	actor.rotation.y = _yaw(anchor.direction_to(player.global_position))
	actor.visible = true
	q.set_pose("slump")
	frame = level.get_node("Attic/FrameSkull").duplicate()
	level.get_node("Attic").add_child(frame)
	frame.scale = Vector3.ONE*.68
	frame.global_position = anchor+Vector3(.48,.045,-.16)
	frame.rotation = Vector3(.0,PI*.5,-.07)
	fill = OmniLight3D.new()
	fill.light_color = Color("a1ccff")
	fill.light_energy = .72
	fill.omni_range = 2.6
	fill.light_volumetric_fog_energy = .0
	actor.get_parent().add_child(fill)
	fill.global_position = anchor+Vector3(.51,1.52,-.85)
	_stage(Stage.FRAME)
	_cue("skid",frame.global_position,-3.,1.13)


func _yaw(d: Vector3) -> float:
	return atan2(d.x,d.z)


func _cue(key: String, at: Vector3, gain: float, speed := 1.) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.stream = TAKES[key] if TAKES.has(key) else BANK[key] if BANK.has(key) else level._stream(key)
	s.volume_db = gain
	s.max_db = minf(-2.,gain+3.)
	s.pitch_scale = speed
	s.unit_size = 4.
	s.panning_strength = 1.12
	s.finished.connect(s.queue_free)
	add_child(s)
	s.global_position = at
	sounds.append(s)
	s.play()
	return s


func _cut() -> void:
	for s in sounds:
		if is_instance_valid(s):
			var fade := s.create_tween()
			fade.tween_property(s,"volume_db",-62.,.09)
			fade.tween_callback(s.queue_free)
	sounds.clear()


func _visible(at: Vector3) -> bool:
	if not cam.is_position_in_frustum(at): return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position,at,1,except)
	return player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _clear(box: Vector3, pos: Vector3, yaw: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = box
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP,yaw),pos)
	query.exclude = except
	return player.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()


# Выбираем свободный участок перед игроком. У стены ждём разворота,
# вместо того чтобы бросить куклу в шкаф или за спину.
func _drop_site() -> bool:
	# Под скатами места меньше, чем под коньком. Учитываем начальную скорость броска.
	for height in [2.61,2.13,1.79]:
		if _try_clearance(height):
			drop_height = height-.08
			drop_time = (sqrt(THROW_SPEED*THROW_SPEED+2.*GRAVITY*drop_height)-THROW_SPEED)/GRAVITY
			return true
	return false


func _try_clearance(clearance: float) -> bool:
	var f := -cam.global_basis.z
	f.y = 0.
	f = f.normalized()
	var lead := player.velocity.slide(Vector3.UP).limit_length(3.)*.31
	for dist in [1.48,1.05,1.93,.75,2.32]:
		for angle in [0.,.42,-.42,.76,-.76]:
			var d := f.rotated(Vector3.UP,angle)
			var at: Vector3 = player.global_position+d*dist+lead
			at.y = 0.
			if absf(at.x)>4.15 or at.z < -42.45 or at.z > -29.55: continue
			if at.distance_to(player.global_position)<.65: continue
			if not (_visible(at+Vector3.UP*1.18) or _visible(at+Vector3.UP*.26)): continue
			for turn in [1.45,-1.32,.91,-.83,0.]:
				var y: float = _yaw(d)+turn
				if not _clear(Vector3(1.04,clearance,1.91),at+Vector3.UP*(clearance*.5+.055),y): continue
				landing = Transform3D(Basis(Vector3.UP,y)*Basis(Vector3.RIGHT,-PI*.5),at+Vector3.UP*.102)
				return true
	return false


func _watch(dt: float) -> void:
	reminder += dt
	if reminder > 6.:
		sounds = sounds.filter(func(s): return is_instance_valid(s))
		reminder = 0.
		_cue("knock",anchor+Vector3.UP*.7,-3.,.78)
	# Достаточно увидеть картину или саму фигуру рядом с ней.
	if not (_visible(frame.global_position+Vector3(0,.06,-.22)) or _visible(anchor+Vector3.UP*1.24)):
		return
	facing = (player.global_position-anchor).slide(Vector3.UP).normalized()
	_stage(Stage.CROUCH)
	_cue("joint",anchor+Vector3.UP*1.35,-2.,1.06)


func _crouch() -> void:
	var k := smoothstep(.025,.36,clock)
	actor.rotation.y = _yaw(facing)
	actor.global_position = anchor-Vector3.UP*HEIGHT*k
	q.set_pose("slump")
	q.crawl(0.,k,smoothstep(.18,CROUCH_TIME,clock))
	fill.global_position = anchor+Vector3.UP*(1.52-.63*k)+facing*.91
	if clock >= CROUCH_TIME:
		_stage(Stage.RUN)
		voice = _cue("pursuit",anchor+Vector3.UP*.52,-8.,1.02)


func _vanish() -> void:
	_cut()
	actor.visible = false
	fill.visible = false
	_stage(Stage.QUIET)


func _run(dt: float) -> void:
	var offset := (player.global_position-anchor).slide(Vector3.UP)
	var distance := offset.length()
	var step := minf((4.45+minf(5.25,clock*7.1))*dt,distance-1.72)
	if step < .002 or clock > 2.35:
		_vanish()
		return
	var direct := offset.normalized()
	var found := false
	for turn in [0.,.52,-.52,1.04,-1.04]:
		var d := direct.rotated(Vector3.UP,turn)
		var next: Vector3 = anchor+d*step
		if not _clear(Vector3(.87,.68,1.44),next+Vector3.UP*.42,_yaw(d)): continue
		facing = d
		anchor = next
		found = true
		break
	if not found:
		_vanish()
		return
	travelled += step
	if is_instance_valid(voice):
		voice.global_position = anchor+Vector3.UP*.54+facing*.5
		voice.pitch_scale = 1.02+minf(.24,clock*.29)
	var phase := travelled/1.95
	actor.rotation.y = lerp_angle(actor.rotation.y,_yaw(facing),minf(1.,dt*17.))
	actor.global_position = anchor+Vector3.UP*(-HEIGHT+.019*sin(phase*TAU*2.))
	q.crawl(phase,1.,1.)
	fill.global_position = anchor+Vector3.UP*.96+facing*.89
	fill.light_energy = .36
	var beat := floori(phase*2.)
	if beat != last_beat:
		last_beat = beat
		# Два упора кистей за один цикл. Передние лапы звучат поочерёдно.
		var side := 1. if beat%2 == 0 else -1.
		var pos := anchor+facing*.61+facing.cross(Vector3.UP)*(.28*side)
		_cue("palm%d"%(beat%3),pos,-5.5,randf_range(.89,1.12))


func _fall() -> void:
	var t := minf(clock/drop_time,1.)
	var tm := clock-drop_time
	var height := drop_height-THROW_SPEED*clock-.5*GRAVITY*clock*clock
	var roll := .21*(1.-t)
	if tm>=0.:
		if not fill.visible:
			fill.visible = true
			_cue("floor",landing.origin,-2.5)
			player.shake = .31
		height = absf(sin(21.*tm))*.127*exp(-7.*tm)
		roll = sin(22.*tm)*.15*exp(-6.*tm)
	actor.global_transform = Transform3D(landing.basis*Basis(Vector3.RIGHT,roll),landing.origin+Vector3.UP*height)
	actor.global_position -= actor.global_basis.y*.89
	if tm>.46:
		_cut()
		floor_mark = player.global_position
		_stage(Stage.STILL)


# Даже если Миша отвернулся, бросок оказывается в поле зрения.
# Используем систему координат камеры, саму камеру не перемещаем.
func _strike() -> void:
	var t := smoothstep(0.,.17,clock)
	var basis := cam.global_basis*Basis(Vector3.BACK,.17-.29*t)
	var eyes := cam.global_position-cam.global_basis.z*lerpf(.62,.285,t)-cam.global_basis.y*.29*(1.-t)
	var head: int = q.idx["Head"]
	var skull: Transform3D = q.sk.get_bone_global_pose(head)*q.sk.get_bone_global_rest(head).affine_inverse()
	var center: Vector3 = skull*Vector3(0,1.644,.0)
	actor.global_transform = Transform3D(basis,eyes-basis*center)
	fill.global_position = cam.global_position+cam.global_basis.x*.19+cam.global_basis.y*.06
	fill.light_energy = .034
	if clock > .56:
		_finish()


func _finish() -> void:
	_stage(Stage.DONE)
	fill.queue_free()
	frame.queue_free()
	for m in men:
		var n: Node3D = m.q.node
		n.global_transform = m.home
		n.visible = true
		m.pose = m.home_pose
		m.q.yaw = 0.
		m.q.pitch = 0.
		m.q.set_pose(m.pose)
		m.stare = 0.
		m.cool = randf_range(9.,14.)
		if n.global_position.distance_to(player.global_position) < .64:
			n.visible = false
			returning.append(m)
		else:
			m.body.process_mode = Node.PROCESS_MODE_INHERIT
	level.attic.next_ev = 10.
	level.attic.next_snd = 7.


# Не возвращаем твёрдую фигуру внутрь игрока, если он занял её место.
func restore_clear() -> void:
	for i in range(returning.size()-1,-1,-1):
		var m := returning[i]
		if m.q.node.global_position.distance_to(player.global_position) > .69:
			m.q.node.visible = true
			m.body.process_mode = Node.PROCESS_MODE_INHERIT
			returning.remove_at(i)


func tick(dt: float) -> void:
	clock += dt
	match stage:
		Stage.FRAME:
			frame.rotation.z = -.07-1.5*minf(1.,pow(clock/.39,2.))
			if clock >= .39:
				_cue("bang",frame.global_position,-1.,.87)
				_cue("clink",frame.global_position,-3.,.75)
				_stage(Stage.WATCH)
		Stage.WATCH:
			_watch(dt)
		Stage.CROUCH:
			_crouch()
		Stage.RUN:
			_run(dt)
		Stage.QUIET:
			if clock >= 2. and clock >= retry_at:
				retry_at = clock+.12
				if _drop_site():
					q.set_pose("tumble")
					q.transition("limp",drop_time+.15)
					actor.visible = true
					fill.global_position = landing.origin+Vector3.UP*.86
					fill.light_energy = .22
					_stage(Stage.FALL)
					_fall()
		Stage.FALL:
			_fall()
		Stage.STILL:
			if (player.global_position-floor_mark).slide(Vector3.UP).length() >= STEP:
				_stage(Stage.STRIKE)
				q.set_pose("brace")
				q.transition("reach",.21)
				# Крик вплотную остаётся в центре, даже если игрок резко повернулся.
				var scream := AudioStreamPlayer.new()
				scream.stream = TAKES["lunge"]
				scream.volume_db = -4.
				scream.finished.connect(scream.queue_free)
				add_child(scream)
				scream.play()
				player.shake = .49
				_strike()
		Stage.STRIKE:
			_strike()

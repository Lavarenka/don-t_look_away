extends Node
## Вторая встреча в ванной. Открытие и камера используют одни и те же часы.
const SPIRIT = preload("res://scripts/spirit.gd")
const HAND = preload("res://scripts/spirit3_reach.gd")
const BURST := .065
const STRIKE := .21
const FLOOR := STRIKE + .49
const BREATH := FLOOR + .61
const LAST := BREATH + .87
const BLACK := LAST + .28
var bath: Node
var L: Node
var p: CharacterBody3D
var g: Node3D
var lamp: OmniLight3D
var wrists: Array[SkeletonModifier3D] = []
var eyes: Vector3
var start: Vector3
var brace: Vector3
var landing: Vector3
var yaw: float
var start_yaw: float
var head: Transform3D
var torch_energy: float
var old_near: float
var controls: Array[CanvasItem] = []
var old_physics: bool

## Подготавливаем позу при хлопке двери, чтобы открытие не ждало скелет.
func prepare(room: Node) -> void:
	bath = room
	L = bath.L
	p = L.player
	g = SPIRIT.new()
	g.position = Vector3(bath.INNER_C.x-.07,bath.Y2+25.,bath.INNER_C.z+.42)
	g.rotation.y = PI
	L.add_child(g)
	g.set_layer(1 | bath.MIRROR_LAYER)
	g.freeze("reach",1.2)
	g.watch_head = false
	g.murmur = false
	g.set_blood(.86)
	g.set_eyes(.43)
	g.set_shiver(.12)
	if g.hair_sim:
		g.hair_sim.influence = 0.
	if g.v3:
		for side in ["R","L"]:
			var hand := HAND.new()
			hand.side = side
			g.sk.add_child(hand)
			g.sk.move_child(hand,g.face.get_index())
			wrists.append(hand)
	# Перед началом прыжка измеряем реальное смещение глаз в этой позе.
	eyes = g.to_local(await g.face_point())
	g.hide()
	lamp = OmniLight3D.new()
	lamp.omni_range = 1.24
	lamp.light_color = Color(.63,.77,1.)
	lamp.light_energy = 0.
	lamp.light_volumetric_fog_energy = 0.
	add_child(lamp)

func run() -> void:
	L.busy = true
	p.frozen = true
	old_physics = p.is_physics_processing()
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	torch_energy = p.flash_energy
	p.shake = 0.
	p.flicker = 0.
	old_near = p.cam.near
	p.cam.near = minf(old_near,.018)
	head = p.head.transform
	start = p.global_position
	start_yaw = p.rotation.y
	# Шаг назад из зоны движения створки. Проверяем объём всего игрока.
	var lane := Vector3(bath.INNER_C.x-.07,start.y,minf(start.z,bath.INNER_C.z-1.21))
	brace = _travel(start,lane-start)
	var axis: Vector3 = (brace-Vector3(lane.x,start.y,bath.INNER_C.z)).normalized()
	yaw = atan2(axis.x,axis.z)
	landing = _travel(brace,axis*.53)
	for item in [L.obj_label,L.hint_label,L.msg_label,L.aim_dot,L.inv._toast]:
		if item.visible:
			controls.append(item)
			item.hide()
	L.floor2.sound.hold(BLACK+2.28)
	L._sfx3d("floor1/latch",bath.INNER_C,-4.,.84)
	L._sfx3d("creak",bath.INNER_C,-13.,1.39)
	var seq := create_tween()
	seq.tween_method(_pose,0.,BURST,BURST)
	seq.tween_callback(func():
		p.flash_energy = 0.
		g.show()
		L._sfx("scream",-6.,1.15,true))
	seq.tween_method(_pose,BURST,STRIKE,STRIKE-BURST)
	seq.tween_callback(func():
		L._sfx("thump",-3.,.76,true)
		L._sfx("floor1/pulse",-9.,1.14,true))
	seq.tween_method(_pose,STRIKE,FLOOR,FLOOR-STRIKE)
	seq.tween_callback(func(): L._sfx("attic_chase/floor",-6.,.88,true))
	seq.tween_method(_pose,FLOOR,BREATH,BREATH-FLOOR)
	seq.tween_callback(func(): L._sfx("living/breath1",-13.,.91,true))
	seq.tween_method(_pose,BREATH,LAST,LAST-BREATH)
	seq.tween_callback(func(): L._sfx("scream",-5.,.84,true))
	seq.tween_method(_pose,LAST,BLACK,BLACK-LAST)
	await seq.finished
	g.hide()
	g.queue_free()
	lamp.queue_free()
	L.fade.color.a = 1.
	L.red_flash.color.a = 0.
	p.flash_energy = torch_energy
	p.cam.near = old_near
	bath._candle(true)
	var up := create_tween()
	up.tween_interval(.76)
	up.tween_callback(func(): L._sfx("breath_dark",-10.,1.04,true))
	up.tween_property(L.fade,"color:a",0.,.91)
	up.parallel().tween_method(_rise,0.,1.,1.52)
	await up.finished
	p.head.transform = head
	p.head.rotation.x = -.055
	p.velocity = Vector3.ZERO
	p.set_physics_process(old_physics)
	for item in controls: item.show()
	p.frozen = false
	L.busy = false
	queue_free()

func _travel(origin: Vector3, offset: Vector3) -> Vector3:
	if offset.is_zero_approx(): return origin
	var shape := KinematicCollision3D.new()
	var at := p.global_transform
	at.origin = origin
	if p.test_move(at,offset,shape,.002):
		return origin + shape.get_travel()
	return origin + offset

func _rise(t: float) -> void:
	var k := smoothstep(.12,1.,t)
	p.head.position.y = lerpf(.27,head.origin.y,k)
	p.head.rotation.x = lerpf(1.08,-.055,smoothstep(.02,.9,t))-.12*sin(k*PI)
	p.head.rotation.z = .095*(1.-k)

func _pose(t: float) -> void:
	var step := smoothstep(0.,.135,t)
	var flight := smoothstep(BURST,STRIKE,t)
	var fall := clampf((t-STRIKE)/(FLOOR-STRIKE),0.,1.)
	var drop := fall*fall
	var lean := smoothstep(FLOOR+.34,LAST-.12,t)
	var rush := smoothstep(LAST,LAST+.18,t)
	var impact := sin(PI*clampf((t-STRIKE)/.19,0.,1.))
	var recoil := sin(PI*clampf((t-FLOOR)/.19,0.,1.))
	bath.inner_pivot.rotation.y = lerpf(bath.INNER_CLOSED,bath.INNER_OPEN,smoothstep(0.,.125,t))
	p.global_position = start.lerp(brace,step).lerp(landing,fall*(2.-fall))
	p.rotation.y = lerp_angle(start_yaw,yaw,step)
	p.head.position.y = lerpf(head.origin.y,.27,drop)+.045*recoil
	var pitch := lerpf(head.basis.get_euler().x,-.085,step)
	p.head.rotation.x = pitch+1.165*smoothstep(.01,.98,fall)+.045*impact-.063*recoil
	p.head.rotation.z = .095*fall+.086*impact-.065*recoil
	L.red_flash.color.a = .14*impact+.08*recoil
	L.fade.color.a = .5*recoil+smoothstep(BLACK-.065,BLACK,t)
	if t < BURST: return
	var cam: Camera3D = p.cam
	var eye := cam.global_position
	var view := cam.global_basis
	var stage := Vector3(bath.INNER_C.x-.07,bath.Y2+1.41,bath.INNER_C.z+.26)
	# После удара лицо остаётся над игроком. При откидывании не выходим за длину рук (около 51 см от плеча).
	var dist := .245+.035*smoothstep(0.,1.,fall)-.055*lean-.076*rush
	var target := eye-view.z*dist+view.y*(.015-.025*fall+.025*rush)
	var face := stage.lerp(target,flight)+Vector3.UP*.047*sin(PI*flight)
	var tilt: float = p.head.rotation.x+.06-.105*lean+.04*rush
	var roll := -.17+.25*flight-.215*smoothstep(BREATH-.18,BREATH,t)+.08*rush
	var rot := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,roll)
	g.global_transform = Transform3D(rot,face-rot*eyes)
	g.mouth = .12+.87*flight-.82*smoothstep(FLOOR-.01,BREATH-.06,t)+.83*rush
	g.grimace = g.mouth
	if g.v3:
		g.face.claw = .42*smoothstep(STRIKE-.045,STRIKE,t)
	g.set_shiver(.12+.25*g.mouth)
	if g.hair_sim:
		g.hair_sim.influence = .105*smoothstep(FLOOR+.09,BREATH+.16,t)*(1.-rush)
	lamp.global_position = face+view.z*minf(.31,dist*.79)+view.x*.088+view.y*.035
	lamp.light_energy = (.86-.23*flight-.28*rush)*(1.-.84*recoil)
	for i in wrists.size():
		var side := view.x*(-1. if i==0 else 1.)
		var h := wrists[i]
		var reach := smoothstep(BURST+i*.014,STRIKE-.013,t)
		var hand := face+side*(.20+.10*reach)+rot.z*(.12+.24*reach)-rot.y*(.5-.39*reach)
		var grasp := smoothstep(BURST+.045,STRIKE,t)
		# Запястья под ушами, пальцы огибают голову к затылку.
		var palm := eye+side*.105+view.z*.012-view.y*.055
		h.target = hand.lerp(palm,grasp)
		h.fingers = view.z+view.y*.19-side*.11
		h.palm = -side
		h.grip = reach
		h.pole = side-rot.y*.52
		h.weight = 1.

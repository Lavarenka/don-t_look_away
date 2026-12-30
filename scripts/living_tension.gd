extends Node
## В зале одновременно живёт только одна сцена. Часы идут вместе с игрой.
## Сюжет телевизора всегда может отменить фоновую сцену, включая движение двери.
const FIGURE := preload("res://textures/specter.png")
const TURN := preload("res://textures/portrait_turn.png")
const TARGET := {
	"portrait": Vector3(2.95,1.7,-1.4), "photo": Vector3(0.9,1.65,-0.067),
	"glass": Vector3(2.23,1.49,-3.0), "window": Vector3(-2.8,1.64,-0.54),
	"curtain": Vector3(2.8,1.42,-5.3), "seat": Vector3(-0.3,0.49,-3.0),
	"gap": Vector3(0.31,1.44,-5.96)
}
const DURATION := {"portrait": 3.8, "photo": 3.5, "glass": 2.3, "window": 1.6,
	"curtain": 3.4, "seat": 3.8, "gap": 3.2, "entry": 2.65, "return": 2.3, "knocks": 1.75}
const SOUND := {"portrait":"settle","photo":"paper1","glass":"tap2","window":"tap0",
	"curtain":"curtain","seat":"turn1","gap":"door"}
var L: Node
var player: Node3D
var rng := RandomNumberGenerator.new()
var deck: Array = []
var remaining := 0
var next_event := 0.0
var check_in := 0.0
var quiet := 0.0
var active := ""
var elapsed := 0.0
var pending := 0
var delay := 0.0
var watching := false
var entered_corridor := false
var mats := {}
var panes := {}
var frames := {}
var sounds: Array[AudioStreamPlayer3D] = []


func setup(level: Node) -> void:
	L = level
	player = L.player
	var room := L.get_node_or_null("LivingRoom")
	if not room:
		return
	mats.glass = room.glass_mat
	if room.glass_mat:
		room.glass_mat.set_shader_parameter("specter", FIGURE)
	var pillow := L.get_node("Armchair").find_child("*pillow*",true,false) as MeshInstance3D
	if pillow:
		mats.seat = pillow.get_active_material(0) as ShaderMaterial
	for id in ["portrait","photo"]:
		var frame: Node = L.get_node("Painting4" if id == "portrait" else "Photo2")
		var mesh: MeshInstance3D = frame.find_children("*","MeshInstance3D",true,false)[0]
		var src := mesh.get_active_material(0) as StandardMaterial3D
		if not src or not src.albedo_texture:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/living_portrait.gdshader")
		mat.set_shader_parameter("original",src.albedo_texture)
		mat.set_shader_parameter("turn",TURN)
		mat.set_shader_parameter("oval",id == "photo")
		mats[id] = mat
		frames[id] = mesh
	for id in ["window","curtain"]:
		var pane := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.91,1.82)
		pane.mesh = quad
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/living_pane.gdshader")
		mat.set_shader_parameter("specter",FIGURE)
		mat.set_shader_parameter("shadow",id == "curtain")
		pane.material_override = mat
		pane.visible = false
		mats[id] = mat
		panes[id] = pane
		L.get_node("CurtainW" if id == "window" else "CurtainE").add_child(pane)
		pane.position = Vector3(-0.16 if id == "window" else 0.0,-1.24,0.11)
	for id in TARGET:
		if id == "gap" or mats.get(id):
			deck.append(id)
	# Разные комнаты при повторном прохождении. Не заставляем искать конкретный предмет.
	remaining = rng.randi_range(2,3)
	next_event = rng.randf_range(10,16)
	if frames.has("portrait"):
		frames.portrait.set_surface_override_material(0,mats.portrait)


func glass_fade() -> float:
	if active not in ["window","glass"]:
		return 0.0
	return smoothstep(0.0,0.19,elapsed)*(1.0-smoothstep(DURATION[active]-0.35,DURATION[active],elapsed))


func blocks_house() -> bool:
	return active != "" or pending != 0 or quiet > 0.0 or watching or L.tv_scare


func _sound(key: String, pos: Vector3, db: float, pitch := 1.0) -> void:
	var sound: AudioStreamPlayer3D = L.living_audio.at(key,pos,db,pitch)
	if sound:
		sounds.append(sound)


func cancel() -> void:
	pending = 0
	if watching and L.shade.visible:
		L._shade_hide(false,false)
	watching = false
	for sound in sounds:
		if is_instance_valid(sound):
			sound.queue_free()
	sounds.clear()
	_finish()


func _finish() -> void:
	if active == "":
		return
	match active:
		"seat": mats.seat.set_shader_parameter("pressure",0.0)
		"glass": mats.glass.set_shader_parameter("presence",0.0)
		"window","curtain": panes[active].visible = false
		"portrait","photo": mats[active].set_shader_parameter("amount",0.0)
		"entry","return","gap":
			var g: Node3D = L.pass_g
			g.visible = false
			g.ap.stop()
			g.set_process(false)
			g.rotation = Vector3.ZERO
			g.watch_head = true
			g.life.look_w = 0.0
			g.set_eyes(0.0)
			L.pass_lamp.light_energy = 0.0
			if active == "gap" and not L.door1_open:
				L.door1.rotation.y = 0.0
	active = ""
	quiet = 5.0


func on_channel(n: int) -> void:
	cancel()
	quiet = 3.0
	if n == 0 or L.events.has("tension_%d" % n):
		return
	pending = n
	delay = 2.25 if n == 1 else 1.65


func mistake(kind: int) -> void:
	cancel()
	quiet = 4.0
	match kind:
		0:
			L.living_audio.boost = 1.4
			player.flicker = 0.38
			_sound("sputter",L.tv_screen.global_position,-9)
			L.dwell = 0.0
		1: _start("knocks")
		2:
			L._step_behind()
			watching = L.shade.visible
			L.living_audio.close_breath()
			if not watching:
				_sound("floor1",L._behind_player(1.2),-8,0.81)


func _channel(delta: float) -> void:
	if L.code_progress != pending or not L.tv_on or not L.haunts._in_living():
		cancel()
		return
	delay -= delta
	if delay > 0.0:
		return
	if pending == 1:
		L._glance_ghost()
	else:
		# Не материализуемся в кадре, даже если игрок переключал ТВ боком.
		var pos := Vector3(0.04,0,-3.75)
		var cam: Camera3D = player.cam
		var head := pos + Vector3.UP*1.4
		if cam.is_position_in_frustum(head) or cam.is_position_in_frustum(head - cam.global_basis.x*0.28) \
				or cam.is_position_in_frustum(head + cam.global_basis.x*0.28):
			if delay > -4.0:
				return
			L._step_behind()
		elif player.global_position.distance_to(pos) > 1.15:
			L._shade_show(pos,"peek")
			_sound("board1",pos,-9,0.79)
		else:
			L._step_behind()
	watching = L.shade.visible
	if watching:
		L.events["tension_%d" % pending] = true
	pending = 0
	quiet = 4.5


func _candidate(id: String) -> bool:
	var target: Vector3 = TARGET[id]
	var cam: Vector3 = player.cam.global_position
	var dist := cam.distance_to(target)
	if dist < 0.65 or not L.haunts._sees(target,0.51,4.9,false):
		return false
	match id:
		"portrait","photo":
			return dist < 2.6 and player.is_light_lit() and player.forward().angle_to(target-cam) < 0.29
		"gap": return not L.door1_open and dist > 1.45 and absf(cam.x) < 0.75
		"glass": return cam.x > -0.6 and cam.x < 1.65 and absf(cam.z + 3.0) < 0.95
		"seat": return cam.z > -3.0 and player.is_light_lit() and dist < 2.6
	return true


func tick(delta: float) -> void:
	quiet = maxf(0.0,quiet-delta)
	if L.tv_scare:
		return
	if L.phase == "corridor" and player.global_position.z < -8.0:
		entered_corridor = true
	if watching and not L.shade.visible:
		watching = false
		quiet = 5.0
	if L.busy or player.frozen or L.note_panel.visible or L.inv.is_open or L.haunts.phone_state == "ringing":
		if active != "" or pending or watching:
			cancel()
		return
	if L.shade.visible or L.corr_run:
		if active != "":
			cancel()
		return
	if active != "":
		_animate(delta)
		return
	if pending:
		_channel(delta)
		return
	if not L.lamp_done or quiet > 0.0:
		return
	var pos: Vector3 = player.global_position
	if L.phase == "corridor":
		if L.msg_timer > 0.0:
			return
		if entered_corridor and pos.z > -6.9 and pos.z < -4.7 and not L.events.has("look_back") \
				and not L.events.has("wait_turn") and L.quiet_for(4.0) and player.forward().z > 0.82 \
				and L.haunts._sees(Vector3(0,1.45,0.35),0.44,7.5,false):
			L.events["look_back"] = true
			_start("return")
		return
	if L.phase not in ["intro","hall"]:
		return
	if not L.events.has("doorway"):
		if pos.z < 0.1:
			L.events["doorway"] = true
		elif pos.z < 4.5 and L.haunts.t-L.haunts.last_t > 2.0 and L.haunts._sees(Vector3(0,1.35,-1.6),0.36,6.4,false):
			L.events["doorway"] = true
			_start("entry")
			return
	if L.msg_timer > 0.0 or remaining <= 0 or not L.haunts._in_living() or (L.tv_on and L.dwell < 3.5):
		return
	next_event -= delta
	check_in -= delta
	if next_event > 0.0 or check_in > 0.0 or not L.quiet_for(5.0):
		return
	check_in = 0.19
	if L.haunts.t - L.haunts.last_t < 7.5 or (L.haunts.cues > 0 and not L.haunts.armed.is_empty() and L.haunts.armed_t < 3.0):
		return
	var choices := deck.filter(_candidate)
	if not choices.is_empty():
		var id: String = choices[rng.randi_range(0,choices.size()-1)]
		deck.erase(id)
		remaining -= 1
		next_event = rng.randf_range(26.0,42.0)
		_start(id)

func _start(id: String) -> void:
	active = id
	elapsed = 0.0
	sounds.clear()
	if SOUND.has(id):
		_sound(SOUND[id],TARGET[id],-12,rng.randf_range(0.78,0.94))
	match id:
		"entry","return","gap":
			var g: Node3D = L.pass_g
			g.basis = Basis.IDENTITY
			g.watch_head = true
			g.set_shiver(0.03)
			g.set_blood(0.2)
			if g.v3:
				g.face.claw = 0.0
			L.pass_lamp.position = Vector3(0,1.38,0.37)
			g.global_position = {"entry":L.PASS_A, "return":Vector3(0.08,0,0.32), "gap":Vector3(0.4,0,-6.67)}[id]
			if id == "gap":
				# Проецируем середину щели на плоскость лица чуть дальше створки.
				var eye: Vector3 = player.cam.global_position
				g.position.x = 0.36 + (0.36-eye.x)*0.31/(eye.z+6.22)
			L._face(g,player.global_position)
			g.set_ghostly(0.97 if id != "gap" else 0.18)
			g.set_eyes(0.72 if id == "gap" else 0.35)
			g.visible = true
			g.set_process(true)
			if id == "entry":
				g.rotation.y = PI/2
				g.watch_head = false
				g.play_from("walk",0.16,1.12)
				_sound("floor2",g.global_position,-10,0.9)
			else:
				g.play_from("idle",0.42,0.26)
				if id == "return":
					_sound("floor0",g.global_position,-8,0.7)
		"glass":
			var cam: Vector3 = player.cam.global_position
			# Фиксируем точку с учётом стойки между створками.
			var pane_z := -3.32 if cam.z < -3.0 else -2.68
			var ratio := (2.0*(2.23-cam.x)+0.88)/(2.23-cam.x)
			mats.glass.set_shader_parameter("behind",Vector3(cam.x-0.88,-0.16,cam.z+(pane_z-cam.z)*ratio))
		"photo": frames.photo.set_surface_override_material(0,mats.photo)
		"window","curtain":
			mats[id].set_shader_parameter("weight",0.0)
			panes[id].visible = true
		"knocks": _sound("tap0",TARGET.glass,-7,0.82)


func _animate(delta: float) -> void:
	var prev := elapsed
	elapsed += delta
	var t := elapsed
	var duration: float = DURATION[active]
	var pos: Vector3 = player.global_position
	if t >= duration or (active == "gap" and pos.z < -5.15) or (active == "entry" and pos.z < -0.45) \
			or (active == "return" and (pos.z < -7.3 or pos.z > -2.0)):
		_finish()
		return
	var fade := smoothstep(0.0,0.22,t) * (1.0-smoothstep(duration-0.44,duration,t))
	match active:
		"entry":
			var g: Node3D = L.pass_g
			var pause := smoothstep(0.71,1.13,t) - smoothstep(1.65,1.95,t)
			g.global_position = L.PASS_A.lerp(L.PASS_B,0.46*minf(t,1.0)+0.54*maxf(t-1.65,0.0))
			if prev < 0.76 and t >= 0.76:
				g.play("idle",0.4,0.34)
			if prev < 1.61 and t >= 1.61:
				g.play("walk",1.28,0.22)
			g.rotation.y = PI/2 - 1.05*pause
			g.watch_head = t > 0.58
			g.set_ghostly(1.0 - 0.64*fade)
			L.pass_lamp.light_energy = 0.24*fade
			if prev < 0.85 and t >= 0.85:
				_sound("board0",g.global_position,-11,0.83)
			if prev < 1.84 and t >= 1.84:
				player.flicker = 0.19
		"return":
			L.pass_g.set_ghostly(1.0 - 0.68*fade)
			L.pass_lamp.light_energy = 0.27*fade
		"gap":
			var open := smoothstep(0.0,1.45,t)*(1.0-smoothstep(2.62,3.1,t))
			L.door1.rotation.y = 0.59*open
			L.pass_lamp.light_energy = 0.72*open
			if prev < 3.08 and t >= 3.08:
				_sound("latch",TARGET.gap,-9)
		"knocks":
			if prev < 0.26 and t >= 0.26:
				_sound("tap1",TARGET.glass,-8,0.87)
			if prev < 1.18 and t >= 1.18:
				_sound("tap2",TARGET.glass+Vector3.UP*0.31,-5,0.74)
				player.flicker = 0.24
		"portrait","photo":
			var change := smoothstep(0.35,1.82,t)*(1.0-smoothstep(duration-0.52,duration,t))
			mats[active].set_shader_parameter("amount",change)
		"glass": mats.glass.set_shader_parameter("presence",fade*0.88)
		"seat":
			var sag := smoothstep(0.2,1.18,t)*(1.0-smoothstep(2.55,3.66,t))
			mats.seat.set_shader_parameter("pressure",sag)
			if prev < 2.65 and t >= 2.65:
				_sound("board2",TARGET.seat,-14,1.08)
		"window","curtain":
			var offset := lerpf(0.44,-0.44,t/duration) if active == "curtain" else 0.025*sin(2.9*t)
			mats[active].set_shader_parameter("offset",offset)
			mats[active].set_shader_parameter("weight",fade)

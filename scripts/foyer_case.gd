extends Node
## Первая глава. Все подсказки, каналы и состояние осмотра живут столько же, сколько уровень.
const GLASS := Vector3(1.741,1.49,1.79)
const GRAM := Vector3(-1.15,1.215,-4.6)
const CLOCK := Vector3(1.55,1.84,-5.79)
const SHOW_TIME := 1.5
const MARKS := ["FP_MARK0","FP_MARK1","FP_MARK2"]
var L: Node
var desk: Control
var read := [false,false,false]
var symbol := randi_range(0,2)
var hour := randi_range(1,11)
var minute := 5*randi_range(1,11)
var order_found := false
var mirror_done := false
var mirror_gaze := 0.0
var clock_armed := false
var since_clock := 0.0
var last_action := -10.0
var status := ""
var status_time := 0.0
var tuning: ProgressBar
var caption: Label


func setup(level: Node) -> void:
	L = level
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	desk = preload("res://scripts/foyer_inspect.gd").new()
	layer.add_child(desk)
	desk.setup(self)
	L.targets.append({"id":"fp_gram","pos":GRAM,"th":0.29,"dist":2.2})
	L.targets.append({"id":"fp_glass","pos":GLASS,"th":0.26,"dist":2.35})
	L.extra_hints["fp_gram"] = "FP_LOOK"
	L.extra_hints["fp_glass"] = "FP_REFLECT"
	caption = L._label(17,Color("edd6a6"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.set_anchors_preset(Control.PRESET_CENTER)
	caption.position = Vector2(-300,67)
	caption.size = Vector2(600,30)
	caption.visible = false
	L.hud.add_child(caption)
	tuning = ProgressBar.new()
	tuning.show_percentage = false
	tuning.set_anchors_preset(Control.PRESET_CENTER)
	tuning.position = Vector2(-94,97)
	tuning.size = Vector2(188,4)
	tuning.max_value = 1.0
	tuning.step = 0.001
	for k in ["background","fill"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("c6a86e") if k=="fill" else Color("302f2b")
		tuning.add_theme_stylebox_override(k,box)
	tuning.visible = false
	L.hud.add_child(tuning)


func ready_for_tv() -> bool:
	return order_found and not read.has(false)


func refresh() -> void:
	if L.phase == "door":
		L._set_objective("LVL_18" if L.hallp.clock_open else "FP_MATCH")
	elif L.phase in ["intro","hall"] and L.lamp_done:
		if read.has(false):
			L._set_objective(["FP_FIRST","FP_SECOND","FP_THIRD"][read.find(false)])
		elif not order_found:
			L._set_objective("FP_GRAM")
		else:
			L._set_objective(tr("FP_PLAY") % L.code_progress)


func can_reach(id: String,pos: Vector3) -> bool:
	var p: Vector3 = L.player.global_position
	if id in ["photo1","fp_glass"]:
		if p.z < 0.06 or p.x > pos.x:
			return false
	elif p.z > -0.13 or p.z < -5.99:
		return false
	if id=="fp_glass" and (absf(p.z-GLASS.z)>0.60 or not read[0] or mirror_done or not L.phase in ["intro","hall"]):
		return false
	return L.haunts._sees(pos,0.55,3.0,false)


func open(id: String) -> void:
	if L.hallp.holding or L.player.frozen or L.shade.visible or L.busy:
		return
	if id=="fp_glass":
		if not mirror_done and not L.pass_g.visible:
			_mirror()
		return
	if L.tension.active != "":
		L.tension.cancel()
	if id.begins_with("photo"):
		desk.show_item("photo",int(id.right(1))-1)
	elif id=="fp_gram":
		desk.show_item("slip" if order_found else "records")
	elif id=="h_clock" and not L.hallp.clock_open:
		desk.show_item("clock")


func _unlock_signal() -> void:
	# Если телевизор оставили на нужном канале до разгадки, его можно принять сразу.
	if ready_for_tv() and L.tv_on and L.phase=="hall":
		L.dwell = 0.0
		L.dwell_done = false
		on_switch()


func remember(index: int) -> void:
	if not read[index]:
		read[index] = true
		_unlock_signal()
	var caption_text := tr("FP_%d"%index)%L.CHANNEL_CODE[index]
	if index==1:
		caption_text += "\n"+tr("FP_MARK")+" — "+tr(MARKS[symbol])
	elif index==2:
		caption_text += "\n"+tr("FP_STAMP")+" — %02d:%02d" % [hour,minute]
	L.inv.add_note("LVL_%d"%(13+index),caption_text)
	refresh()


func found_record() -> void:
	order_found = true
	_unlock_signal()
	L.inv.add_note("FP_SLIP")
	L.haunts.done["gramophone"] = true
	if is_instance_valid(L.haunts.gram):
		L.haunts.gram.stop()
	refresh()


func closed(item: String,index: int,solved: bool) -> void:
	last_action = L.time_now
	if item=="photo" and index==0 and read[0] and not mirror_done:
		L.foyer.foley.at("knock1",GLASS,-13.0,0.81)
		L._say("FP_MIRROR",2.6)
	elif item=="slip" and solved:
		L.living_audio.at("spindle",GRAM,-9)
		L.living_audio.at("turn1",L.get_node("Armchair").global_position,-9,0.7)
		L.player.flicker = 0.26
		# Поворот кресла при поднятии пластинки заметен и без звука.
		var chair: Node3D = L.get_node("Armchair")
		var angle := chair.rotation.y
		var tw := create_tween()
		tw.tween_property(chair,"rotation:y",angle-0.32,0.32)
		tw.tween_property(chair,"rotation:y",angle,0.86)
	elif item=="clock" and solved:
		L._say("FP_BEAT",1.6)
		await L.hallp._open_clock()
		clock_armed = L.hallp.clock_open and L.phase in ["intro","hall","key","door"]
		since_clock = 0.0
		refresh()


func on_switch() -> void:
	status_time = 0.0
	status = ""


func received(text: String) -> void:
	status = text
	status_time = 2.4


func watching() -> bool:
	return L.player.cam.global_position.distance_to(L.tv_screen.global_position)<3.25 \
		and L.player.forward().angle_to(L.tv_screen.global_position-L.player.cam.global_position)<0.54


func _process(delta: float) -> void:
	status_time = maxf(status_time-delta,0.0)
	var free: bool = not (L.busy or L.player.frozen or L.note_panel.visible or L.tv_scare or L.inv.is_open)
	var tv: bool = free and L.tv_on and L.phase=="hall" and watching()
	tuning.visible = tv and not L.dwell_done
	caption.visible = tv and (tuning.visible or status_time>0)
	if tuning.visible:
		tuning.value = L.dwell/SHOW_TIME
		caption.text = tr("FP_TUNE")+"    ·    %d / 3"%L.code_progress
	elif caption.visible:
		caption.text = status
	if clock_armed:
		since_clock += delta
		if since_clock>18 or not L.phase in ["intro","hall","key","door"]:
			clock_armed = false
	if not free or L.pass_g.visible or L.shade.visible or L.tension.pending or L.tension.active!="" or L.haunts.phone_state=="ringing":
		mirror_gaze = 0
		return
	var cam: Camera3D = L.player.cam
	if clock_armed and since_clock>0.28 and cam.global_position.distance_to(CLOCK)<3.0 \
			and L.player.forward().z>0.38 and absf(L.player.forward().y)<0.55:
		clock_armed = false
		_turn_scare()
		return
	if read[0] and not mirror_done and L.phase in ["intro","hall"] and L.time_now-last_action>0.48 \
			and absf(cam.global_position.z-GLASS.z)<0.55 and L.haunts._sees(GLASS,0.34,2.35,false):
		mirror_gaze += delta
		if mirror_gaze>0.42:
			_mirror()
	else:
		mirror_gaze = 0.0


func _appear(pos: Vector3) -> void:
	L.busy = true
	L.tension.cancel()
	L.last_loud = L.time_now
	var g: Node3D = L.pass_g
	g.basis = Basis.IDENTITY
	g.global_position = pos
	g.watch_head = false
	g.set_ghostly(0.12)
	g.set_shiver(0.05)
	g.set_eyes(0.48)
	g.set_mouth(0.0)
	g.play_from("idle",0.3,0.48)
	g.visible = true
	g.set_process(true)
	L.pass_lamp.position = Vector3(0,1.44,0.36)
	L.pass_lamp.light_energy = 0.66


func _vanish() -> void:
	var g: Node3D = L.pass_g
	g.visible = false
	g.set_process(false)
	g.ap.stop()
	g.set_mouth(0.0)
	g.set_eyes(0.0)
	g.watch_head = true
	g.basis = Basis.IDENTITY
	L.pass_lamp.light_energy = 0
	L.last_loud = L.time_now
	L.tension.quiet = 5.0
	L.busy = false


# В стекле, но не в комнате. Используем подготовленную модель и существующую камеру.
func _mirror() -> void:
	mirror_done = true
	var cam: Camera3D = L.player.cam
	var p := cam.global_position
	var side := -1.0 if p.z>GLASS.z else 1.0
	var x := maxf(-1.35,p.x-0.68)
	var shift := (GLASS.x*2-p.x-x)/maxf(GLASS.x-p.x,0.15)
	var z := clampf(p.z+(GLASS.z+0.20*side-p.z)*shift,0.4,3.64)
	var g: Node3D = L.pass_g
	var mask := cam.cull_mask
	var light_mask: int = L.pass_lamp.light_cull_mask
	var layers := {}
	for part in g.find_children("*","MeshInstance3D",true,false):
		layers[part] = part.layers
		part.layers = 1<<17
	cam.cull_mask &= ~(1<<17)
	L.pass_lamp.light_cull_mask = 1<<17
	_appear(Vector3(x,0,z))
	g.rotation.y = PI/2
	L.living_audio.at("breath1",g.global_position+Vector3.UP*1.48,-10,0.86)
	await get_tree().create_timer(1.08,false).timeout
	if L.haunts._sees(GLASS,0.64,2.7,false):
		g.set_mouth(0.84,0.15)
		g.set_eyes(0.89)
		L.pass_lamp.light_energy = 0.95
		var rush := create_tween()
		rush.tween_property(g,"global_position",Vector3(1.32,0.025,GLASS.z+0.075*side),0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await rush.finished
		L.foyer.foley.at("knock2",GLASS,-5.0,0.77)
		L.player.shake = 0.14
		L.player.flicker = 0.27
		await get_tree().create_timer(0.14,false).timeout
	_vanish()
	for part in layers:
		part.layers = layers[part]
	cam.cull_mask = mask
	L.pass_lamp.light_cull_mask = light_mask


func _turn_scare() -> void:
	var cam: Camera3D = L.player.cam
	var ahead := -cam.global_basis.z
	var side := cam.global_basis.x
	var start := cam.global_position+ahead*1.14+side*0.38-Vector3.UP*1.49
	_appear(start)
	var g: Node3D = L.pass_g
	L._face(g,cam.global_position)
	L.living_audio.near("shade",-10,0.82)
	g.set_mouth(0.97,0.17)
	var tw := create_tween()
	var end := cam.global_position+ahead*0.48+side*0.095-Vector3.UP*1.49
	tw.tween_property(g,"global_position",end,0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	L.player.shake = 0.15
	L.living_audio.near("sputter",-12,0.82)
	await get_tree().create_timer(0.24,false).timeout
	L.player.flicker = 0.36
	_vanish()

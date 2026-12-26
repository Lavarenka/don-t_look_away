extends Node
## Звуки зала живут на отдельной шине. Остальной дом затихает только на порогах.
const BANK := {
	"hinge": preload("res://audio/creak.wav"),
	"tv_scream": preload("res://audio/floor1/tv_scream.wav"),
	"air": preload("res://audio/floor1/air.wav"),
	"board0": preload("res://audio/floor1/board0.wav"),
	"board1": preload("res://audio/floor1/board1.wav"),
	"board2": preload("res://audio/floor1/board2.wav"),
	"book0": preload("res://audio/living/book0.wav"),
	"book1": preload("res://audio/living/book1.wav"),
	"break": preload("res://audio/floor1/break.wav"),
	"breath0": preload("res://audio/living/breath0.wav"),
	"breath1": preload("res://audio/living/breath1.wav"),
	"cabinet": preload("res://audio/floor1/cabinet.wav"),
	"chain": preload("res://audio/living/chain.wav"),
	"clink": preload("res://audio/floor1/clink.wav"),
	"crt_dial": preload("res://audio/floor1/crt_dial.wav"),
	"crt_hum": preload("res://audio/floor1/crt_hum.wav"),
	"crt_power": preload("res://audio/floor1/crt_power.wav"),
	"crt_snow": preload("res://audio/floor1/crt_snow.wav"),
	"curtain": preload("res://audio/floor1/curtain.wav"),
	"door": preload("res://audio/floor1/door.wav"),
	"drag": preload("res://audio/living/drag.wav"),
	"drawer": preload("res://audio/living/drawer.wav"),
	"ear0": preload("res://audio/living/ear0.wav"),
	"ear1": preload("res://audio/living/ear1.wav"),
	"floor0": preload("res://audio/floor1/floor0.wav"),
	"floor1": preload("res://audio/floor1/floor1.wav"),
	"floor2": preload("res://audio/floor1/floor2.wav"),
	"floor3": preload("res://audio/floor1/floor3.wav"),
	"hang": preload("res://audio/living/hang.wav"),
	"key": preload("res://audio/floor1/key.wav"),
	"latch": preload("res://audio/floor1/latch.wav"),
	"paper0": preload("res://audio/floor1/paper0.wav"),
	"paper1": preload("res://audio/floor1/paper1.wav"),
	"paper2": preload("res://audio/floor1/paper2.wav"),
	"pickup": preload("res://audio/living/pickup.wav"),
	"pile0": preload("res://audio/floor1/pile0.wav"),
	"pile1": preload("res://audio/floor1/pile1.wav"),
	"pile2": preload("res://audio/floor1/pile2.wav"),
	"pile3": preload("res://audio/floor1/pile3.wav"),
	"pipe": preload("res://audio/floor1/pipe.wav"),
	"pulse": preload("res://audio/floor1/pulse.wav"),
	"rain": preload("res://audio/floor1/rain.wav"),
	"record": preload("res://audio/floor1/record.wav"),
	"return": preload("res://audio/floor1/return.wav"),
	"ring": preload("res://audio/floor1/ring.wav"),
	"rupture": preload("res://audio/floor1/rupture.wav"),
	"settle": preload("res://audio/floor1/settle.wav"),
	"shade": preload("res://audio/floor1/shade.wav"),
	"show0": preload("res://audio/floor1/show0.wav"),
	"show1": preload("res://audio/floor1/show1.wav"),
	"show2": preload("res://audio/floor1/show2.wav"),
	"sigh": preload("res://audio/floor1/sigh.wav"),
	"skid": preload("res://audio/floor1/skid.wav"),
	"spindle": preload("res://audio/living/spindle.wav"),
	"sputter": preload("res://audio/floor1/sputter.wav"),
	"swell": preload("res://audio/floor1/swell.wav"),
	"switch": preload("res://audio/floor1/switch.wav"),
	"tap0": preload("res://audio/floor1/tap0.wav"),
	"tap1": preload("res://audio/floor1/tap1.wav"),
	"tap2": preload("res://audio/floor1/tap2.wav"),
	"tick0": preload("res://audio/floor1/tick0.wav"),
	"tick1": preload("res://audio/floor1/tick1.wav"),
	"trees": preload("res://audio/floor1/trees.wav"),
	"turn0": preload("res://audio/floor1/turn0.wav"),
	"turn1": preload("res://audio/floor1/turn1.wav"),
	"turn2": preload("res://audio/floor1/turn2.wav"),
	"wire": preload("res://audio/floor1/wire.wav"),
	"bang": preload("res://audio/floor1/bang.wav"),
	"buzz": preload("res://audio/floor1/buzz.wav"),
	"cloth": preload("res://audio/floor1/cloth.wav"),
	"creep": preload("res://audio/floor1/creep.wav"),
	"eaves": preload("res://audio/floor1/eaves.wav"),
	"inside": preload("res://audio/floor1/inside.wav"),
	"note0": preload("res://audio/floor1/note0.wav"),
	"note1": preload("res://audio/floor1/note1.wav"),
	"note2": preload("res://audio/floor1/note2.wav"),
	"note3": preload("res://audio/floor1/note3.wav"),
	"note4": preload("res://audio/floor1/note4.wav"),
	"nursery": preload("res://audio/floor1/nursery.wav"),
	"passage": preload("res://audio/floor1/passage.wav"),
	"squeak": preload("res://audio/floor1/squeak.wav"),
	"step0": preload("res://audio/floor1/step0.wav"),
	"step1": preload("res://audio/floor1/step1.wav"),
	"step2": preload("res://audio/floor1/step2.wav"),
	"step3": preload("res://audio/floor1/step3.wav"),
	"thump": preload("res://audio/floor1/thump.wav"),
	"thunder": preload("res://audio/floor1/thunder.wav"),
}
var level: Node
var legacy_bus: StringName
var room_bus: StringName
var attenuation := -1.0
var rng := RandomNumberGenerator.new()
var last := {}
var loops: Array[AudioStreamPlayer3D] = []
var hum: AudioStreamPlayer3D
var snow: AudioStreamPlayer3D
var dial: AudioStreamPlayer3D
var power: AudioStreamPlayer3D
var show: AudioStreamPlayer3D
var show_id := -1
var boost := 0.0
var tick_time := 0.65
var tick_side := 0
var next_house := 7.5
var next_close := 25.0
var next_board := 0.0
var last_breath := -20.0
var focus := 0.0
var phone_active := false
var ear_breath: AudioStreamPlayer
var world_breath: AudioStreamPlayer3D
var original_pose := Transform3D.IDENTITY
var crossfade := 0.0
var reverb: AudioEffectReverb
var wet := 0.0


# Общее ненаправленное поле остаётся слышно у дверей. Местные источники
# привязаны к стенам и окнам, а не к повороту головы.
var room_tone: AudioStreamPlayer
var corridor_beds: Array[AudioStreamPlayer3D] = []
var nursery_beds: Array[AudioStreamPlayer3D] = []
var floor_active := false
var quiet_db := 0.0
var next_detail := 12.0
var next_storm := 36.0


func first_floor() -> bool:
	return level.phase in ["intro", "hall", "key", "door", "corridor", "nursery"]


func _setup_floor() -> void:
	room_tone = AudioStreamPlayer.new()
	room_tone.stream = _loop(BANK["inside"])
	room_tone.volume_db = -24
	add_child(room_tone)
	corridor_beds = [
		emitter("passage", Vector3(-1.42,2.23,-9.25), -16, 4.1, true),
		emitter("air", Vector3(1.36,1.6,-15.3), -10, 4.2, true)
	]
	nursery_beds = [
		emitter("nursery", Vector3(-2.46,1.45,-21), -9, 3.2, true),
		emitter("eaves", Vector3(2.46,1.54,-21.6), -11, 3.2, true)
	]
	for bed in corridor_beds + nursery_beds:
		bed.bus = &"Master"
		bed.max_distance = 12.0
		bed.set_meta("base_db",bed.volume_db)
		bed.volume_db = -80.0


func _loop(source: AudioStreamWAV) -> AudioStreamWAV:
	var sample := source.duplicate() as AudioStreamWAV
	sample.loop_end = roundi(sample.get_length() * sample.mix_rate)
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return sample


func _set_floor(active: bool) -> void:
	floor_active = active
	if active:
		room_tone.play()
		level.drone.stop()
	else:
		room_tone.stop()
		for bed in corridor_beds + nursery_beds:
			bed.stop()
	# Фон верхних этажей запускается только после перехода из детской.
	for layer in level.amb_layers.values():
		if active or level.phase == "attic":
			layer.stop()
		elif not layer.playing:
			layer.play()


func _beds(group: Array[AudioStreamPlayer3D], gain: float) -> void:
	for bed in group:
		if gain < 0.0001:
			if bed.playing:
				bed.stop()
			continue
		bed.volume_db = float(bed.get_meta("base_db")) + linear_to_db(gain) - quiet_db
		if not bed.playing:
			bed.play(rng.randf() * bed.stream.get_length())


func _floor_mix(delta: float) -> void:
	var z: float = level.player.global_position.z
	var back := smoothstep(4.6,8.2,-z)
	var child := smoothstep(16.0,19.9,-z)
	var boxed: bool = level.phase == "nursery" and (level.nursery.solved or level.nursery.hiding)
	var listening: bool = level.busy or level.inv.is_open or level.note_panel.visible or level.tv_scare \
		or level.haunts.phone_state == "ringing" or phone_active or level.nursery.viewer.visible
	var still: bool = level.events.has("wait_turn") and not level.events.has("turn_done")
	var target := 15.0 if boxed or still else (7.0 if listening else 0.0)
	quiet_db = move_toward(quiet_db,target,delta*(18.0 if target > quiet_db else 5.0))
	room_tone.volume_db = -20.0 - quiet_db
	_beds(corridor_beds,sin(back*PI*0.5)*cos(child*PI*0.5))
	_beds(nursery_beds,sin(child*PI*0.5))
	if listening or still or boxed or not level.quiet_for(6.0) or level.msg_timer > 0.0 \
			or level.nursery.dancing or not level.haunts.armed.is_empty():
		return
	next_storm -= delta
	if next_storm <= 0.0:
		next_storm = rng.randf_range(49.0,88.0)
		next_detail = maxf(next_detail,11.0)
		next_house = maxf(next_house,11.0)
		var storm := near("thunder",-14.0,rng.randf_range(0.93,1.02))
		storm.bus = &"Master"
		return
	# Дальние события у входа, в узком коридоре и детской. В зале работает _house.
	if z < 0.6 and z > -7.0:
		return
	next_detail -= delta
	if next_detail > 0.0:
		return
	next_detail = rng.randf_range(12.0,23.0)
	var id := int(variant("detail",3).right(1))
	var position: Vector3
	var key: String
	if z >= 0.6:
		position = [Vector3(-1.3,2.6,2.4),Vector3(0,0.25,5.95),Vector3(1.3,1.6,3.4)][id]
		key = ["board2","step1","curtain"][id]
	elif z > -18.0:
		position = [Vector3(-1.4,1.45,z-1),Vector3(1.3,2.62,z+1),Vector3(0,0.1,-17.9)][id]
		key = ["creep","board1","step2"][id]
	else:
		position = [Vector3(1.55,0.5,-23),Vector3(-2.2,1.6,-21),Vector3(-1.2,0.15,-22.6)][id]
		key = ["board0","curtain","cloth"][id]
	var cue := at(key,position,-12.5,rng.randf_range(0.87,1.0))
	cue.bus = &"Master"


# Только для первого этажа. Остальные главы используют прежнюю библиотеку.
const CUES := {
	"click":"switch", "pickup":"key", "glass":"break", "clink":"clink",
	"whoosh":"shade", "sheet_rustle":"curtain", "girl_appear":"sigh",
	"door":"door", "drag":"drag", "squeak":"squeak", "bang":"bang",
	"thump":"thump", "buzz":"buzz", "beam_creak":"settle", "scream_mask":"tv_scream",
	"mb_note0":"note0", "mb_note1":"note1", "mb_note2":"note2", "mb_note3":"note3", "mb_note4":"note4",
	"step0":"step0", "step1":"step1", "step2":"step2", "step3":"step3"
}


func recording(key: String) -> AudioStream:
	match key:
		"knock": return BANK[variant("tap",3)]
		"page": return BANK[variant("paper",3)]
		"creak": return BANK[variant("board",3)]
	return BANK.get(CUES.get(key,""))


func setup(l: Node) -> void:
	level = l
	rng.randomize()
	legacy_bus = _bus("House")
	room_bus = _bus("Living")
	level.child_entered_tree.connect(_route)
	level.inv.child_entered_tree.connect(_route)
	var tv := Vector3(-2.28, 1.18, -3.0)
	hum = emitter("crt_hum", tv, -6, 1.35, true)
	snow = emitter("crt_snow", tv, -60, 1.35, true)
	snow.max_db = -6.0
	dial = emitter("crt_dial", tv, -8, 1.35)
	power = emitter("crt_power", tv, -7, 1.35)
	show = emitter("show0", tv, -8, 1.65)
	show.max_db = -6.0
	loops = [
		emitter("trees", Vector3(-2.76, 1.5, -0.77), -14, 2.6, true),
		emitter("rain", Vector3(2.74, 1.5, -5.2), -15, 2.5, true),
		emitter("air", Vector3(0.0, 2.6, -2.2), -11, 4.0, true),
	]
	for bed in loops:
		bed.set_meta("base_db", bed.volume_db)
	_setup_floor()
	_mix(_weight())


func _bus(prefix: String) -> StringName:
	var label := StringName("%s_%d" % [prefix, get_instance_id()])
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, label)
	return label


func _route(node: Node) -> void:
	if (node is AudioStreamPlayer or node is AudioStreamPlayer3D) and node.bus == &"Master":
		node.bus = legacy_bus


func _weight() -> float:
	var p: Vector3 = level.player.global_position
	if not first_floor() or absf(p.x) > 3.1 or p.y < -0.4 or p.y > 3.0:
		return 0.0
	# Оба помещения первого этапа используют один микс. Старый дом слышен только дальше.
	return smoothstep(-8.2, -4.6, p.z) * (1.0 - smoothstep(6.0, 6.95, p.z))


func hall_blend() -> float:
	return smoothstep(-3.0, 3.6, level.player.global_position.z)


func _mix(weight: float) -> void:
	if weight == attenuation:
		return
	if weight > 0.0 and attenuation <= 0.0:
		for bed in loops:
			bed.play(rng.randf() * bed.stream.get_length())
	elif weight == 0.0 and attenuation > 0.0:
		for bed in loops:
			bed.stop()
		next_close = maxf(next_close, 12.0)
	attenuation = weight
	for label in [legacy_bus, room_bus]:
		var index := AudioServer.get_bus_index(label)
		var gain := weight if label == room_bus else 1.0 - weight
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, gain)))
		AudioServer.set_bus_mute(index, gain <= 0.0)
	# Короткие отражения зала. Восстанавливаем параметры дома при выходе.
	if not reverb:
		for i in AudioServer.get_bus_effect_count(0):
			var fx := AudioServer.get_bus_effect(0, i)
			if fx is AudioEffectReverb:
				reverb = fx
				wet = reverb.wet
				break
	if reverb:
		reverb.wet = lerpf(wet, 0.095, weight)


func variant(key: String, count: int) -> String:
	# Следующая запись всегда отличается, даже если шаги прервал другой звук.
	var prev: int = last.get(key, -1)
	var i := rng.randi_range(0, count - 1 if prev < 0 else count - 2)
	if prev >= 0 and i >= prev:
		i += 1
	last[key] = i
	return key + str(i)


func emitter(key: String, pos: Vector3, db: float, radius := 2.0, looping := false) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.bus = room_bus
	a.stream = BANK[key]
	if looping:
		a.stream = _loop(a.stream)
	a.unit_size = radius
	a.max_distance = 8.6
	a.max_db = db + 3.0
	a.volume_db = db
	a.panning_strength = 1.18
	add_child(a)
	a.global_position = pos
	return a


func at(key: String, pos: Vector3, db: float, pitch := 1.0) -> AudioStreamPlayer3D:
	var a := emitter(key, pos, db, 2.5)
	a.pitch_scale = pitch
	a.finished.connect(a.queue_free)
	a.play()
	return a


func near(key: String, db: float, pitch := 1.0) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = room_bus
	a.stream = BANK[key]
	a.volume_db = db
	a.pitch_scale = pitch
	add_child(a)
	a.finished.connect(a.queue_free)
	a.play()
	return a


func open_door(pos: Vector3, speed: float) -> void:
	# Не обрываем скрип при пересечении порога.
	var bolt := at("latch",pos,-10.0,speed)
	bolt.bus = &"Master"
	var hinge := at("hinge",pos,-14.0,speed)
	hinge.bus = &"Master"


func switch(on: bool) -> void:
	power.pitch_scale = 1.0 if on else 0.86
	power.play()
	boost = 0.0
	if on:
		hum.play()
		snow.volume_db = -60.0
		snow.play()
	else:
		snow.stop()
		hum.stop()
		show.stop()
		show_id = -1


func tune(channel: int) -> void:
	dial.pitch_scale = 0.975 + 0.014 * (channel % 5)
	dial.play()


func _update_tv(delta: float) -> void:
	if show_id != level.tv_show:
		show_id = level.tv_show
		show.stop()
		if show_id >= 0:
			# Смена канала сбрасывает восьмисекундную петлю вместе с видео.
			show.stream = _loop(BANK["show%d" % show_id])
			show.play()
	boost = maxf(0.0, boost - delta)
	var target := -34.0 if show_id >= 0 else (-9.0 if boost > 0.0 else -14.0)
	if level.tv_scare:
		target = -60.0
	snow.volume_db = move_toward(snow.volume_db, target - 7.0 * focus, delta * 320.0)
	show.volume_db = (-11.0 if show_id == 0 else -6.5) - 9.0 * focus


func step() -> void:
	var player: CharacterBody3D = level.player
	var rug: Node3D = level.get_node("Rug")
	var p := rug.to_local(player.global_position)
	var soft := absf(p.x) < 1.27 and absf(p.z) < 0.82
	var pos := player.global_position
	if pos.z < -6.0:
		soft = absf(pos.x-0.2) < 0.62 and absf(pos.z+21.0) < 0.98
	var running := player.velocity.length() > 2.35
	var pitch := rng.randf_range(0.96,1.05) * (1.06 if running else 1.0)
	var db := (-9.0 if running else -12.0) - (3.0 if soft else 0.0)
	var foot := near(variant("pile" if soft else "floor", 4), db + rng.randf_range(-1.1, 0.7), pitch)
	foot.bus = &"Master"
	if not soft and level.time_now > next_board and rng.randf() < 0.16:
		next_board = level.time_now + 4.0
		var wood := at(variant("board",3), pos, -15, rng.randf_range(0.88,1.08))
		wood.bus = &"Master"


func paper() -> void:
	near(variant("paper", 3), -15, rng.randf_range(0.94, 1.06))


func handset(on: bool) -> void:
	phone_active = on
	at("pickup" if on else "hang", level.get_node("Phone").global_position, -9)


func breath_behind(pos: Vector3) -> void:
	# Одна запись дыхания в двух версиях. При повороте звук остаётся в комнате.
	original_pose = level.player.cam.global_transform
	crossfade = 0.0
	ear_breath = near("ear1", -10)
	world_breath = at("breath1", pos, -80)
	world_breath.max_db = -10
	world_breath.unit_size = 0.7
	last_breath = level.time_now


func _track_breath(delta: float) -> void:
	if not is_instance_valid(ear_breath) or not is_instance_valid(world_breath):
		return
	var pose: Transform3D = level.player.cam.global_transform
	var turn := original_pose.basis.z.angle_to(pose.basis.z)
	var movement := pose.origin.distance_to(original_pose.origin)
	var goal := smoothstep(0.08, 0.61, maxf(turn, movement*2.0))
	crossfade = move_toward(crossfade, maxf(crossfade,goal), delta*13.0)
	ear_breath.volume_db = -10.0 + linear_to_db(maxf(0.0001,1.0-crossfade))
	world_breath.volume_db = -10.0 + linear_to_db(maxf(0.0001,crossfade))


func close_breath() -> void:
	if level.time_now - last_breath > 6.0 and not phone_active:
		last_breath = level.time_now
		near(variant("ear", 2), -10, rng.randf_range(0.95,1.03))


func _house(delta: float) -> void:
	if not level.haunts.done.has("clock_stop"):
		tick_time -= delta
		if tick_time <= 0.0:
			tick_time += 1.0
			at("tick%d" % tick_side, level.get_node("Clock").global_position, -19.5 - focus*9.0)
			tick_side = 1 - tick_side
	if level.busy or level.msg_timer > 0.0 or level.note_panel.visible or level.inv.is_open or not level.quiet_for(4.5) or focus > 0.05:
		return
	next_house -= delta
	next_close -= delta
	var pause_in_cues: bool = level.haunts.armed.is_empty() or level.haunts.cues >= 2
	if next_close < 0.0 and level.phase in ["intro","hall"] and pause_in_cues:
		next_close = rng.randf_range(40, 66)
		next_house = 9.0
		_approach()
	elif next_house < 0.0:
		next_house = rng.randf_range(8.0, 15.0)
		match rng.randi_range(0,3):
			0: at("pipe", Vector3(2.74, 0.7, -4.8), -16, rng.randf_range(0.88,1.06))
			1: at("settle", Vector3(-2.55, 2.65, -2.1), -18)
			2: at("curtain", Vector3(-2.6,1.24,-0.85), -17)
			3: at("sigh", Vector3(0.0, 1.4, -6.1), -23, rng.randf_range(0.82,1.06))


func _approach() -> void:
	# Остановить шаги, если игрок успел обернуться. Не вести источник за головой.
	var cam: Camera3D = level.player.cam
	var rear := cam.global_basis.z.slide(Vector3.UP).normalized()
	var side := cam.global_basis.x * (0.42 if rng.randf() < 0.5 else -0.42)
	var origin := level.player.global_position as Vector3
	for i in 3:
		var point := origin + rear*(2.15 - i*0.65) + side
		if absf(point.x) > 2.7 or point.z < -5.7 or point.z > -0.3:
			continue
		if not _can_approach(rear, origin):
			return
		at(variant("floor",4), point, -17 + i*2, 0.81 + 0.045*i)
		await get_tree().create_timer(0.55 - i*0.07, false).timeout
	if _can_approach(rear,origin):
		close_breath()
		if rng.randf() < 0.32:
			level._say("LVL_28", 2.8)


func _can_approach(rear: Vector3, origin: Vector3) -> bool:
	return attenuation >= 0.95 and level.player.global_position.z < -0.35 and level.player.cam.global_basis.z.dot(rear) > 0.53 \
		and origin.distance_to(level.player.global_position) < 1.1 and level.quiet_for(2.5) \
		and level.msg_timer <= 0.0 and not level.note_panel.visible and not level.inv.is_open and focus < 0.05


func _process(delta: float) -> void:
	var active := first_floor()
	if active != floor_active:
		_set_floor(active)
	_mix(_weight())
	if active:
		_floor_mix(delta)
	if attenuation <= 0.0:
		return
	_track_breath(delta)
	# Текст на экране задерживает новые события, но не приглушает комнату.
	var foreground := is_instance_valid(ear_breath) or phone_active
	var duck: bool = foreground or level.busy or level.haunts.phone_state == "ringing" or level.shade.visible
	focus = move_toward(focus, 1.0 if duck else 0.0, delta*(5.5 if duck else 1.6))
	# Кроссфейд только для атмосферы. Хвосты шагов, стуков и телевизор не обрываются.
	var fade := linear_to_db(maxf(0.001, cos(hall_blend()*PI*0.5)))
	for bed in loops:
		bed.volume_db = float(bed.get_meta("base_db")) - 6.0 * focus + fade
	if level.tv_on:
		_update_tv(delta)
	if attenuation > 0.9 and level.player.global_position.z < -0.35:
		_house(delta)


func _exit_tree() -> void:
	if reverb:
		reverb.wet = wet
	for label in [room_bus, legacy_bus]:
		var index := AudioServer.get_bus_index(label)
		if index > 0:
			AudioServer.remove_bus(index)

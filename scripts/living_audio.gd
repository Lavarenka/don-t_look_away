extends Node
## Звуки зала живут на отдельной шине. Остальной дом затихает только на порогах.
const BANK := {
	"ru_hero32": preload("res://audio/living/ru_hero32.wav"),
	"en_hero32": preload("res://audio/living/en_hero32.wav"),
	"air": preload("res://audio/living/air.wav"),
	"board0": preload("res://audio/living/board0.wav"),
	"board1": preload("res://audio/living/board1.wav"),
	"board2": preload("res://audio/living/board2.wav"),
	"book0": preload("res://audio/living/book0.wav"),
	"book1": preload("res://audio/living/book1.wav"),
	"break": preload("res://audio/living/break.wav"),
	"breath0": preload("res://audio/living/breath0.wav"),
	"breath1": preload("res://audio/living/breath1.wav"),
	"cabinet": preload("res://audio/living/cabinet.wav"),
	"chain": preload("res://audio/living/chain.wav"),
	"clink": preload("res://audio/living/clink.wav"),
	"crt_dial": preload("res://audio/living/crt_dial.wav"),
	"crt_hum": preload("res://audio/living/crt_hum.wav"),
	"crt_power": preload("res://audio/living/crt_power.wav"),
	"crt_snow": preload("res://audio/living/crt_snow.wav"),
	"curtain": preload("res://audio/living/curtain.wav"),
	"door": preload("res://audio/living/door.wav"),
	"drag": preload("res://audio/living/drag.wav"),
	"drawer": preload("res://audio/living/drawer.wav"),
	"ear0": preload("res://audio/living/ear0.wav"),
	"ear1": preload("res://audio/living/ear1.wav"),
	"en_behind": preload("res://audio/living/en_behind.wav"),
	"en_hero16": preload("res://audio/living/en_hero16.wav"),
	"en_hero17": preload("res://audio/living/en_hero17.wav"),
	"en_hero19": preload("res://audio/living/en_hero19.wav"),
	"en_hush": preload("res://audio/living/en_hush.wav"),
	"en_line": preload("res://audio/living/en_line.wav"),
	"en_world": preload("res://audio/living/en_world.wav"),
	"floor0": preload("res://audio/living/floor0.wav"),
	"floor1": preload("res://audio/living/floor1.wav"),
	"floor2": preload("res://audio/living/floor2.wav"),
	"floor3": preload("res://audio/living/floor3.wav"),
	"hang": preload("res://audio/living/hang.wav"),
	"key": preload("res://audio/living/key.wav"),
	"latch": preload("res://audio/living/latch.wav"),
	"paper0": preload("res://audio/living/paper0.wav"),
	"paper1": preload("res://audio/living/paper1.wav"),
	"paper2": preload("res://audio/living/paper2.wav"),
	"pickup": preload("res://audio/living/pickup.wav"),
	"pile0": preload("res://audio/living/pile0.wav"),
	"pile1": preload("res://audio/living/pile1.wav"),
	"pile2": preload("res://audio/living/pile2.wav"),
	"pile3": preload("res://audio/living/pile3.wav"),
	"pipe": preload("res://audio/living/pipe.wav"),
	"pulse": preload("res://audio/living/pulse.wav"),
	"rain": preload("res://audio/living/rain.wav"),
	"record": preload("res://audio/living/record.wav"),
	"return": preload("res://audio/living/return.wav"),
	"ring": preload("res://audio/living/ring.wav"),
	"ru_behind": preload("res://audio/living/ru_behind.wav"),
	"ru_hero16": preload("res://audio/living/ru_hero16.wav"),
	"ru_hero17": preload("res://audio/living/ru_hero17.wav"),
	"ru_hero19": preload("res://audio/living/ru_hero19.wav"),
	"ru_hush": preload("res://audio/living/ru_hush.wav"),
	"ru_line": preload("res://audio/living/ru_line.wav"),
	"ru_world": preload("res://audio/living/ru_world.wav"),
	"rupture": preload("res://audio/living/rupture.wav"),
	"settle": preload("res://audio/living/settle.wav"),
	"shade": preload("res://audio/living/shade.wav"),
	"show0": preload("res://audio/living/show0.wav"),
	"show1": preload("res://audio/living/show1.wav"),
	"show2": preload("res://audio/living/show2.wav"),
	"sigh": preload("res://audio/living/sigh.wav"),
	"skid": preload("res://audio/living/skid.wav"),
	"spindle": preload("res://audio/living/spindle.wav"),
	"sputter": preload("res://audio/living/sputter.wav"),
	"swell": preload("res://audio/living/swell.wav"),
	"switch": preload("res://audio/living/switch.wav"),
	"tap0": preload("res://audio/living/tap0.wav"),
	"tap1": preload("res://audio/living/tap1.wav"),
	"tap2": preload("res://audio/living/tap2.wav"),
	"tick0": preload("res://audio/living/tick0.wav"),
	"tick1": preload("res://audio/living/tick1.wav"),
	"trees": preload("res://audio/living/trees.wav"),
	"turn0": preload("res://audio/living/turn0.wav"),
	"turn1": preload("res://audio/living/turn1.wav"),
	"turn2": preload("res://audio/living/turn2.wav"),
	"wire": preload("res://audio/living/wire.wav"),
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
var spoken: AudioStreamPlayer
var last_line := ""
var line_time := -20.0
var focus := 0.0
var phone_active := false
var close_voice: AudioStreamPlayer
var world_voice: AudioStreamPlayer3D
var original_pose := Transform3D.IDENTITY
var crossfade := 0.0
var reverb: AudioEffectReverb
var wet := 0.0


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
	loops = [
		emitter("trees", Vector3(-2.76, 1.5, -0.77), -20, 2.6, true),
		emitter("rain", Vector3(2.74, 1.5, -5.2), -20, 2.5, true),
		emitter("air", Vector3(0.0, 2.6, -3.0), -26, 4.0, true),
	]
	for bed in loops:
		bed.set_meta("base_db", bed.volume_db)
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
	if absf(p.x) > 3.1 or p.y < -0.4 or p.y > 3.0:
		return 0.0
	return smoothstep(-6.95, -6.0, p.z) * (1.0 - smoothstep(0.0, 0.95, p.z))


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


func local(key: String) -> String:
	return ("ru_" if TranslationServer.get_locale().begins_with("ru") else "en_") + key


func emitter(key: String, pos: Vector3, db: float, radius := 2.0, looping := false) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.bus = room_bus
	a.stream = BANK[key]
	if looping:
		var sample := a.stream.duplicate() as AudioStreamWAV
		sample.loop_end = roundi(sample.get_length() * sample.mix_rate)
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
		a.stream = sample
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
			var sample := BANK["show%d" % show_id].duplicate() as AudioStreamWAV
			sample.loop_end = roundi(sample.get_length() * sample.mix_rate)
			sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
			show.stream = sample
			show.play()
	boost = maxf(0.0, boost - delta)
	var target := -34.0 if show_id >= 0 else (-9.0 if boost > 0.0 else -14.0)
	if level.tv_scare:
		target = -60.0
	snow.volume_db = move_toward(snow.volume_db, target - 7.0 * focus, delta * 320.0)
	show.volume_db = -8.0 - 9.0 * focus


func step() -> void:
	var player: CharacterBody3D = level.player
	var rug: Node3D = level.get_node("Rug")
	var p := rug.to_local(player.global_position)
	var soft := absf(p.x) < 1.27 and absf(p.z) < 0.82
	var running := player.velocity.length() > 2.35
	var pitch := rng.randf_range(0.96,1.05) * (1.06 if running else 1.0)
	var db := (-12.0 if running else -16.0) - (4.0 if soft else 0.0)
	near(variant("pile" if soft else "floor", 4), db + rng.randf_range(-1.1, 0.7), pitch)
	if not soft and level.time_now > next_board and rng.randf() < 0.16:
		next_board = level.time_now + 4.0
		at(variant("board",3), player.global_position, -18, rng.randf_range(0.88,1.08))


func speak(key: String) -> float:
	if key not in ["LVL_16", "LVL_17", "LVL_19", "LVL_32"] or phone_active:
		return 0.0
	if key == last_line and level.time_now - line_time < 7.0:
		return 0.0
	last_line = key
	line_time = level.time_now
	if is_instance_valid(spoken):
		spoken.queue_free()
	spoken = near(local("hero" + key.right(2)), -8)
	return spoken.stream.get_length()


func paper() -> void:
	near(variant("paper", 3), -18, rng.randf_range(0.94, 1.06))


func handset(on: bool) -> void:
	phone_active = on
	if is_instance_valid(spoken):
		spoken.queue_free()
	at("pickup" if on else "hang", level.get_node("Phone").global_position, -9)


func behind(pos: Vector3) -> float:
	# Бинауральное начало у правого уха. При повороте продолжаем ту же
	# реплику из неподвижной точки позади героя, без повторного старта.
	original_pose = level.player.cam.global_transform
	crossfade = 0.0
	close_voice = near(local("behind"), -6)
	world_voice = at(local("world"), pos, -80)
	world_voice.max_db = -6
	world_voice.unit_size = 0.7
	last_breath = level.time_now
	return close_voice.stream.get_length()


func _track_voice(delta: float) -> void:
	if not is_instance_valid(close_voice) or not is_instance_valid(world_voice):
		return
	var pose: Transform3D = level.player.cam.global_transform
	var turn := original_pose.basis.z.angle_to(pose.basis.z)
	var movement := pose.origin.distance_to(original_pose.origin)
	var goal := smoothstep(0.08, 0.61, maxf(turn, movement*2.0))
	crossfade = move_toward(crossfade, maxf(crossfade,goal), delta*13.0)
	close_voice.volume_db = -6.0 + linear_to_db(maxf(0.0001,1.0-crossfade))
	world_voice.volume_db = -6.0 + linear_to_db(maxf(0.0001,crossfade))


func close_breath() -> void:
	if level.time_now - last_breath > 6.0 and not phone_active:
		last_breath = level.time_now
		near(variant("ear", 2), -10, rng.randf_range(0.95,1.03))


func _house(delta: float) -> void:
	if not level.haunts.done.has("clock_stop"):
		tick_time -= delta
		if tick_time <= 0.0:
			tick_time += 1.0
			at("tick%d" % tick_side, level.get_node("Clock").global_position, -22.5 - focus*12.0)
			tick_side = 1 - tick_side
	if level.busy or level.note_panel.visible or level.inv.is_open or not level.quiet_for(4.5) or focus > 0.05:
		return
	next_house -= delta
	next_close -= delta
	var pause_in_cues: bool = level.haunts.armed.is_empty() or level.haunts.cues >= 4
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
		if rng.randf() < 0.32:
			near(local("hush"), -10)
			last_breath = level.time_now
		else:
			close_breath()


func _can_approach(rear: Vector3, origin: Vector3) -> bool:
	return attenuation >= 0.95 and level.player.cam.global_basis.z.dot(rear) > 0.53 \
		and origin.distance_to(level.player.global_position) < 1.1 and level.quiet_for(2.5) \
		and not level.note_panel.visible and not level.inv.is_open and focus < 0.05


func _process(delta: float) -> void:
	_mix(_weight())
	if attenuation <= 0.0:
		return
	_track_voice(delta)
	var talking := is_instance_valid(spoken) or is_instance_valid(close_voice) or phone_active
	var duck: bool = talking or level.busy or level.haunts.phone_state == "ringing" or level.shade.visible
	focus = move_toward(focus, 1.0 if duck else 0.0, delta*(5.5 if duck else 1.6))
	for bed in loops:
		bed.volume_db = float(bed.get_meta("base_db")) - 9.0 * focus
	if level.tv_on:
		_update_tv(delta)
	if attenuation > 0.9:
		_house(delta)


func _exit_tree() -> void:
	if reverb:
		reverb.wet = wet
	for label in [room_bus, legacy_bus]:
		var index := AudioServer.get_bus_index(label)
		if index > 0:
			AudioServer.remove_bus(index)

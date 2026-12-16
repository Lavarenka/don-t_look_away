extends Node
## Только прежние звуки уровня и инвентаря проходят через этот микшер.
## Новые источники привязаны к самому телевизору. Громкость Master не меняется.
var level: Node
var legacy_bus: StringName
var attenuation := 0.0
var hum: AudioStreamPlayer3D
var snow: AudioStreamPlayer3D
var dial: AudioStreamPlayer3D
var power: AudioStreamPlayer3D
var boost := 0.0


func setup(l: Node) -> void:
	level = l
	legacy_bus = StringName("House_%d" % get_instance_id())
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, legacy_bus)
	level.child_entered_tree.connect(_route)
	level.inv.child_entered_tree.connect(_route)
	hum = _speaker(preload("res://audio/living/crt_hum.wav"), -6.0, true)
	snow = _speaker(preload("res://audio/living/crt_snow.wav"), -60.0, true)
	dial = _speaker(preload("res://audio/living/crt_dial.wav"), -8.0, false)
	power = _speaker(preload("res://audio/living/crt_power.wav"), -7.0, false)


func _route(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer3D:
		if node.bus == &"Master" or (node.bus == &"Phone" and _weight() > 0.0):
			node.bus = legacy_bus


func _weight() -> float:
	var p: Vector3 = level.player.global_position
	if absf(p.x) > 3.1 or p.y < -0.4 or p.y > 3.0:
		return 0.0
	return smoothstep(-6.9, -6.0, p.z) * (1.0 - smoothstep(0.0, 0.95, p.z))


func _speaker(sample: AudioStreamWAV, db: float, looping: bool) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	if looping:
		sample = sample.duplicate() as AudioStreamWAV
		sample.loop_end = roundi(sample.get_length() * sample.mix_rate)
		sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	a.stream = sample
	a.volume_db = db
	a.unit_size = 1.35
	a.max_distance = 6.3
	a.position = Vector3(0.0, 0.26, 0.27)
	level.get_node("TV").add_child(a)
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


func tune(channel: int) -> void:
	dial.pitch_scale = 0.975 + 0.014 * (channel % 5)
	dial.play()


func _process(delta: float) -> void:
	var weight := _weight()
	if weight != attenuation:
		attenuation = weight
		var index := AudioServer.get_bus_index(legacy_bus)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, 1.0-weight)))
		AudioServer.set_bus_mute(index, weight >= 1.0)
	if level.tv_on:
		boost = maxf(0.0, boost - delta)
		var target := -33.0 if level.tv_show >= 0 else (-7.0 if boost > 0.0 else -12.0)
		if level.tv_scare:
			target = -60.0
		snow.volume_db = move_toward(snow.volume_db, target, delta * 320.0)


func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(legacy_bus)
	if index > 0:
		AudioServer.remove_bus(index)

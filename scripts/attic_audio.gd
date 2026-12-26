extends Node
## Только записи из игрового банка. Два окна и перекрытие слышны с разных сторон.
const ROOM = preload("res://scripts/living_audio.gd")
const HALL = preload("res://scripts/foyer_audio.gd")
const MAP := {
	"attic_thud":"bang", "mouse":"squeak", "sheet_rustle":"curtain",
	"books_pile":"return", "spark":"sputter", "scratch":"creep",
	"neck":"return", "gramophone":"record", "beam_creak":"settle",
	"tinnitus":"swell", "pickup":"cloth", "bolt":"latch"
}
var level: Node
var beds: Array[AudioStreamPlayer3D] = []
var depth := 0.0
var exiting := false


func recording(key: String) -> AudioStream:
	match key:
		"knock": return HALL.BANK[level.living_audio.variant("knock",3)]
		"fabric": return ROOM.BANK[level.living_audio.variant("turn",3)]
		"hinge": return ROOM.BANK["hinge"]
	if MAP.has(key):
		return ROOM.BANK[MAP[key]]
	# Голоса, дыхание и сердцебиение остаются из оригинальной библиотеки.
	return level.living_audio.recording(key)


# За спиной. У игрока до семи секунд на поворот, звук не должен
# идти до конца длинной записи после рывка головы.
func behind(pos: Vector3) -> AudioStreamPlayer3D:
	var breath := AudioStreamPlayer3D.new()
	breath.stream = level._stream("breath_dark")
	breath.volume_db = -5.
	breath.max_db = -3.
	breath.unit_size = .95
	breath.pitch_scale = .84
	breath.panning_strength = 1.14
	add_child(breath)
	breath.global_position = pos
	breath.play()
	return breath


func silence(breath: AudioStreamPlayer3D) -> void:
	var tw := breath.create_tween()
	tw.tween_property(breath,"volume_db",-56.,.19)
	tw.tween_callback(breath.queue_free)


func _bed(source: AudioStreamWAV, pos: Vector3, db: float, radius: float) -> void:
	var bed := AudioStreamPlayer3D.new()
	bed.stream = level.living_audio._loop(source)
	bed.unit_size = radius
	bed.panning_strength = .82
	bed.max_distance = 18.0
	bed.volume_db = -70.
	bed.max_db = db+2.0
	bed.set_meta("gain",db)
	add_child(bed)
	bed.global_position = pos
	bed.play()
	beds.append(bed)


func start(l: Node) -> void:
	level = l
	depth = 0.
	exiting = false
	for a in l.amb_layers.values(): a.stop()
	_bed(HALL.BANK["rafters"],Vector3(.2,3.6,-35.7),-13.,4.8)
	_bed(ROOM.BANK["rain"],Vector3(0,2.75,-43.),-9.,5.4)
	_bed(ROOM.BANK["eaves"],Vector3(0,2.75,-29.),-14.,4.6)
	_bed(ROOM.BANK["air"],Vector3(-3.9,1.6,-37.8),-15.,4.)
	set_process(true)


func _process(delta: float) -> void:
	if beds.is_empty() or exiting: return
	if level.phase != "attic":
		stop_roof()
		return
	var a = level.attic
	var target := 1.0
	if a.look.dark:
		target = .12
	elif a.viewer.visible or level.inv.is_open:
		target = .52
	elif level.busy:
		target = .68
	depth = move_toward(depth,target,delta*(2.8 if target < depth else .48))
	var gain := linear_to_db(maxf(.001,depth))
	for bed in beds:
		bed.volume_db = float(bed.get_meta("gain")) + gain


func stop_roof() -> void:
	if exiting: return
	exiting = true
	set_process(false)
	var tw := create_tween().set_parallel()
	for a in beds:
		tw.tween_property(a,"volume_db",-65.,1.35)
		tw.tween_callback(a.queue_free).set_delay(1.4)
	beds.clear()
	if level.living_audio.first_floor(): return
	for key in level.amb_layers:
		var a: AudioStreamPlayer = level.amb_layers[key]
		var db := -16.0 if key == "rain_window" else a.volume_db
		a.volume_db = -60.
		a.play()
		tw.tween_property(a,"volume_db",db,1.55)

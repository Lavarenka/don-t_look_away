extends Node
## Общая акустика холла и ванной. Все точки звука закреплены в доме.
const BANK := {
	"draught":preload("res://audio/floor2/draught.wav"),
	"glass":preload("res://audio/floor2/glass.wav"),
	"wall":preload("res://audio/floor2/wall.wav"),
	"shaft":preload("res://audio/floor2/shaft.wav"),
	"sob":preload("res://audio/floor2/sob.wav"),
	"scrape":preload("res://audio/floor2/scrape.wav"),
	"pipe":preload("res://audio/floor2/pipe.wav"),
	"drip0":preload("res://audio/floor2/drip0.wav"),
	"drip1":preload("res://audio/floor2/drip1.wav"),
	"drip2":preload("res://audio/floor2/drip2.wav"),
}
const HALL := preload("res://scripts/living_audio.gd")
const WINDOW := Vector3(-2.24,-1.51,-41.83)
const LANDING := Vector3(3.1,-1.19,-33.35)
const END_DOOR := Vector3(7.1,-1.9,-35.5)
var L: Node
var wind: AudioStreamPlayer3D
var rain: AudioStreamPlayer3D
var next_event := 10.0
var next_drip := 1.7
var hall_index := 0
var bath_index := 0
var last_voice := -100.
var after_tap := false
var tap_event_used := false
var in_bath := false
var water_mix := 0.
var duck := 0.
var scene_quiet := 0.
var stopped := false
var was_busy := false

func start(level: Node) -> void:
	L = level
	name = "UpstairsAudio"
	wind = _at("draught",LANDING,-60.,1.,4.1,true)
	rain = _at("glass",WINDOW,-60.,1.,3.5,true)

func _at(key: String, pos: Vector3, db: float, speed := 1., radius := 2.5, loop := false) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	var sample: AudioStreamWAV = BANK[key] if BANK.has(key) else HALL.BANK[key]
	a.stream = L.living_audio._loop(sample) if loop else sample
	a.volume_db = db
	a.pitch_scale = speed
	a.unit_size = radius
	a.max_db = minf(0.,db+3.) if not loop else -5.
	a.attenuation_filter_cutoff_hz = 2500
	a.attenuation_filter_db = -15.
	a.panning_strength = 1.18
	add_child(a)
	a.global_position = pos
	if not loop: a.finished.connect(a.queue_free)
	a.play()
	return a

func _fade(a: Node, db: float, delta: float) -> void:
	a.volume_db = move_toward(a.volume_db,db,delta*(45. if db < a.volume_db else 24.))

func _mix(delta: float, blocked: bool) -> void:
	var z: float = L.player.global_position.z
	var bath: Node = L.bath
	var outer := clampf(absf(bath.door_pivot.rotation.y)/1.4,0.,1.)
	var inner := clampf(absf(bath.inner_pivot.rotation.y-bath.INNER_CLOSED)/1.4,0.,1.)
	var through := smoothstep(36.6,38.9,-z)
	water_mix = move_toward(water_mix,through,delta*1.65)
	var curtain := (1.-water_mix)*(12.-7.*outer-5.*inner)
	duck = move_toward(duck,10. if blocked else 0.,delta*(36. if blocked else 6.))
	_fade(wind,-13.-water_mix*17.-duck,delta)
	_fade(rain,-12.-(1.-water_mix)*9.-curtain-duck,delta)
	_fade(L.amb_layers["rain_window"],-22.-12.*water_mix-duck,delta)
	_fade(L.amb_layers["chimney"],-21.-14.*water_mix-duck,delta)
	_fade(L.amb_layers["house_hum"],-24.-duck,delta)
	_fade(L.drone,-20.-8.*water_mix-duck,delta)
	_fade(bath.water_snd,-6.-curtain-duck*.42,delta)

func _muted() -> bool:
	return L.phase != "floor2" or L.hush or L.bedroom.sealed

func _stop() -> void:
	stopped = true
	set_process(false)
	for a in get_children():
		a.stop()
		a.queue_free()

func hold(seconds: float) -> void:
	# Освободить место под скример, осмотр или ответный стук из комнаты Ани.
	scene_quiet = maxf(scene_quiet,seconds)
	if stopped: return
	for a in get_children():
		if a == wind or a == rain or a.has_meta("fading"): continue
		a.set_meta("fading",true)
		var t := a.create_tween()
		t.tween_property(a,"volume_db",-56.,.32)
		t.tween_callback(a.queue_free)

func tap_closed() -> void:
	if not tap_event_used and not L.bath.drained:
		tap_event_used = true
		after_tap = true
		next_event = randf_range(3.5,5.)

func _process(delta: float) -> void:
	if _muted():
		_stop()
		return
	var bath: Node = L.bath
	var z: float = L.player.global_position.z
	if (not in_bath and z < -38.35) or (in_bath and z > -37.75):
		in_bath = not in_bath
		after_tap = false
		next_event = randf_range(7.,11.)
	var busy: bool = L.busy or L.inv.is_open or L.player.frozen or bath.panel.visible or bath.exit_scare in [1,2,4]
	var recent: bool = L.time_now-L.last_loud < 3.8
	if busy and not was_busy: hold(.45)
	was_busy = busy
	scene_quiet = maxf(0.,scene_quiet-delta)
	_mix(delta,busy or recent or scene_quiet > 0.)
	if busy or scene_quiet > 0. or bath.running: return
	if not bath.drained and not recent and not after_tap:
		next_drip -= delta
		if next_drip <= 0.:
			next_drip = randf_range(3.6,7.4)
			var db := lerpf(-17. if not bath.unlocked else -11.,-6.,water_mix)
			_at(L.living_audio.variant("drip",3),bath.TAP+Vector3(0,-.15,0),db,randf_range(.9,1.08),2.15)
	next_event -= delta
	if next_event > 0. or recent or L.msg_timer > 0. or bath.key_taken: return
	if in_bath and bath.drained: return
	next_event = randf_range(15.,23.)
	next_drip = 5.8
	if in_bath: _bath_event()
	else: _hall_event()

func _voice(key: String, point: Vector3, db: float, speed: float) -> void:
	last_voice = L.time_now
	_at(key,point,db,speed,5.5)

func _hall_event() -> void:
	var which := hall_index % 5
	hall_index += 1
	if which == 0 or which == 3:
		if L.time_now-last_voice < 32.:
			hall_index -= 1
			next_event = 8.
			return
		if which == 0: _voice("wall",END_DOOR,-11.,randf_range(.94,1.03))
		else: _voice("shaft",Vector3(-2.2,2.,-33.1),-10.,.94)
	elif which == 1:
		# Пересекает потолок и замирает над последней половицей.
		for i in 4:
			_at(L.living_audio.variant("step",4),Vector3(2.4-i*1.06,.14,-35.3),-6.,.87,3.6)
			await get_tree().create_timer([.61,.52,.97,.45][i]).timeout
			if stopped or _muted() or in_bath or L.busy or scene_quiet > 0.: return
		_at("board1",Vector3(-.9,.14,-35.3),-4.,.76,3.6)
	elif which == 2:
		_at("scrape",Vector3(1.57,-2.29,-37.02),-10.,.87)
	else:
		_at("latch",Vector3(1.67,-2.32,-36.89),-4.,.83,3.2)

func _bath_event() -> void:
	if after_tap:
		after_tap = false
		_at("scrape",L.bath.MIRROR_C+Vector3(0,.05,.34),-12.,1.09)
		return
	var which := bath_index % 4
	bath_index += 1
	if which == 0: _at("sob",Vector3(-3.62,-2.06,-40.23),-7.,1.02,3.4)
	elif which == 1: _at("pipe",L.bath.TUB+Vector3(.2,-.39,.6),-6.,.79)
	elif which == 2 and L.time_now-last_voice > 35.:
		_voice("shaft",Vector3(1.67,-1.1,-35.17),-12.,1.12)
	else: _at("scrape",L.bath.INNER_C,-10.,.83)

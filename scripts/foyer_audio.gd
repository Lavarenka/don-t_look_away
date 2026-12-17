extends Node
## Собственная акустика у входа. На пороге звук плавно переходит в микс зала.
const DOOR := Vector3(0,1.28,5.88)
const FUSE := Vector3(-1.09,1.62,5.67)
const BANK := {
	"landing":preload("res://audio/foyer/landing.wav"),
	"rafters":preload("res://audio/foyer/rafters.wav"),
	"filament":preload("res://audio/foyer/filament.wav"),
	"short":preload("res://audio/foyer/short.wav"),
	"fuse":preload("res://audio/foyer/fuse.wav"),
	"knock0":preload("res://audio/foyer/knock0.wav"),
	"knock1":preload("res://audio/foyer/knock1.wav"),
	"knock2":preload("res://audio/foyer/knock2.wav"),
	"bolt":preload("res://audio/foyer/bolt.wav"),
	"plaster":preload("res://audio/foyer/plaster.wav"),
	"fall":preload("res://audio/foyer/fall.wav")
}
var level: Node
var audio: Node
var wire: AudioStreamPlayer3D
var rain: AudioStreamPlayer3D
var roof: AudioStreamPlayer3D
var arcing := false
var step_time := -5.0


func setup(l: Node) -> void:
	level = l
	audio = l.living_audio
	rain = at("landing",DOOR,-10,1.0,true)
	roof = at("rafters",Vector3(-1.31,2.61,1.6),-17,1.0,true)
	wire = at("filament",Vector3(0,2.42,3),-20,1.0,true)
	mix(1.0)


func at(key: String,pos: Vector3,db: float,pitch := 1.0,loop := false) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.bus = audio.legacy_bus
	a.stream = BANK[key] if BANK.has(key) else audio.BANK[key]
	a.max_distance = 8.4
	a.unit_size = 3.15
	a.max_db = db+1.0
	a.volume_db = db
	a.panning_strength = 1.12
	a.pitch_scale = pitch
	add_child(a)
	a.global_position = pos
	if loop:
		var wav := a.stream.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = roundi(wav.get_length()*wav.mix_rate)
		a.stream = wav
	else:
		a.finished.connect(a.queue_free)
	a.play()
	return a


func mix(power: float) -> void:
	if level.time_now >= 2.5 and not arcing and not level.lamp_done:
		arcing = true
		at("short",FUSE,-13)
	if level.lamp_done:
		if wire.playing:
			wire.stop()
	else:
		wire.volume_db = -20-23*(1.0-power)
	var hush := 5.0 if level.note_panel.visible or level.inv.is_open or level.busy else 0.0
	rain.volume_db = -10.0-hush
	roof.volume_db = -17.0-hush
	# Притушить прежние общие петли только со стороны входа.
	var pos: Vector3 = level.player.global_position
	var k := smoothstep(-0.3,0.56,pos.z) if pos.z < 6.25 and absf(pos.x)<3.2 and pos.y>=-0.2 else 0.0
	level.amb_layers.rain_window.volume_db = -13.0-31.0*k
	level.amb_layers.chimney.volume_db = -15.0-22.0*k
	level.amb_layers.house_hum.volume_db = -16.0-24.0*k


func step() -> void:
	var p: CharacterBody3D = level.player
	var local: Vector3 = level.get_node("HallRunner").to_local(p.global_position)
	var rug := absf(local.x)<0.84 and absf(local.z)<0.536
	var run := p.velocity.length()>2.35
	var sound := AudioStreamPlayer.new()
	sound.bus = audio.legacy_bus
	sound.stream = audio.BANK[audio.variant("pile" if rug else "floor",4)]
	sound.volume_db = (-8.0 if run else -11.0) - (3.5 if rug else 0.0)
	sound.pitch_scale = randf_range(0.94,1.05)*(1.07 if run else 1.0)
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	if not rug and level.time_now-step_time>5.1 and randf()<0.24 and level.quiet_for(2.0):
		step_time = level.time_now
		at(audio.variant("board",3),p.global_position,-16,randf_range(0.78,1.0))

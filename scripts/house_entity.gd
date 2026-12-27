@tool
extends Node3D
## Дом смотрит вдоль локальной оси +Z. Точка опоры находится на полу.
## Doorway и Idle зациклены. Reach и Lunge завершаются возвратом к ожиданию.

@export_enum("Idle", "Doorway", "Reach", "Lunge") var initial_pose := "Idle"

const REGIONS := ["Visage", "Flesh", "Cloth", "Horn", "Glass"]
const SURFACE := preload("res://shaders/house_entity.gdshader")
const TEXTURES := {
	"face_map": preload("res://models/ghosts/ghost_mask_0.png"),
	"face_bump": preload("res://models/ghosts/ghost_mask_2.png"),
	"paper": preload("res://textures/wallpaper/wallpaper_hall_albedo.png"),
	"chalk": preload("res://textures/pbr/rusty_metal_03_diff_2k.jpg"),
	"flakes": preload("res://textures/pbr/rusty_metal_03_nor_gl_2k.jpg"),
}

@onready var player: AnimationPlayer = $Rig.find_child("AnimationPlayer", true, false)

func _ready() -> void:
	for mesh: MeshInstance3D in $Rig.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var region := REGIONS.find(mesh.mesh.surface_get_material(i).resource_name)
			if region < 0:
				continue
			var mat := ShaderMaterial.new()
			mat.shader = SURFACE
			mat.set_shader_parameter("region", region)
			for key in TEXTURES:
				mat.set_shader_parameter(key, TEXTURES[key])
			mesh.set_surface_override_material(i, mat)
	if Engine.is_editor_hint():
		return
	for pose in [&"Idle", &"Doorway"]:
		player.get_animation(pose).loop_mode = Animation.LOOP_LINEAR
	player.animation_finished.connect(_on_finished)
	play_pose(initial_pose, 0.0)

func play_pose(pose: StringName, blend := 0.15) -> void:
	if not player.has_animation(pose):
		push_warning("Неизвестная анимация Дома: " + str(pose))
		return
	player.play(pose, blend)
	player.seek(0.0, true)

func _on_finished(_pose: StringName) -> void:
	play_pose(&"Idle", 0.2)

extends Node3D
## Изолированный просмотр через F6. Не запускает игровые события.

const POSES := [&"Idle", &"Doorway", &"Reach", &"Lunge"]
var yaw := 0.0
var pitch := 0.0
var distance := 5.0
var height := 1.36
var close_up := false

@onready var skeleton: Skeleton3D = $House.find_children("*", "Skeleton3D", true, false)[0]
@onready var head := skeleton.find_bone("Head")

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_frame()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			$House.play_pose(POSES[event.keycode - KEY_1])
		elif event.keycode == KEY_H:
			$Hints.visible = not $Hints.visible
		elif event.keycode == KEY_F:
			close_up = not close_up
			distance = 1.05 if close_up else 5.0
			height = 1.36
			yaw = 0.0
			pitch = 0.0
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			yaw -= event.relative.x * 0.008
			pitch = clampf(pitch + event.relative.y * 0.006, -1.3, 1.3)
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT and not close_up:
			height = clampf(height + event.relative.y * distance * 0.001, 0.1, 2.9)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(0.65, distance / 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(8.0, distance * 1.12)
	_frame()

func _process(_delta: float) -> void:
	if close_up:
		_frame()

func _frame() -> void:
	var focus := Vector3(0, height, 0)
	if close_up:
		focus = skeleton.to_global(skeleton.get_bone_global_pose(head).origin) + Vector3(0, 0, 0.12)
	var offset := Vector3.BACK.rotated(Vector3.RIGHT, -pitch).rotated(Vector3.UP, yaw)
	$Camera.position = focus + offset * distance
	$Camera.position.y = maxf(0.06, $Camera.position.y)
	$Camera.look_at(focus)

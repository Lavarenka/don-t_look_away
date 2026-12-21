extends RefCounted
## Один отпечаток. Оба состояния на одном листе, чтобы при повороте не читать с диска.
const ALBUM := preload("res://textures/family_album.png")
const WIDTH := 0.4032
const NOTICE_TIME := 0.36
const HIDDEN_TIME := 0.24

var _photo: Sprite3D
var _look_time := 0.0
var _away_time := 0.0
var _changed := false
var _normal: Rect2


func _init(portrait: Node3D, index: int) -> void:
	_photo = portrait.get_node("Picture")
	# Поля по краям защищают от примеси соседнего снимка на дальних mip-уровнях.
	var tile := ALBUM.get_size() / Vector2(3, 2)
	var width := tile.x - 10.0
	_normal = Rect2(index * tile.x + 5, 6, width, roundf(width * 4.0 / 3.0))
	_photo.texture = ALBUM
	_photo.region_enabled = true
	_photo.region_rect = _normal
	_photo.pixel_size = WIDTH / width
	var frame := portrait.get_node("Frame")
	if frame.has_node("NewGlass"):
		_add_cracks(frame, index)


## Сначала нужно рассмотреть сам снимок. Пока хоть часть фото в кадре,
## смена блокируется. Камера осколка повторяет камеру игрока.
func watch(cam: Camera3D, delta: float) -> void:
	var center := _photo.global_position
	var offset := center - cam.global_position
	if _look_time < NOTICE_TIME:
		var direction := offset.normalized()
		var facing := -cam.global_basis.z.dot(direction)
		# Не запоминаем портрет на периферии при входе в коридор.
		var frontal := -_photo.global_basis.z.dot(direction)
		if offset.length_squared() < 6.25 and facing > 0.94 and frontal > 0.50 and cam.is_position_in_frustum(center):
			_look_time += delta
		else:
			_look_time = 0.0
		return

	# Описанная сфера покрывает фото 40 x 54 см с запасом на наклон рамы и дрожание камеры.
	for plane in cam.get_frustum():
		if plane.distance_to(center) > 0.36:
			_away_time += delta
			if _away_time >= HIDDEN_TIME:
				_changed = not _changed
				var crop := _normal
				if _changed:
					crop.position.y += ALBUM.get_height() * 0.5
				_photo.region_rect = crop
				_look_time = 0.0
				_away_time = 0.0
			return
	_away_time = 0.0


## Сколы в углах. Координаты на стекле в мм от центра снимка.
## Все ветви одной рамы собираются в один меш и движутся вместе со стеклом.
static func _add_cracks(frame: Node3D, index: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1753 + index
	var chip: Vector2 = [Vector2(-149, 172), Vector2(152, -158), Vector2(139, 187)][index]
	var ends: Array = [
		[Vector2(-85,268), Vector2(-199,235), Vector2(-202,147), Vector2(-177,49),
			Vector2(-91,-64), Vector2(-62,129), Vector2(88,213)],
		[Vector2(201,-215), Vector2(123,-268), Vector2(-92,-245), Vector2(28,-118),
			Vector2(113,74), Vector2(202,-55), Vector2(199,-170)],
		[Vector2(202,112), Vector2(182,267), Vector2(69,268), Vector2(-104,140),
			Vector2(40,111), Vector2(154,-118), Vector2(200,207)]
	][index]
	for end in ends:
		_branch(st, rng, chip, end, 1.35, true)
	for k in 14:
		_branch(st, rng, chip, chip + Vector2.from_angle(k * 2.4) * rng.randf_range(4,24), 0.86, false)
	var pane := MeshInstance3D.new()
	pane.name = "GlassFractures"
	pane.mesh = st.commit()
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var edge := StandardMaterial3D.new()
	edge.vertex_color_use_as_albedo = true
	edge.cull_mode = BaseMaterial3D.CULL_DISABLED
	edge.roughness = 0.36
	edge.metallic_specular = 0.36
	pane.material_override = edge
	frame.add_child(pane)


static func _branch(st: SurfaceTool, rng: RandomNumberGenerator, start: Vector2, end: Vector2, width: float, forks: bool) -> void:
	var count := maxi(2, ceili(start.distance_to(end) / 13.0))
	var axis := start.direction_to(end)
	var a := start
	for i in range(1, count + 1):
		var t := float(i) / count
		var b := start.lerp(end, t)
		if i < count:
			b += axis.orthogonal() * rng.randf_range(-2.5, 2.5)
		var side := a.direction_to(b).orthogonal()
		var lip := side * width * (1.0 - 0.72 * t)
		var normal := Vector3(1,side.y*0.52,-side.x*0.52).normalized()
		var glint := Color("b5c8c9") * rng.randf_range(0.35, 0.94)
		_facet(st, a, b, lip, normal, glint)
		_facet(st, a, b, -lip * 0.82, Vector3.RIGHT, Color("181617"))
		if forks and i % 4 == 2 and t < 0.82:
			var turn := rng.randf_range(0.31, 0.93) * (1 if rng.randf() > 0.5 else -1)
			var tip := b + axis.rotated(turn) * rng.randf_range(14.0, 62.0)
			_branch(st, rng, b, tip.clamp(Vector2(-201,-267), Vector2(201,267)), 0.74, false)
		a = b


static func _facet(st: SurfaceTool, a: Vector2, b: Vector2, edge: Vector2, normal: Vector3, color: Color) -> void:
	st.set_color(color)
	st.set_normal(normal)
	for v in [a, b, b + edge, a, b + edge, a + edge]:
		st.add_vertex(Vector3(0.0496, v.y * 0.001, -v.x * 0.001))

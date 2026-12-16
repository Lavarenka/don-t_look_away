extends SkeletonModifier3D
## Аня v3 (вид 3): юбка балахона — цепочки костей skirt_<i>_<j> от бёдер к подолу (tools/anya3/s2_gown.py).
## Каждый кадр: ткань висит по тяжести (сохраняя расклёш балахона), а где мешают ноги (бедро и голень — капсулы),
## отходит от оси тела наружу, огибая их; у пола — ложится на пол. Чуть отстаёт от движения — как ткань.
## Без этого подол шёл за коленями и в присядке раздувался колоколом, а с физикой SpringBone ноги проходили насквозь.
## Ставится последним модификатором скелета (spirit.gd → _setup_skirt).

var hang := 0.75              ## 0 — форма балахона поворачивается вместе с тазом, 1 — висит строго вниз
var lift := 0.0               ## 0..1 — «всплывает» (волосы дыбом): подол приподнимается и расходится
var lag := 12.0               ## как быстро ткань догоняет (больше — жёстче)
var travel := 0.0             ## доля смещения всей фигуры, передаваемая ткани до расчёта инерции
var _last_origin := Vector3.ZERO
const MARGIN := 0.015         ## зазор между тканью и ногой
const THIGH_R := 0.082         ## бедро и голень у вида 3 (95 % вершин ближе к кости — tools/anya3/leg_r.py)
const SHIN_R := 0.066
const FLOOR_Y := 0.015        ## пол — в осях скелета (ступни стоят на 0)

var _chains := []             ## [ [кость, …], … ]
var _tail := []               ## [ [конец кости в её осях, …], … ]
var _len := []                ## [ [длина, …], … ]
var _rest_dir := []           ## [ [направление кости в покое (оси скелета), …], … ]
var _flare := []              ## [ [наружу/вниз в покое, …], … ]
var _out := []                ## [наружу в покое (горизонталь) — для каждой цепочки]
var _legs := []               ## [ [кость начала, кость конца, радиус], … ]
var _root := -1
var _prev := []               ## сглаженные положения суставов (мир)
var _dt := 1.0 / 60.0
var _snap := true
var clear_hands := false
var _arms: Array[PackedInt32Array] = []
var _angles := [0.0, 0.0]
var _chest: int
var _neck: int
var _waist: int
var _elbows := PackedInt32Array()
var hair_material: ShaderMaterial


func _ready() -> void:
	var sk := get_skeleton()
	_root = sk.find_bone("root")
	if clear_hands:
		_chest = sk.find_bone("spine01")
		_neck = sk.find_bone("neck01")
		_waist = sk.find_bone("spine04")
		for side in ["L", "R"]:
			_elbows.append(sk.find_bone("lowerarm01_" + side))
			var ids := PackedInt32Array()
			for prefix in ["upperarm01_", "wrist_", "finger3_1_", "finger1_3_", "finger2_3_", "finger3_3_", "finger4_3_", "finger5_3_"]:
				ids.append(sk.find_bone(prefix + side))
			_arms.append(ids)
	var i := 0
	while sk.find_bone("skirt_%d_0" % i) >= 0:
		var bl := []
		var j := 0
		while sk.find_bone("skirt_%d_%d" % [i, j]) >= 0:
			bl.append(sk.find_bone("skirt_%d_%d" % [i, j]))
			j += 1
		var tails := []; var lens := []; var dirs := []; var fl := []
		for k in bl.size():
			var b: int = bl[k]
			var t: Vector3 = sk.get_bone_rest(bl[k + 1]).origin if k + 1 < bl.size() else sk.get_bone_rest(b).origin.length() * Vector3.UP
			tails.append(t)
			lens.append(t.length())
			var g := sk.get_bone_global_rest(b)
			var d: Vector3 = (g.basis * t).normalized()
			dirs.append(d)
			fl.append(Vector2(d.x, d.z).length() / maxf(-d.y, 0.2))
		var top := sk.get_bone_global_rest(bl[0]).origin
		var rc := sk.get_bone_global_rest(_root).origin
		var o := Vector3(top.x - rc.x, 0.0, top.z - rc.z).normalized()
		_chains.append(bl); _tail.append(tails); _len.append(lens); _rest_dir.append(dirs); _flare.append(fl); _out.append(o)
		i += 1
	for sd in ["L", "R"]:
		_legs.append([sk.find_bone("upperleg01_" + sd), sk.find_bone("lowerleg01_" + sd), THIGH_R + MARGIN, true])
		_legs.append([sk.find_bone("lowerleg01_" + sd), sk.find_bone("foot_" + sd), SHIN_R + MARGIN, false])


func _process(delta: float) -> void:
	_dt = clampf(delta, 0.001, 0.1)


## Сбросить отставание (показалась в другом месте).
func reset() -> void:
	_snap = true


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-8), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Повернуть кость b (оси скелета) так, чтобы направление from стало to.
static func _turn(sk: Skeleton3D, b: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var q := Quaternion(from.normalized(), to.normalized())
	var g := sk.get_bone_global_pose(b)
	var par := sk.get_bone_parent(b)
	var pg := sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(b, (pg.inverse() * (Basis(q) * g.basis.orthonormalized())).get_rotation_quaternion())


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _chains.is_empty() or _root < 0:
		return
	var xf := sk.global_transform
	var carry := (xf.origin - _last_origin) * travel
	_last_origin = xf.origin
	var inv := xf.affine_inverse()
	var down: Vector3 = (inv.basis * Vector3.DOWN).normalized()      # тяжесть — в осях скелета
	var up := -down
	var rg := sk.get_bone_global_pose(_root)
	var rot := rg.basis.orthonormalized() * sk.get_bone_global_rest(_root).basis.orthonormalized().inverse()
	var axis := rg.origin
	var caps := []
	# У пояса ткань уже отстоит от костей юбки. Полная толщина капсул
	# отталкивала её слишком далеко в стороны. При широком шаге и наклоне
	# плавно возвращаем запас для движения коленей.
	var taper := 0.0
	if clear_hands:
		var torso := sk.get_bone_global_pose(_neck).origin - sk.get_bone_global_pose(_waist).origin
		taper = 0.036 * smoothstep(0.86, 0.98, torso.normalized().dot(up))
	for lg in _legs:
		var a := sk.get_bone_global_pose(lg[0]).origin
		var b := sk.get_bone_global_pose(lg[1]).origin
		if lg[3]:
			a = a.lerp(b, 0.3)          # бедро — от трети: у тазобедренного сустава нога внутри таза, юбку там держит таз
			taper *= smoothstep(0.82, 0.94, (b - a).normalized().dot(down))
		caps.append([a, b, lg[2], lg[3]])
	var k_lag := 1.0 - exp(-lag * _dt)
	if _prev.size() != _chains.size():
		_prev.resize(_chains.size())
		_snap = true
	for ci in _chains.size():
		var bl: Array = _chains[ci]
		var p := sk.get_bone_global_pose(bl[0]).origin
		# наружу (горизонтально): покой, повёрнутый с тазом
		var o: Vector3 = rot * (_out[ci] as Vector3)
		o -= up * o.dot(up)
		o = o.normalized() if o.length() > 0.01 else Vector3.FORWARD
		var inset := taper * smoothstep(0.35, 0.87, absf((_out[ci] as Vector3).x))
		var pts := [p]
		for j in bl.size():
			var L: float = _len[ci][j]
			var shape: Vector3 = rot * (_rest_dir[ci][j] as Vector3)
			var fl: float = _flare[ci][j] * (1.0 + 1.5 * lift)
			var hang_d := (down + o * fl).normalized()
			var d := shape.lerp(hang_d, hang).normalized()
			d = (d + up * 0.9 * lift * (float(j + 1) / bl.size())).normalized()
			var q := p + d * L
			# запаздывание (в мире): ткань догоняет, а не прыгает за телом
			var prev: Array = _prev[ci] if _prev[ci] != null else []
			if not _snap and prev.size() > j and (prev[j] as Vector3).distance_to(xf * q) < 0.6:
				q = inv * ((prev[j] as Vector3) + carry).lerp(xf * q, k_lag)
				q = p + (q - p).normalized() * L
			# ноги — жёстко (после запаздывания): отвести кость наружу от оси тела, пока ни сустав, ни сама кость
			# (точки вдоль неё) не в капсулах; точке на доле t длины нужен сдвиг конца в 1/t раз больше (рычаг)
			var near := []                     # капсулы, до которых эта кость вообще может дотянуться
			for c in caps:
				if _seg_dist(p, c[0], c[1]) < float(c[2]) + L + 0.05:
					near.append(c)
			for it in (10 if not near.is_empty() else 0):
				var push := 0.0
				for c in near:
					for t in [0.25, 0.5, 0.75, 1.0]:
						var point := p.lerp(q, t)
						var radius := float(c[2])
						if c[3] and inset > 0.0:
							var drop := (point - axis).dot(down)
							radius -= inset * (1.0 - smoothstep(0.09, 0.40, drop))
						var need := radius - _seg_dist(point, c[0], c[1])
						if need > 0.0:
							push = maxf(push, need / t)
				if push <= 0.0:
					break
				push = minf(push, L)
				var ho := q - axis
				ho -= up * ho.dot(up)
				ho = ho.normalized() if ho.length() > 0.02 else o
				q += ho * (push + 0.004)
				q = p + (q - p).normalized() * L
			# пол: ткань ложится, а не уходит вниз
			if q.dot(up) < FLOOR_Y:
				var hp := p.dot(up) - FLOOR_Y
				var horiz := q - p
				horiz -= up * horiz.dot(up)
				horiz = horiz.normalized() if horiz.length() > 0.005 else o
				q = p - up * clampf(hp, 0.0, L) + horiz * sqrt(maxf(L * L - clampf(hp, 0.0, L) ** 2, 0.0))
			if prev.size() <= j:
				prev.resize(j + 1)
			prev[j] = xf * q
			_prev[ci] = prev
			pts.append(q)
			p = q
		# повернуть кости по найденным точкам
		for j in bl.size():
			var b: int = bl[j]
			var g := sk.get_bone_global_pose(b)
			_turn(sk, b, g.basis * (_tail[ci][j] as Vector3), (pts[j + 1] as Vector3) - g.origin)
	if clear_hands:
		_separate_hands(sk, inv, axis, up, rot, taper)
		_update_cloth_bounds(sk)
	_snap = false


## Проверяем запястье, ладонь и пальцы по уже рассчитанным складкам.
## Отклоняем плечо вместе с рукавом, сохраняя позу кисти и длину руки.
func _separate_hands(sk: Skeleton3D, inv: Transform3D, axis: Vector3, up: Vector3, rot: Basis, taper: float) -> void:
	var right := rot.x.slide(up).normalized()
	var forward := right.cross(up)
	for side in 2:
		var ids := _arms[side]
		var out := right if side == 0 else -right
		var shoulder := sk.get_bone_global_pose(ids[0]).origin
		var wrist := sk.get_bone_global_pose(ids[1]).origin
		# Поднятые руки (захват, бег, опора на косяк) оставляем под управлением анимации и IK.
		var hanging := smoothstep(0.30, 0.46, (shoulder - wrist).dot(up))
		var angle := 0.0
		if hanging > 0.0:
			for i in range(1, ids.size()):
				var point := sk.get_bone_global_pose(ids[i]).origin
				# На плавном скате юбка расширяется и ниже последней фаланги.
				var r := 0.037 if i <= 2 else 0.019 + 0.5 * taper
				var away := (point - axis).dot(out)
				var drop := (shoulder - point).dot(up)
				if away < 0.055 or drop < 0.24:
					continue
				for ci in _chains.size():
					if (_out[ci] as Vector3).x * (1.0 if side == 0 else -1.0) < 0.1:
						continue
					var row: Array = _prev[ci]
					var a := sk.get_bone_global_pose(_chains[ci][0]).origin
					if (point - a).dot(up) > 0.085:
						continue
					for sample in row:
						var b: Vector3 = inv * sample
						if (point - b).dot(up) >= 0.0:
							var dy := maxf((a - b).dot(up), 0.001)
							var edge := a.lerp(b, clampf((a - point).dot(up) / dy, 0.0, 1.0))
							var dz := absf((edge - point).dot(forward))
							# Кость проходит внутри ткани на 15 мм. Ещё 9 мм на складки и движение.
							var gap := (edge - point).dot(out) + r + 0.024
							angle = maxf(angle, gap / drop * (1.0 - smoothstep(0.045, 0.105, dz)))
							break
						a = b
		angle = minf(angle, 0.215) * hanging
		if not _snap and hanging > 0.0:
			angle = maxf(angle, float(_angles[side]) - _dt * 0.58)
		_angles[side] = angle
		if angle > 0.0001:
			var arm := wrist - shoulder
			_turn(sk, ids[0], arm, arm.rotated(out.cross(up), angle))


## Для поднятой кисти в беге и для волос используем общие опоры на торсе.
## Обновляем после наклонов и IK, пока доступна окончательная поза скелета.
func _update_cloth_bounds(sk: Skeleton3D) -> void:
	var neck := sk.get_bone_global_pose(_neck).origin
	var chest := sk.get_bone_global_pose(_chest).origin
	var waist := sk.get_bone_global_pose(_waist).origin
	var l := sk.get_bone_global_pose(_arms[0][0]).origin
	var r := sk.get_bone_global_pose(_arms[1][0]).origin
	var forward := (l - r).cross(neck - waist).normalized()
	for side in 2:
		var arm := _arms[side]
		var elbow := sk.get_bone_global_pose(_elbows[side]).origin
		var wrist := sk.get_bone_global_pose(arm[1]).origin
		var raised := smoothstep(0.0, 0.11, wrist.y - elbow.y)
		if raised > 0.0:
			var offset := 0.0
			for i in range(1, arm.size()):
				var p := sk.get_bone_global_pose(arm[i]).origin
				var depth := (p - chest).dot(forward)
				var radial := (p - chest).slide(forward).length()
				var weight := smoothstep(0.02, 0.08, depth) * (1.0 - smoothstep(0.09, 0.19, radial))
				offset = maxf(offset, (0.188 - depth) * weight)
			if offset > 0.0:
				_turn(sk, _elbows[side], wrist - elbow, wrist - elbow + forward * minf(offset, 0.08) * raised)
	if hair_material:
		hair_material.set_shader_parameter("collar", neck)
		hair_material.set_shader_parameter("chest", chest)
		hair_material.set_shader_parameter("waist", waist)
		hair_material.set_shader_parameter("shoulder_l", l)
		hair_material.set_shader_parameter("shoulder_r", r)
		hair_material.set_shader_parameter("elbow_l", sk.get_bone_global_pose(_elbows[0]).origin)
		hair_material.set_shader_parameter("elbow_r", sk.get_bone_global_pose(_elbows[1]).origin)
		hair_material.set_shader_parameter("wrist_l", sk.get_bone_global_pose(_arms[0][1]).origin)
		hair_material.set_shader_parameter("wrist_r", sk.get_bone_global_pose(_arms[1][1]).origin)

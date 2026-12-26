extends Node3D
## Оформление не меняет коллизии и точки взаимодействия чердака.
const WOOD = preload("res://textures/pbr/wooden_floor_02_diff_2k.jpg")
const NORM = preload("res://textures/pbr/wooden_floor_02_nor_gl_2k.jpg")
const ARM = preload("res://textures/pbr/wooden_floor_02_arm_2k.jpg")
const RUST = preload("res://textures/pbr/rusty_metal_03_diff_2k.jpg")
var level: Node
var lantern_glass: StandardMaterial3D
var lamp: OmniLight3D
var flame: MeshInstance3D
var elapsed := 0.0
var dark := false
var windows: Array[MeshInstance3D] = []
var fittings := {}
var rivets := StandardMaterial3D.new()
var lamps: Array[OmniLight3D] = []
var lit := false
var flash_fog := 0.0
var iron := StandardMaterial3D.new()
var timber := StandardMaterial3D.new()


func setup(l: Node) -> void:
	level = l
	var room: Node3D = l.get_node("Attic")
	iron.albedo_texture = RUST
	iron.albedo_color = Color("ad9380")
	iron.metallic = 0.58
	iron.roughness = 0.56
	iron.normal_enabled = true
	iron.normal_texture = preload("res://textures/pbr/rusty_metal_03_nor_gl_2k.jpg")
	iron.uv1_triplanar = true
	iron.uv1_scale = Vector3.ONE * 2.2
	rivets = iron.duplicate()
	timber.albedo_texture = WOOD
	timber.normal_enabled = true
	timber.normal_texture = NORM
	timber.normal_scale = 0.74
	timber.albedo_color = Color("ad8868")
	timber.uv1_triplanar = true
	timber.uv1_scale = Vector3(0.21,0.64,0.58)
	timber.roughness = 0.77
	var vertical := timber.duplicate() as StandardMaterial3D
	vertical.uv1_triplanar = false
	vertical.uv1_scale = Vector3(1.55,.11,1)
	var floor_mat := ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/attic_floor.gdshader")
	floor_mat.set_shader_parameter("oak",WOOD)
	floor_mat.set_shader_parameter("relief",NORM)
	floor_mat.set_shader_parameter("arm",ARM)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/attic_window.gdshader")
	glass.set_shader_parameter("grime",preload("res://textures/pbr/rusty_metal_03_arm_2k.jpg"))
	var sheathing := (room.get_node("RoofW").get_active_material(0) as ORMMaterial3D).duplicate() as ORMMaterial3D
	sheathing.albedo_color = Color("b2a499")
	sheathing.uv1_scale = Vector3(.54,.54,.32)
	for m in room.get_children():
		if not m is MeshInstance3D: continue
		var id := String(m.name)
		if id.begins_with("Floor"):
			m.material_override = floor_mat
		elif id.begins_with("Roof") or id.begins_with("Knee"):
			m.material_override = sheathing
		elif id.begins_with("Post"):
			m.material_override = vertical
			_braces(m.position)
		elif id.begins_with("Rafter") or id.begins_with("Collar") or id == "Ridge":
			m.material_override = timber
		elif id.ends_with("Glass"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.material_override = glass
			windows.append(m)
		elif id.begins_with("Gable"):
			m.material_override = iron
	# Здесь свет уже даёт керосиновая лампа.
	room.get_node("Photo/PhotoGlint").light_energy = .047
	# Горизонтальная обвязка на стойках, ниже ската.
	for x in [-1.6,1.6]:
		_bar(self,Vector3(x,2.98,-42.96),Vector3(x,2.98,-29.04),.147,timber)
	for i in 3:
		_lay_book(room.get_node("ABook%d"%i),[Vector3(.63,0,-37.31),Vector3(.96,0,-36.91),Vector3(-1.6,0,-33.4)][i])
	for side in ["N","S"]:
		var moon: SpotLight3D = l.get_node("AMoon"+side)
		moon.light_color = Color("a5c9dc")
		moon.light_volumetric_fog_energy = 1.12 if side == "N" else 1.20
		moon.light_size = .093
		moon.shadow_normal_bias = 1.35
		moon.shadow_bias = .09
		moon.spot_angle = 18.0
		moon.spot_attenuation = .66
		moon.light_specular = .58
		moon.look_at(Vector3(-1.15,0,-36.3) if side == "N" else Vector3(.64,.1,-33.38))
	var fill: OmniLight3D = l.get_node("AtticFill")
	fill.light_energy = 1.02
	fill.light_color = Color("94b4c4")
	fill.light_volumetric_fog_energy = .055
	fill.omni_attenuation = .72
	fill.light_specular = .2
	_bounce(Vector3(-1.09,2.45,-42.43),"96c4dc",1.81,5.3)
	_bounce(Vector3(.82,2.48,-29.42),"a5c2d7",1.38,5.45)
	_bounce(Vector3(3.47,1.78,-37.82),"769bb6",.68,4.3)
	_bounce(Vector3(-3.18,1.72,-34.4),"7998a8",.55,4.4)
	_lantern(Vector3(1.13,0,-33.78))
	_sewing()
	_batch_fittings()
	visible = false
	set_process(false)


# Книги импортированы корешком вниз. Укладываем обложкой вверх
# с учётом собственного поворота и смещения каждой модели.
func _lay_book(book: Node3D, center: Vector3) -> void:
	var bounds := AABB()
	for m in book.find_children("*","MeshInstance3D",true,false):
		var box: AABB = book.global_transform.affine_inverse()*m.global_transform*m.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	if not bounds.has_volume(): return
	match bounds.size.min_axis_index():
		Vector3.AXIS_X: book.rotate_object_local(Vector3.BACK,PI*.5)
		Vector3.AXIS_Z: book.rotate_object_local(Vector3.RIGHT,-PI*.5)
	var bb := book.transform*bounds
	book.position += center - Vector3(bb.get_center().x,bb.position.y-.002,bb.get_center().z)


# Одинаковые скобы, болты и подкосы отрисовываются группами.
func _batch_fittings() -> void:
	for mat in fittings:
		var group := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = fittings[mat][0].mesh
		mm.instance_count = fittings[mat].size()
		for i in mm.instance_count:
			var part: MeshInstance3D = fittings[mat][i]
			mm.set_instance_transform(i,part.transform)
			part.free()
		group.multimesh = mm
		group.material_override = mat
		add_child(group)
	fittings.clear()


# Катушки, оставшиеся после примерки, и оборванная нитка рядом с фотографией.
func _sewing() -> void:
	var thread := StandardMaterial3D.new()
	thread.albedo_color = Color("93332b")
	thread.roughness = .88
	thread.normal_enabled = true
	thread.normal_texture = preload("res://textures/linen_nor.jpg")
	thread.normal_scale = .37
	thread.uv1_scale = Vector3(1,2,1)
	var maple := timber.duplicate() as StandardMaterial3D
	maple.albedo_color = Color("eed4a7")
	var reel := [Vector2(.005,0),Vector2(.024,0),Vector2(.025,.005),Vector2(.012,.006),Vector2(.012,.065),Vector2(.025,.066),Vector2(.024,.071),Vector2(.005,.071),Vector2(.005,0)]
	for pos in [Vector3(.872,.001,-33.46),Vector3(.956,.001,-33.49),Vector3(-1.79,.001,-41.77)]:
		_lathe(pos,reel,maple)
		_lathe(pos,[Vector2(.012,.007),Vector2(.021,.008),Vector2(.022,.062),Vector2(.012,.065)],thread)
	var line := Curve3D.new()
	line.bake_interval = .031
	for pt in [Vector3(.85,.019,-33.46),Vector3(.79,.004,-33.39),Vector3(.76,.004,-33.24),Vector3(.63,.004,-33.12),Vector3(.64,.004,-33.018),Vector3(.79,.004,-33.072),Vector3(.85,.004,-33.18)]:
		line.add_point(pt)
	var prior := line.get_point_position(0)
	for i in range(1,35):
		var next := line.sample_baked(line.get_baked_length()*i/34.,true)
		_bar(self,prior,next,.0027,thread)
		prior = next


func _braces(pos: Vector3) -> void:
	for side in [-1,1]:
		_bar(self,Vector3(pos.x,2.19,pos.z),Vector3(pos.x,2.98,pos.z+side*.85),.115,timber)
	for h in [.17,2.18,2.87]:
		var pt := Vector3(pos.x,h,pos.z)
		_bar(self,pt-Vector3.UP*.046,pt+Vector3.UP*.046,.169,iron)
		_pin(self,pt-Vector3(signf(pos.x)*.085,0,0),.021)


func _bar(parent: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var piece := _piece(parent,box,(a+b)*.5,mat)
	piece.quaternion = Quaternion(Vector3.RIGHT,(b-a).normalized())
	piece.scale = Vector3(a.distance_to(b),width,width)
	if not fittings.has(mat): fittings[mat] = []
	fittings[mat].append(piece)


func _piece(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.position = pos
	m.mesh = mesh
	m.material_override = mat
	parent.add_child(m)
	return m


func _pin(parent: Node3D, pos: Vector3, radius: float) -> void:
	var pin := SphereMesh.new()
	pin.radial_segments = 8
	pin.rings = 4
	pin.radius = radius
	pin.height = 2.0*radius
	var head := _piece(parent,pin,pos,rivets)
	if not fittings.has(rivets): fittings[rivets] = []
	fittings[rivets].append(head)


func _bounce(pos: Vector3, tint: String, energy: float, radius: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = Color(tint)
	o.light_energy = energy
	o.omni_range = radius
	o.omni_attenuation = .84
	o.light_specular = .32
	o.light_volumetric_fog_energy = .1
	add_child(o)
	lamps.append(o)
	return o


func _lathe(at: Vector3, profile: Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(profile.size()-1):
		for i in 24:
			for v in [0,1,2,2,1,3]:
				var r: Vector2 = profile[row+(v>>1)]
				var a: float = TAU*(i+(v&1))/24.
				st.set_uv(Vector2(float(i+(v&1))/24.,r.y*3.))
				st.add_vertex(Vector3(sin(a)*r.x,r.y,cos(a)*r.x))
	st.generate_normals(true)
	st.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _lantern(at: Vector3) -> void:
	var brass := iron.duplicate() as StandardMaterial3D
	brass.cull_mode = BaseMaterial3D.CULL_DISABLED
	brass.albedo_color = Color("ebb990")
	brass.metallic = .42
	_lathe(at,[Vector2(.094,0),Vector2(.098,.009),Vector2(.086,.018),Vector2(.078,.066),Vector2(.05,.081),Vector2(.05,.092),Vector2(.025,.102),Vector2(.008,.11)],brass)
	_lathe(at,[Vector2(.078,.247),Vector2(.078,.255),Vector2(.05,.27),Vector2(.05,.296),Vector2(.056,.3),Vector2(.046,.313),Vector2(.02,.324),Vector2(.001,.324)],brass)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(1,.68,.31,.19)
	glass.emission_enabled = true
	glass.emission = Color("ff7c27")
	glass.emission_energy_multiplier = .28
	lantern_glass = glass
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = .18
	_lathe(at,[Vector2(.043,.084),Vector2(.064,.106),Vector2(.069,.146),Vector2(.052,.248)],glass)
	for s in [-1,1]:
		var a := at+Vector3(s*.077,.043,0)
		for p in [Vector3(s*.098,.072,0),Vector3(s*.098,.246,0),Vector3(s*.072,.28,0),Vector3(s*.04,.28,0)]:
			_bar(self,a,at+p,.012,brass)
			a = at+p
		_bar(self,at+Vector3(s*.071,.097,.037),at+Vector3(-s*.058,.244,.05),.003,brass)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("ffe3ad")
	hot.emission_enabled = true
	hot.emission = Color("ffbd65")
	hot.emission_energy_multiplier = 3.0
	var wick := SphereMesh.new()
	wick.radius = .013
	wick.height = .054
	flame = _piece(self,wick,at+Vector3.UP*.134,hot)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp = _bounce(at+Vector3(-.06,.165,.0),"ff994d",.63,3.25)
	lamp.omni_attenuation = 1.16
	lamp.light_volumetric_fog_energy = .47
	lamp.light_specular = .54


func enter() -> void:
	# Объёмная крышка из мебельного набора монтируется после _ready чердака.
	for part in level.get_node("Attic/Hatch").find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree(): continue
		if part.name == &"Iron":
			part.material_override = iron
		elif part.name == &"Lid":
			var lid := timber.duplicate() as StandardMaterial3D
			lid.uv1_scale = Vector3(.81,.81,.57)
			lid.albedo_color = Color("a08d78")
			part.material_override = lid
	flash_fog = level.player.flash.light_volumetric_fog_energy
	level.player.flash.light_volumetric_fog_energy = .47
	level.grain_mat.set_shader_parameter("loft",1.)
	visible = true
	lit = true
	set_process(true)


func blackout(value: bool) -> void:
	dark = value
	for o in lamps: o.visible = not dark
	for pane in windows: pane.visible = not dark
	level.get_node("Attic/Photo/PhotoGlint").visible = not dark
	flame.visible = not dark
	lantern_glass.emission_enabled = not dark
	for id in ["AMoonN","AMoonS","AtticFill"]:
		level.get_node(id).visible = not dark


func leave() -> void:
	if not lit: return
	blackout(false)
	level.player.flash.light_volumetric_fog_energy = flash_fog
	level.grain_mat.set_shader_parameter("loft",0.)
	visible = false
	lit = false
	set_process(false)


func _process(delta: float) -> void:
	if level.phase != "attic":
		leave()
		return
	elapsed += delta
	var flutter := sin(elapsed*7.4)*.05 + sin(elapsed*14.1)*.035 + sin(elapsed*2.6)*.06
	lamp.light_energy = .63 + flutter
	flame.scale.y = 1.+flutter*1.6


## В осколке нитка с катушки у фотографии продолжается до шва на простыне.
## Вся нить — один меш, без физики и обработки на кадрах.
func shard_thread(layer: int) -> MeshInstance3D:
	var pts := PackedVector3Array([
		Vector3(.57,.012,-33.22),Vector3(.74,.012,-33.33),Vector3(.87,.04,-33.46),
		Vector3(1.04,.011,-33.26),Vector3(1.44,.011,-33.03),Vector3(1.69,.012,-32.69),
		Vector3(1.94,.012,-32.42),Vector3(2.33,.012,-32.02),Vector3(2.86,.012,-31.9),
		Vector3(3.3,.012,-32.01),Vector3(3.55,.012,-32.33),Vector3(3.82,.012,-32.46),
		Vector3(3.935,.022,-32.56),Vector3(3.955,.15,-32.6),Vector3(3.973,.34,-32.61),
		Vector3(3.985,.44,-32.53),Vector3(3.986,.56,-32.68),Vector3(3.984,.59,-32.69),
		Vector3(3.979,.59,-32.52),Vector3(3.971,.44,-32.68)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP
	var ring := 0
	for i in pts.size()-1:
		for j in (13 if i == pts.size()-2 else 12):
			var t := j/12.
			var a := pts[maxi(0,i-1)]
			var b := pts[mini(pts.size()-1,i+2)]
			var p := pts[i].cubic_interpolate(pts[i+1],a,b,t)
			var dir := (pts[i].cubic_interpolate(pts[i+1],a,b,t+.001)-p).normalized()
			var side := dir.cross(up).normalized()
			up = side.cross(dir).normalized()
			for k in 6:
				var angle := TAU*k/6.
				st.add_vertex(p+.008*(up*cos(angle)+side*sin(angle)))
				if ring:
					var x := (ring-1)*6+k
					var y := (ring-1)*6+(k+1)%6
					for index in [x,y,x+6,y,y+6,x+6]:
						st.add_index(index)
			ring += 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color("ef261b")
	var thread := MeshInstance3D.new()
	thread.name = "ShardThread"
	thread.layers = layer
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thread.mesh = st.commit()
	thread.material_override = mat
	add_child(thread)
	return thread

extends RefCounted
## Общая геометрия для трёх кукол. Оригинальные меш, материалы и скелет
## не редактируются. Маска жёстко закреплена на кости головы.
static var _body: ArrayMesh
static var _face: ArrayMesh
const RINGS := 106
const SIDES := 120
const EYES := Vector3(0,1.644,0)


static func fit(sk: Skeleton3D, head: int, number: int) -> void:
	var skin := sk.get_node("Ch36") as MeshInstance3D
	if not _body:
		_body = _torso(skin.mesh)
		_face = _sculpt()
	skin.mesh = _body
	skin.material_override = _glaze(number,false)
	var mount := BoneAttachment3D.new()
	sk.add_child(mount)
	mount.bone_idx = head
	var mask := MeshInstance3D.new()
	mask.name = "Porcelain"
	mask.mesh = _face
	mask.material_override = _glaze(number,true)
	mount.add_child(mask)
	mask.transform = sk.get_bone_global_rest(head).affine_inverse()*Transform3D(Basis.IDENTITY,EYES)


static func _glaze(number: int, mask: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/porcelain.gdshader")
	mat.set_shader_parameter("glaze",preload("res://textures/mannequin_glaze.png"))
	mat.set_shader_parameter("surface_n",preload("res://textures/pbr/rusty_metal_03_nor_gl_2k.jpg"))
	mat.set_shader_parameter("patina",preload("res://textures/pbr/rusty_metal_03_arm_2k.jpg"))
	mat.set_shader_parameter("series",float(number))
	mat.set_shader_parameter("mask",mask)
	return mat


static func _torso(src: Mesh) -> ArrayMesh:
	var arrays := src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var at := PackedVector2Array()
	# Остаток старой головы становится шарниром шеи, заходит внутрь слепка.
	for i in verts.size():
		var v := verts[i]
		at.append(Vector2(absf(v.x),v.y))
		if v.y > 1.515:
			var f := smoothstep(1.515,1.543,v.y)
			v.x = lerpf(v.x,v.x*.59,f)
			v.z = lerpf(v.z,(v.z-.03)*.48-.004,f)
			v.y = 1.515+(v.y-1.515)*.39
			verts[i] = v
	arrays[Mesh.ARRAY_TEX_UV2] = at
	arrays[Mesh.ARRAY_VERTEX] = verts
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result


static func _oval(x: float,y: float,w: float,h: float) -> float:
	return exp(-x*x/(w*w)-y*y/(h*h))


static func _relief(x: float,y: float) -> float:
	var a := absf(x)
	var u := a-32.
	var v := y-1.6*signf(x)-u*.12
	var radius := Vector2(u/19.,v/11.5).length()
	var depth := -18.*_oval(u,v,23.,15.) - 8.*(1.-smoothstep(.58,1.02,radius))
	depth += 2.35*exp(-pow(absf(radius-1.08)*4.,2.))
	depth += 4.7*_oval(u,v-15.,26.,9.) + 5.3*_oval(u-6.,v+21.,18.,12.)
	depth -= 4.7*_oval(a-52.,y+39.,14.,22.)
	depth += 8.*_oval(x,y+11.,8.,21.) + 13.*_oval(x,y+27.,10.,8.)
	depth += 5.5*_oval(a-9.,y+29.,5.,5.) - 4.3*_oval(a-6.,y+32.,3.,2.)
	var line := y+53.-.0018*a*a-x*.032
	depth += 6.*_oval(x,line-3.,22.,4.) + 5.*_oval(x,line+4.,20.,4.3) - 4.*_oval(x,line,32.,2.4)
	depth -= 4.*_oval(a-32.,line,5.,5.)
	return depth


static func _sculpt() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in RINGS+1:
		var v := float(j)/RINGS
		var phi := (v-.5)*PI
		var y := 8.+116.*sin(phi)
		var jaw := smoothstep(-105.,-15.,y)
		var width := (79.+8.*_oval(0.,y+69.,1.,27.))*cos(phi)
		for i in SIDES+1:
			var u := float(i)/SIDES
			var theta := (u-.5)*TAU
			var x := width*sin(theta)
			var z := 10.+25.*(1.-jaw)+(99.+5.*jaw)*cos(phi)*cos(theta)
			if cos(theta) > 0.:
				z += (_relief(x,y)+11.*_oval(x,y+79.,36.,23.)-3.*_oval(x,y-59.,38.,33.))*smoothstep(.0,.61,cos(theta))
			st.set_uv(Vector2(u,1.-v))
			st.add_vertex(Vector3(x,y,z)*.001)
	for j in RINGS:
		for i in SIDES:
			var a := j*(SIDES+1)+i
			var b := a+SIDES+1
			for index in [a,b,a+1,a+1,b,b+1]:
				st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()

extends RefCounted
## Семейные отпечатки прихожей. На стене и при осмотре используется один негатив.
const SHEET := preload("res://textures/foyer_album.png")
enum { BRIDE, STEPAN, VERA, ANYA, TV, HOUSE }
const MATTE := Color("a38c69")
const INLAY := Color("5d351f")
const GOLD := Color("b0824f")

static func crop(id: int, aspect: float) -> Rect2:
	var tile := SHEET.get_size() / Vector2(3,2)
	var center := tile * (Vector2(id%3, floori(id/3.0)) + Vector2.ONE * .5)
	var w := minf(tile.x - 16.,(tile.y - 16.) * aspect)
	var size := Vector2(w,w/aspect)
	if id == HOUSE:
		center.y += tile.y * .05
	return Rect2(center-size*.5,size)


var print_mat := StandardMaterial3D.new()

func _init() -> void:
	print_mat.albedo_texture = SHEET
	print_mat.albedo_color = Color("d3c9ba")
	print_mat.roughness = .57
	print_mat.metallic_specular = .12
	print_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _paper(id: int,w: float,h: float) -> ArrayMesh:
	var area := crop(id,w/h)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		st.set_uv((area.position+uv*area.size)/SHEET.get_size())
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3((uv.x-.5)*w,(.5-uv.y)*h,0))
	for k in [0,1,2,0,2,3]:
		st.add_index(k)
	return st.commit()


## Сечение багета в миллиметрах. Стыки четырёх реек срезаны под 45°.
func _profile(w: float,h: float,k: float) -> ArrayMesh:
	var section := [Vector2(0,0),Vector2(0,6),Vector2(2,9),Vector2(5,10),
		Vector2(8,9),Vector2(10,6),Vector2(14,7),Vector2(19,10),Vector2(24,15),
		Vector2(28,17),Vector2(31,16),Vector2(33,13),Vector2(33,8),
		Vector2(36,8),Vector2(37,6),Vector2(37,-12)]
	var corners := [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index := 0
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side+1)%4]
		var out := (a+b)*.5
		for j in section.size()-1:
			var d: Vector2 = (section[j+1]-section[j]).normalized()
			var normal := Vector3(-out.x*d.y,-out.y*d.y,d.x)
			for point in [section[j],section[j+1]]:
				var half_size: Vector2 = Vector2(w,h)*.5+Vector2.ONE*point.x*k
				for end in [a,b]:
					var xy: Vector2 = end*half_size
					st.set_normal(normal)
					st.set_uv(xy)
					st.add_vertex(Vector3(xy.x,xy.y,point.y*k))
			for n in [0,1,2,1,3,2]:
				st.add_index(index+n)
			index += 4
	st.generate_tangents()
	return st.commit()


func hang(props: Node3D,id: int,p: Vector3,w: float,h: float,k: float) -> void:
	var face := p + Vector3.BACK*.019
	var margin := .014*k
	var iw := w+2*margin
	var ih := h+2*margin
	props._box(p,Vector3(iw+.072*k,ih+.072*k,.035),props.dark)
	props._part(_paper(id,w,h),Transform3D(Basis.IDENTITY,face),print_mat)
	props._rim(face, w-.001,h-.001,margin+.001,.002,MATTE)
	props._rim(face+Vector3.BACK*.0015,w+.007*k,h+.007*k,.0015*k,.001,INLAY)
	props._part(_profile(iw,ih,.001*k),Transform3D(Basis.IDENTITY,face),
			props._mat(props.honey if id in [BRIDE,ANYA,HOUSE] else props.dark))
	props._rim(face+Vector3.BACK*.009*k,iw+.005*k,ih+.005*k,.004*k,.004*k,props.bronze)
	props._rim(face+Vector3.BACK*.008*k,iw+.067*k,ih+.067*k,.002*k,.002*k,INLAY)
	# Штампованные уголки только у двух больших парадных портретов.
	if id in [BRIDE,STEPAN]:
		for sx in [-1,1]:
			for sy in [-1,1]:
				var corner := face+Vector3(sx*(iw*.5+.027*k),sy*(ih*.5+.027*k),.017*k)
				props._box(corner, Vector3(.014,.014,.002)*k,GOLD,PI*.25)
				props._ball(corner+Vector3.BACK*.002*k,Vector3(.003,.003,.002)*k,props.bronze)
				for axis in [Vector3(sx,0,0),Vector3(0,sy,0)]:
					for i in [1,2,3]:
						var r: float = (.004-.00065*i)*k
						props._ball(corner-axis*(.007+.009*i)*k,Vector3(r,r,r*.6),props.bronze)

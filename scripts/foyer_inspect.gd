extends Control
## Предметы на одном столе осмотра. Мир поставлен на паузу, в том числе телефон и передачи.
const F = preload("res://scripts/fonts.gd")
const Album := preload("res://scripts/foyer_album.gd")
const PICS = [Album.SHEET,preload("res://textures/foyer_gram.jpg"),preload("res://textures/foyer_clock.jpg")]
const PAPER := Color("d6c29d")
const INK := Color("39291f")
const CREAM := Color("eadac2")
const GOLD := Color("c09860")
const RED := Color("792f21")
var puzzle: Node
var L: Node
var item := ""
var photo := 0
var back := false
var pick := 0
var h := 12
var m := 0
var message := ""
var solved := false
var turn := 0.0
var hud_was_on := true
var clock_face: SubViewport
var dial_art: Control


func setup(p: Node) -> void:
	puzzle = p
	L = p.L
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	_mount_dial()


# Стрелки на исходной модели запечены в текстуру. Поверх неё рисуем тот же
# циферблат, что и при осмотре. Обновляем текстуру только при смене времени.
func _mount_dial() -> void:
	clock_face = SubViewport.new()
	clock_face.size = Vector2i(384,384)
	clock_face.disable_3d = true
	clock_face.transparent_bg = true
	clock_face.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(clock_face)
	dial_art = Control.new()
	dial_art.size = Vector2(384,384)
	clock_face.add_child(dial_art)
	dial_art.draw.connect(func(): _dial(Vector2(192,192),188,h,m,dial_art))
	var face := MeshInstance3D.new()
	var surface := QuadMesh.new()
	surface.size = Vector2(0.171,0.171)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_texture = clock_face.get_texture()
	enamel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	enamel.roughness = 0.67
	surface.material = enamel
	face.mesh = surface
	face.position = Vector3(0,0.09735,0.068)
	L.get_node("Clock").add_child(face)


func _sound(key: String,db := -13.0,pitch := 1.0) -> void:
	var s: AudioStreamPlayer = L.living_audio.near(key,db,pitch)
	s.process_mode = PROCESS_MODE_ALWAYS


func show_item(kind: String,index := 0) -> void:
	if visible or get_tree().paused:
		return
	hud_was_on = L.hud.visible
	L.hud.visible = false
	item = kind
	photo = index
	solved = false
	back = false
	message = ""
	turn = 0
	get_tree().paused = true
	show()
	_sound("paper0" if item in ["slip","photo"] else "spindle")
	queue_redraw()


func close(journal := false) -> void:
	hide()
	L.hud.visible = hud_was_on
	get_tree().paused = false
	if item=="clock":
		dial_art.queue_redraw()
		clock_face.render_target_update_mode = SubViewport.UPDATE_ONCE
	puzzle.closed(item,photo,solved)
	if journal:
		L.inv._set_open(true)
		L.inv._switch_tab(1)
	item = ""


func _process(delta: float) -> void:
	if visible and turn>0.0:
		turn = maxf(0,turn-delta)
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		press(event.physical_keycode if event.physical_keycode!=0 else event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index==MOUSE_BUTTON_LEFT:
			press(KEY_E)
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			press(KEY_ESCAPE)


func press(key: int) -> void:
	if not visible:
		return
	if key in [KEY_ESCAPE,KEY_BACKSPACE]:
		close()
		return
	var yes := key in [KEY_E,KEY_ENTER,KEY_SPACE]
	var dx := int(key in [KEY_D,KEY_RIGHT])-int(key in [KEY_A,KEY_LEFT])
	var dy := int(key in [KEY_W,KEY_UP])-int(key in [KEY_S,KEY_DOWN])
	match item:
		"photo":
			if key==KEY_TAB and back:
				close(true)
			elif yes and back:
				close()
			elif dx or yes:
				_sound("paper1",-12)
				back = not back
				turn = 0.26
				if back:
					puzzle.remember(photo)
		"records":
			if dx:
				pick = wrapi(pick+dx,0,3)
				message = ""
				_sound("spindle",-14)
			elif yes:
				if puzzle.read[1] and pick==puzzle.symbol:
					solved = true
					puzzle.found_record()
					item = "slip"
					message = ""
					_sound("paper2",-10)
				else:
					message = "FP_WRONG" if puzzle.read[1] else "FP_WAIT"
					_sound("return",-14,0.83)
		"slip":
			if yes:
				close()
		"clock":
			if dx or dy:
				h = wrapi(h+dx,1,13)
				m = wrapi(m+5*dy,0,60)
				message = ""
				_sound("switch",-18,0.83 if dx else 1.13)
			elif yes:
				if puzzle.read[2] and h==puzzle.hour and m==puzzle.minute:
					solved = true
					close()
				else:
					message = "FP_MISS" if puzzle.read[2] else "FP_NO_TIME"
					_sound("latch",-14,0.71)
	queue_redraw()


func _text(line: String,y: float,sz: int,col: Color,font: Font=F.UI,x := 0.0) -> void:
	var width := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	draw_string(font,Vector2(x-width*0.5,y),line,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)


func _lines(text: String,y: float,sz: int,gap: float) -> void:
	for line in text.split("\n"):
		_text(line,y,sz,INK,F.HAND)
		y += gap


func _paper(w: float,hgt: float) -> void:
	var r := Rect2(-w/2,-hgt/2,w,hgt)
	draw_rect(Rect2(r.position+Vector2(6,10),r.size).grow(5),Color(0,0,0,.52))
	draw_rect(r,PAPER)
	draw_rect(r.grow(-5),Color("ad966f"),false,1.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1976
	for i in 510:
		draw_circle(Vector2(rng.randf_range(-w/2,w/2),rng.randf_range(-hgt/2,hgt/2)),rng.randf_range(.3,1.6),Color(.17,.09,.035,.10))


func _mark(c: Vector2,r: float,id: int,col: Color) -> void:
	if id==0:
		draw_arc(c,r*.54,0,TAU,44,col,2,true)
		for j in 12:
			var a := Vector2.from_angle(j*TAU/12.0)
			draw_line(c+r*.71*a,c+r*a,col,2,true)
	elif id==1:
		var points := PackedVector2Array()
		for j in 35:
			points.append(c+r*Vector2.from_angle(PI*.36+PI*1.28*j/34))
		var bottom := points[-1]
		var top := points[0]
		for j in range(1,29):
			var t := j/29.0
			points.append(bottom.bezier_interpolate(c+Vector2(-0.61,-0.53)*r,c+Vector2(-0.61,0.53)*r,top,t))
		draw_colored_polygon(points,col)
	else:
		var points := PackedVector2Array()
		for j in 10:
			points.append(c+Vector2.from_angle(j*PI/5-PI/2)*r*(1.0 if j%2==0 else .41))
		draw_colored_polygon(points,col)


func _dial(c: Vector2,r: float,hour: int,minute: int,canvas: Control = self) -> void:
	canvas.draw_circle(c,r,INK)
	canvas.draw_circle(c,r*.954,GOLD)
	canvas.draw_circle(c,r*.915,Color("e7d5ae"))
	canvas.draw_arc(c,r*.865,0,TAU,96,INK,1.3,true)
	for i in 60:
		var a := Vector2.from_angle(i*TAU/60-PI*.5)
		canvas.draw_line(c+a*.85*r,c+a*r*(.78 if i%5==0 else .818),INK,2.3 if i%5==0 else 1.,true)
		if i%5==0 and r>100:
			var p := c+a*r*.674
			canvas.draw_string(F.UI,p+Vector2(-20,9),str(int(i/5.0) if i else 12),HORIZONTAL_ALIGNMENT_CENTER,40,26,INK)
	for k in 2:
		var angle := (hour+minute/60.)*TAU/12 if k==0 else minute*TAU/60
		var a := Vector2.from_angle(angle-PI*.5)
		canvas.draw_line(c-a*r*.11,c+a*r*(.49 if k==0 else .76),INK,maxf(2.,r*(.042 if k==0 else .024)),true)
	canvas.draw_circle(c,r*.051,RED)


func _record(c: Vector2,r: float,i: int) -> void:
	draw_circle(c,r,Color("0d0d0f"))
	for j in 33:
		var radius := r*(.39+.018*j)
		draw_arc(c,radius,0,TAU,112,Color("282527"),1,true)
		for offset in [0.,PI]:
			draw_arc(c,radius,offset+.77,offset+.95,12,Color("484342"),1,true)
	draw_circle(c,.355*r,[Color("914133"),Color("365157"),Color("635235")][i])
	draw_arc(c,.316*r,0,TAU,60,PAPER,1.2,true)
	_mark(c,r*.195,i,CREAM)


func _print() -> void:
	if back==(turn<=.13):
		_paper(672,398)
		_text(str(1975+photo),-117,46,RED,F.HAND)
		draw_line(Vector2(-209,-89),Vector2(209,-89),Color("aa8e62"),1)
		_lines(tr("FP_%d"%photo)%L.CHANNEL_CODE[photo],-28,29,41)
		_text(tr("FP_SAVED")+"   ·   %d / 3"%puzzle.read.count(true),167,17,RED,F.UI_ITALIC)
	elif photo==0:
		_paper(342,454)
		draw_texture_rect_region(PICS[0],Rect2(-150,-202,300,400),Album.crop(Album.TV,.75))
	else:
		_paper(684,420)
		draw_texture_rect(PICS[photo],Rect2(-320,-186,640,360),false,Color("f4d3aa"))
		if photo==1:
			draw_rect(Rect2(-284,14,132,131),Color("423220"))
			draw_rect(Rect2(-278,20,120,119),PAPER)
			draw_arc(Vector2(-218,79),46,0,TAU,72,RED,2,true)
			_mark(Vector2(-218,79),30,puzzle.symbol,RED)
		else:
			_dial(Vector2(6,-37),19,puzzle.hour,puzzle.minute)
			_text("%02d : %02d"%[puzzle.hour,puzzle.minute],201,24,RED,F.MONO,228)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.015,.012,.011,.9))
	var center := size*.5
	draw_set_transform(center)
	var footer := "FP_CLOSE"
	match item:
		"photo":
			footer = "FP_BACK" if back else "FP_FRONT"
			_text(tr("FP_PRINT").to_upper(),-266,22,GOLD,F.ENGRAVE)
			var scale_x := maxf(.018,absf(cos(turn*PI/.26)))
			draw_set_transform(center,-.027,Vector2(scale_x,1))
			_print()
		"records":
			_text(tr("FP_RECORDS"),-256,39,CREAM,F.ENGRAVE)
			footer = "FP_CHOOSE"
			for i in 3:
				var c := Vector2((i-1)*306,0 if i==pick else 14)
				var tile := Rect2(c-Vector2(144,164),Vector2(288,332))
				draw_rect(tile,Color("30261e") if i==pick else Color("191816"))
				draw_rect(tile,GOLD if i==pick else Color("504739"),false,2)
				_record(c-Vector2(0,15),126 if i==pick else 111,i)
				_text(tr("FP_MARK%d"%i),c.y+144,22,CREAM if i==pick else GOLD,F.UI_ITALIC,c.x)
		"slip":
			_text(tr("FP_ORDER"),-250,36,CREAM,F.ENGRAVE)
			draw_set_transform(center,.021)
			_paper(762,374)
			_lines(tr("FP_SLIP"),-105,27,41)
		"clock":
			_text(tr("FP_TIME"),-249,36,CREAM,F.ENGRAVE)
			footer = "FP_HANDS"
			_dial(Vector2(0,-28),180,h,m)
			_text("%02d : %02d"%[h,m],203,32,GOLD,F.MONO)
			if message=="":
				_text(tr("FP_FIND"),251,21,CREAM,F.UI_ITALIC)
	draw_set_transform(center)
	if message!="":
		_text(tr(message),251,21,Color("eba17d"),F.UI_ITALIC)
	_text(tr(footer),309,21,CREAM)

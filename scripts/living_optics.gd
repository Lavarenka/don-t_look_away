extends RefCounted
## Однократная генерация масок для существующих прожекторов зала.
const SIZE := 128


static func reflector() -> Texture2D:
	var im := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / (SIZE * 0.5) - Vector2.ONE
			var a := p.angle()
			var r := (p + Vector2(0.025, -0.035)).length() + 0.012 * sin(5.0 * a)
			var core := 1.0 - smoothstep(0.16, 0.67, r)
			var ring := 1.0 - smoothstep(0.0, 0.065, absf(r - 0.69))
			var v := (0.81 + 0.19 * core + 0.09 * ring) * (1.0 - smoothstep(0.78, 1.0, r))
			v *= 1.0 - 0.025 * (sin(9.0 * a) + 1.0) * smoothstep(0.17, 0.82, r)
			# Рассеянные пятна на стекле и слабая дуга отражателя.
			var smear := (p - Vector2(-0.28, 0.34)) * Vector2(2.1, 0.83)
			var dull := 1.0 - smoothstep(0.0, 0.24, smear.length())
			var arc := exp(-pow((r - 0.52 + 0.04 * sin(a)) * 19.0, 2.0))
			v *= 0.93 + 0.07 * core - 0.14 * dull + 0.064 * arc * maxf(0.0, cos(a + 0.74))
			im.set_pixel(x, y, Color(v, v, v * (0.96 + 0.04 * core)))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


static func twigs() -> Texture2D:
	var im := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	im.fill(Color.WHITE)
	# Размытые тени за окном, одна и та же маска на обоих окнах.
	for line in [
		[Vector2(-4, 108), Vector2(35, 83), Vector2(58, 58), Vector2(66, 31), Vector2(88, -4)],
		[Vector2(35, 83), Vector2(42, 57), Vector2(35, 26), Vector2(23, 16)],
		[Vector2(58, 58), Vector2(80, 48), Vector2(104, 44), Vector2(129, 27)],
		[Vector2(65, 34), Vector2(54, 12), Vector2(56, -3)],
		[Vector2(42, 57), Vector2(20, 47), Vector2(10, 28)],
		[Vector2(80, 48), Vector2(91, 34), Vector2(94, 19)],
		[Vector2(132, 56), Vector2(96, 76), Vector2(68, 83), Vector2(39, 109)],
		[Vector2(96, 76), Vector2(86, 92), Vector2(83, 114)],
		[Vector2(68, 83), Vector2(69, 69), Vector2(83, 58)]
	]:
		for i in range(1, line.size()):
			_stroke(im, line[i - 1], line[i], 0.65 + 0.78 * (line.size() - i - 1))
	# Полутень переплёта. На краях остаётся рассеянный свет неба.
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x, y) / SIZE - Vector2(0.5, 0.5)
			var frame := minf(absf(p.x + 0.05), absf(p.y - 0.085))
			var edge := maxf(absf(p.x) * 1.32, absf(p.y))
			var mask := (0.23 + 0.77 * smoothstep(0.009, 0.05, frame)) * (1.0 - 0.89 * smoothstep(0.32, 0.44, edge))
			im.set_pixel(x, y, im.get_pixel(x, y) * mask)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


static func _stroke(im: Image, a: Vector2, b: Vector2, radius: float) -> void:
	var low := (a.min(b) - Vector2.ONE * 8.0).max(Vector2.ZERO)
	var high := (a.max(b) + Vector2.ONE * 8.0).min(Vector2.ONE * SIZE)
	for y in range(int(low.y), int(high.y)):
		for x in range(int(low.x), int(high.x)):
			var p := Vector2(x, y)
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
			var v := minf(im.get_pixel(x, y).r, 0.49 + 0.51 * smoothstep(0.0, radius + 3.2, d))
			im.set_pixel(x, y, Color(v, v, v))

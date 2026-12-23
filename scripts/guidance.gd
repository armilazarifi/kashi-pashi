extends Node2D

# Sibling of the board, below the drag sprite. Only destination IDs
# participate, even when the player uses an equivalent tray piece.
var data: Dictionary
var active: Array = []
var paired := false
var animation: Tween
var elapsed := 0.0
var pinned := false

func setup(surface: Sprite2D, state: Dictionary) -> void:
	transform = surface.transform
	data = state


func cancel() -> void:
	if animation:
		animation.kill()
	animation = null
	active = []
	elapsed = 0.0
	pinned = false
	modulate.a = 1.0
	queue_redraw()

func placed(id: String) -> void:
	if pinned:
		return
	for pair in data.lesson.pairs:
		if id in pair and (data.shown.has(pair[0]) or data.requested.has(pair[0])) and complete(pair):
			play(pair, true)
			return
	if animation or data.occupied.size() < data.next_lesson:
		return
	var count: int = data.shown.size()
	if count >= 3:
		return
	for pair in data.lesson.pairs:
		if not data.shown.has(pair[0]) and not data.requested.has(pair[0]) and available(pair):
			data.shown[pair[0]] = true
			# Increasing separation, including across visits.
			data.next_lesson = data.occupied.size() + 3 + 2 * count
			play(pair, false)
			return

func available(pair: Array) -> bool:
	return data.occupied.has(pair[0]) != data.occupied.has(pair[1])

func complete(pair: Array) -> bool:
	return data.occupied.has(pair[0]) and data.occupied.has(pair[1])

func manual() -> void:
	cancel()
	var pairs: Array = data.lesson.pairs
	for offset in pairs.size():
		var index: int = (data.manual_index + offset) % pairs.size()
		var pair: Array = pairs[index]
		if available(pair):
			data.manual_index = index + 1
			# Remember manual examples for joint feedback, without
			# consuming the automatic allowance.
			data.requested[pair[0]] = true
			play(pair, false)
			return
	for pair in data.lesson.pairs:
		if complete(pair):
			play(pair, true)
			return
	if not pairs.is_empty():
		play(pairs[0],false)

func play(pair: Array, together: bool, hold := false) -> void:
	cancel()
	active = pair if data.occupied.has(pair[0]) else [pair[1],pair[0]]
	paired = together
	pinned = hold
	animation = create_tween()
	animation.tween_method(update_light,0.0,1.0,4.6 if data.lesson.has("axis_x") else 5.6)
	if not hold:
		animation.tween_callback(cancel)

func release() -> void:
	if animation:
		animation.kill()
	animation = create_tween()
	animation.tween_property(self,"modulate:a",0.0,0.46)
	animation.tween_callback(cancel)

func update_light(t: float) -> void:
	elapsed = t
	queue_redraw()

func _draw() -> void:
	if active.is_empty():
		return
	var strength := smoothstep(0,0.10,elapsed)
	if not pinned:
		strength *= 1.0-smoothstep(0.85,1.0,elapsed)
	if data.lesson.has("motifs"):
		draw_motifs(strength)
		return
	var x: float = data.lesson.axis_x
	for width in range(1,15):
		draw_rect(Rect2(x-width,9,width*2,data.size.y-18),Color(0.96,0.85,0.55,0.068*strength))
	dash(Vector2(x,10),Vector2(x,data.size.y-10),strength)
	for id in active:
		var points: PackedVector2Array = data.rows[id].outline
		wash(points,strength)
		for i in points.size():
			dash(points[i-1],points[i],strength)

func dash(a: Vector2,b: Vector2, amount: float) -> void:
	draw_dashed_line(a,b,Color(Color("#fff6ce"),amount),5.5,10)
	draw_dashed_line(a,b,Color(Color("#28666a"),amount),3.1,10)

func wash(points: PackedVector2Array, amount: float) -> void:
	if amount <= 0:
		return
	draw_colored_polygon(points,Color(1.0,0.84,0.45,0.53*amount))
	var loop := points.duplicate()
	loop.append(points[0])
	for width in [13,8,4]:
		draw_polyline(loop,Color(1,0.94,0.68,0.14*amount),width,true)

func fixed_shape(vertices: Array, index: int, amount: float) -> void:
	var outline := PackedVector2Array()
	for v in vertices:
		outline.append(Vector2(v[0]+304*index,v[1]))
	wash(outline,amount)

func draw_motifs(strength: float) -> void:
	var levels := [0.0,0.0,0.0,0.0,0.0]
	for i in 3:
		var phase := elapsed - i*0.225
		var light := smoothstep(0,0.075,phase)*(1.0-smoothstep(0.20,0.30,phase))
		levels[i+1] = strength*maxf(light,smoothstep(0.65,0.76,elapsed))
		for id in data.lesson.motifs[i]:
			wash(data.rows[id].outline,levels[i+1])
		for j in data.lesson.surround.size():
			if i == 0 and j == 5:
				wash(data.rows["22"].outline,levels[i+1])
			elif i == 2 and j == 0:
				wash(data.rows["23"].outline,levels[i+1])
			else:
				fixed_shape(data.lesson.surround[j],i,levels[i+1])
	# Each fixed green lozenge belongs to both neighbours. Draw it once.
	for i in 4:
		for shape in data.lesson.green:
			fixed_shape(shape,i,maxf(levels[i],levels[i+1]))

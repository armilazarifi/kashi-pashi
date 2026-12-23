extends "res://scripts/ui_base.gd"

signal leave
var TRAY_AREA: Rect2
const CELL_GAP := 6.0
const CELL_PADDING := 5.0
const MIN_HIT_WIDTH := 94.0
var tray_scale: float
var page_size: int
const LAMP = preload("res://assets/images/chandelier.png")
const DialogCard = preload("res://scripts/dialog_card.gd")
var presentation
var entry_delay := 1.0
var discovery_delay := 0.0
var reward_delay := 0.0
var frame: Panel
var lamp_group := Node2D.new()
var lamp_art: Sprite2D
const TITLES := {"square":"راز تقارن","band":"شکوه تکرار"}
const INTRO := {"square":"تا حالا به نقش‌های کاشی دقت کردی؟ بعضی نقش‌ها مثل تصویر توی آینه‌ان!","band":"فکر می‌کنی با تکرار یک نقش کوچیک، می‌شه یک طرح بزرگ و زیبا ساخت؟"}
const HINT := {"square":"به دو طرف نقش نگاه کن. می‌تونی قطعه‌های شبیه به هم رو پیدا کنی؟","band":"به شکل‌ها و رنگ‌ها دقت کن. کدوم نقش دوباره تکرار شده؟"}
const FINISH := {"square":"آفرین! تو راز تقارن رو کشف کردی. تقارن یعنی دو طرف یک نقش مثل تصویر هم در آینه باشن.","band":"آفرین! حالا می‌دونی چطور با تکرار منظم یک نقش، می‌شه طرحی بزرگ‌تر ساخت."}
var session
var key: String
var data: Dictionary
var board: Sprite2D
var cells := {}
var tray: Node2D
var guidance_text := ""
var lesson := preload("res://scripts/guidance.gd").new()
var lamp_button: Button
var modal: ColorRect
var ghost: Sprite2D
var held := ""
var pointer := -2
var closing := false
var finished := false
var locked := true
var header_back: TextureButton

var shadow: Sprite2D
var motion: Tween
var settling := false
var moving_id := ""
var destination := ""
var grip := Vector2.ZERO
var cursor := Vector2.ZERO

var track: Panel
var fill: Panel
var dots: Array[Panel] = []
var next_button: TextureButton
var previous_button: TextureButton
var reward: Sprite2D
var overlay_busy := false

var board_box: Rect2
var nav_y: float
var restart_box: Rect2

var tray_box: Rect2
var pattern_button: Button

func _ready() -> void:
	get_viewport().size_changed.connect(cancel_drag)
	data = session.boards[key]
	var square := key == "square"
	board_box = Rect2(67,154,586,583) if square else Rect2(36,267,648,248)
	tray_box = Rect2(36,787 if square else 664,648,141)
	TRAY_AREA = tray_box.grow_individual(-14,-9,-14,-9)
	nav_y = 969 if square else 850
	restart_box = Rect2(263,1192,194,51)
	backdrop(FLORAL,0.86)
	corners(50,50,16)
	header_back = navigation(Vector2(671,98),49,"بازگشت",go_back)
	caption(TITLES[key],360,87,339,40)
	var pattern_box := Rect2(25,76,157,49)
	slab(pattern_box,Color("#296c6a"),10)
	caption("نمایش الگو",95,100,119,19).add_theme_color_override("font_color",PAPER)
	pattern_button = hotspot(pattern_box,zoom)
	pattern_button.draw.connect(draw_eye)
	frame = slab(board_box,Color("#ebd8ad"),3,Color.TRANSPARENT,4)
	board = picture(art(key, "board"),board_box)
	configure_tray()
	for id in data.occupied:
		mount_target(board, data.rows[id])
	var bar := Rect2(100,756 if square else 573,521,10)
	track = slab(bar, Color("#d6c6a1"),5)
	fill = slab(bar,Color("#418881"),5)
	add_child(lesson)
	lesson.setup(board,data)
	setup_lamp()
	var reset_button := hotspot(restart_box,request_restart)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var style := reset_button.get_theme_stylebox(state) as StyleBoxFlat
		style.bg_color = Color("#28666a")
		if state == "hover":
			style.bg_color = Color("#317578")
		elif state.begins_with("pressed") or state == "hover_pressed":
			style.bg_color = Color("#205458")
		style.set_corner_radius_all(10)
		style.set_border_width_all(1)
		style.border_color = Color("#bfa776")
	reset_button.draw.connect(draw_restart.bind(reset_button))
	caption("شروع دوباره",restart_box.get_center().x-14,restart_box.get_center().y,145,21).add_theme_color_override("font_color",PAPER)
	refresh()

func setup_lamp() -> void:
	add_child(lamp_group)
	var area := Rect2(301,1011,118,151)
	var halo := radiance(Rect2(248,975,224,224),Color("#ffbd36"))
	halo.reparent(lamp_group,false)
	halo.modulate.a = 0.22
	var breath := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	breath.tween_property(halo,"modulate:a",0.98,1.75)
	breath.tween_property(halo,"modulate:a",0.22,1.75)
	lamp_art = picture(LAMP,area)
	lamp_art.reparent(lamp_group,false)
	lamp_button = hotspot(area.grow(6),request_lesson)
	lamp_button.reparent(lamp_group,false)
	lamp_button.mouse_entered.connect(func(): lamp_group.modulate = Color(1.16,1.12,1.03))
	lamp_button.mouse_exited.connect(func(): lamp_group.modulate = Color.WHITE)
	lamp_button.button_down.connect(func(): lamp_art.modulate = Color(1.4,1.32,1.15))
	lamp_button.button_up.connect(func(): lamp_art.modulate = Color.WHITE)
	for state in ["normal","hover","pressed","hover_pressed"]:
		lamp_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())

func request_lesson() -> void:
	if not locked and not closing and not settling and held == "" and modal == null:
		if presentation or data.reward_pending:
			return
		lesson.manual()
		show_card(0)

func draw_eye() -> void:
	var c := Vector2(133,25)
	pattern_button.draw_arc(c,10,0.42,PI-0.42,20,PAPER,2,true)
	pattern_button.draw_arc(c,10,PI+0.42,TAU-0.42,20,PAPER,2,true)
	pattern_button.draw_circle(c,3.6,PAPER)

func draw_restart(b: Button) -> void:
	b.draw_arc(Vector2(166,25),9,0.4,5.4,30,PAPER,1.8,true)
	b.draw_colored_polygon(PackedVector2Array([Vector2(166,20),Vector2(177,21),Vector2(172,11)]),PAPER)

func _process(delta: float) -> void:
	if locked or closing or presentation:
		return
	entry_delay -= delta
	discovery_delay -= delta
	reward_delay -= delta
	if modal or held != "" or settling:
		return
	if not data.introduced and (not finished or data.reward_pending):
		if entry_delay <= 0:
			show_card(2 if key=="square" else 4)
	elif not data.discovery.is_empty() and not data.discovered:
		if discovery_delay <= 0:
			lesson.play(data.discovery,true,true)
			show_card(3 if key=="square" else 5)
	elif data.reward_pending and reward_delay <= 0:
		lesson.cancel()
		show_card(7)

func show_card(id: int) -> void:
	presentation = DialogCard.new()
	add_child(presentation)
	presentation.present(id,guidance_text,finished and key=="square",finished and key=="band")
	if id in [3,5]:
		presentation.dismissing.connect(lesson.release)
	if id == 7:
		reward = presentation.stone
	await presentation.dismissed
	if id in [2,4]:
		data.introduced = true
	elif id in [3,5]:
		data.discovered = true
		reward_delay = 0.65
	elif id == 7:
		reward = null
		data.reward_pending = false
	presentation = null

func arrange(done: bool) -> void:
	var shift := (111 if key=="square" else 152) if done else 0
	frame.position.y = board_box.position.y + shift
	board.position = fit(data.size,board_box).position + Vector2(0,shift)
	lesson.transform = board.transform
	track.position.y = (756 if key=="square" else 573) + shift
	fill.position.y = track.position.y
	lamp_group.position.y = -52 if done else 0

# Compute once in logical coordinates. Window scaling applies equally
# to the board and tray, and never changes the source-space layout.
func configure_tray() -> void:
	var largest := Vector2.ZERO
	var widths: Array[float] = []
	for tile in data.rows.values():
		var extent: Vector2 = tile.texture.get_size().max(tile.box.size)
		largest = largest.max(extent)
		widths.append(extent.x)
	var usable := TRAY_AREA.size - Vector2.ONE * (2.0 * CELL_PADDING)
	tray_scale = minf(board.scale.x * 1.18, minf(usable.x / largest.x, usable.y / largest.y))
	# Even the widest possible combination must fit after any placements.
	widths.sort()
	widths.reverse()
	var used := 0.0
	page_size = 0
	for width in widths:
		used += slot_width(width) + (CELL_GAP if page_size else 0.0)
		if used > TRAY_AREA.size.x + 0.001:
			break
		page_size += 1
	page_size = maxi(1, page_size)

func slot_width(width: float) -> float:
	return maxf(MIN_HIT_WIDTH, ceilf(width * tray_scale) + 2.0 * CELL_PADDING)

func tray_piece(texture: Texture2D, box: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.scale = Vector2.ONE * tray_scale
	sprite.position = box.get_center() - texture.get_size() * tray_scale / 2.0
	tray.add_child(sprite)
	return sprite

func refresh() -> void:
	if tray != null:
		remove_child(tray)
		tray.queue_free()
		tray = null
	cells.clear()
	dots.clear()
	var bar_width: float = track.size.x * data.occupied.size() / float(data.rows.size())
	fill.size.x = bar_width
	fill.position.x = track.position.x + track.size.x - bar_width
	fill.visible = bar_width > 0
	var just_finished := not finished and destination != ""
	finished = data.remaining.is_empty()
	guidance_text = FINISH[key] if finished else INTRO[key] if data.occupied.is_empty() else HINT[key]
	if finished:
		lesson.cancel()
		board.texture = art(key,"complete")
		for child in board.get_children():
			child.hide()
		arrange(true)
		if just_finished:
			data.reward_pending = true
			reward_delay = 0.95
		return
	arrange(false)
	tray = Node2D.new()
	add_child(tray)
	slab(tray_box,Color("#efdfb8"),28,Color("#bca57c"),6).reparent(tray,false)
	slab(tray_box.grow(-9),Color("#e7d4ac"),20,Color("#f9eacd")).reparent(tray,false)
	var pages := ceili(float(data.remaining.size()) / page_size)
	data.page = clampi(data.page, 0, pages - 1)
	var first: int = data.page * page_size
	var amount := mini(page_size, data.remaining.size() - first)
	var widths: Array[float] = []
	var span := CELL_GAP * (amount - 1)
	for i in range(amount):
		var tile: Dictionary = data.rows[data.remaining[first + i]]
		var width := slot_width(maxf(tile.texture.get_width(),tile.box.size.x))
		widths.append(width)
		span += width
	var right := TRAY_AREA.get_center().x + span / 2.0
	for i in range(amount):
		var id: String = data.remaining[first + i]
		var box := Rect2(right - widths[i], TRAY_AREA.position.y, widths[i], TRAY_AREA.size.y)
		right = box.position.x - CELL_GAP
		var sprite := tray_piece(data.rows[id].texture, box)
		cells[id] = {"box": box, "sprite": sprite}
	next_button = arrow(true, Vector2(265,nav_y),58,turn.bind(1))
	previous_button = arrow(false,Vector2(454,nav_y),58,turn.bind(-1))
	next_button.disabled = data.page + 1 >= pages
	previous_button.disabled = data.page == 0
	next_button.reparent(tray,false)
	previous_button.reparent(tray,false)
	for i in pages:
		var x := 360.0 + (pages-1)*9.5-i*19.0
		var dot := slab(Rect2(x-4.5,nav_y-4.5,9,9),Color("#226d6a") if i == data.page else Color("#bcaa7b"),5)
		dots.append(dot)
		dot.reparent(tray,false)

func turn(delta: int) -> void:
	if presentation or modal != null or locked or closing or settling or finished or held != "":
		return
	cancel_drag()
	data.page += delta
	refresh()

func request_restart() -> void:
	if locked or closing or modal != null or presentation or data.reward_pending:
		return
	cancel_drag()
	if data.occupied.is_empty():
		restart_current()
		return
	lesson.cancel()
	modal = ColorRect.new()
	modal.color = Color("#f8ecd0fc")
	modal.size = Vector2(720,1280)
	add_child(modal)
	words("پیشرفت این نقش پاک می‌شود. دوباره شروع می‌کنید؟", Rect2(65,455,590,160),26).reparent(modal,false)
	action("انصراف",Rect2(120,672,210,78),close_zoom).reparent(modal,false)
	action("شروع دوباره",Rect2(390,672,210,78),restart_current).reparent(modal,false)

func restart_current() -> void:
	if closing or locked or presentation:
		return
	if modal != null:
		close_zoom()
	entry_delay = 1.0
	for tile in board.get_children():
		board.remove_child(tile)
		tile.queue_free()
	lesson.cancel()
	session.reset_puzzle(key)
	board.texture = art(key, "board")
	refresh()

func zoom() -> void:
	if presentation or data.reward_pending or locked or settling or held != "" or closing or modal != null or overlay_busy:
		return
	lesson.cancel()
	modal = ColorRect.new()
	modal.color = Color("#f8ecd0fc")
	modal.size = Vector2(720,1280)
	add_child(modal)
	words("نقش مرجع", Rect2(0, 136, 720, 87), 36).reparent(modal, false)
	picture(art(key, "complete"), Rect2(8, 246, 704, 740)).reparent(modal, false)
	action("بستن", Rect2(246, 1040, 228, 85), close_zoom).reparent(modal, false)
	modal.set_meta("reference",true)
	modal.pivot_offset = Vector2(360,640)
	modal.scale = Vector2.ONE * 0.985
	modal.modulate.a = 0
	overlay_busy = true
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(modal,"modulate:a",1.0,0.22)
	t.tween_property(modal,"scale",Vector2.ONE,0.22)
	await t.finished
	overlay_busy = false

func close_zoom() -> void:
	if overlay_busy or modal == null:
		return
	if modal.has_meta("reference"):
		overlay_busy = true
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(modal,"modulate:a",0.0,0.2)
		t.tween_property(modal,"scale",Vector2.ONE*0.985,0.2)
		await t.finished
		overlay_busy = false
	modal.hide()
	modal.queue_free()
	modal = null

func go_back() -> void:
	if locked or closing or modal != null or presentation or data.reward_pending:
		return
	closing = true
	cancel_drag()
	lesson.cancel()
	leave.emit()

func cancel_drag() -> void:
	if motion != null:
		motion.kill()
		motion = null
	if ghost != null:
		ghost.hide()
		ghost.queue_free()
		ghost = null
		shadow = null
	if cells.has(moving_id):
		cells[moving_id].sprite.show()
	moving_id = ""
	held = ""
	pointer = -2
	settling = false
	# A committed transaction survives focus loss, resize and navigation.
	if destination != "":
		mount_target(board, data.rows[destination])
		refresh()
		if not finished and not closing:
			lesson.placed(destination)
		destination = ""

func resize_held(value: Vector2) -> void:
	ghost.scale = value
	shadow.position = Vector2(1.5, 4.0) / value
	ghost.position = cursor - grip * value

func begin_drag(pos: Vector2, index: int) -> void:
	for id in cells:
		if cells[id].box.has_point(pos):
			pointer = index
			held = id
			moving_id = id
			var original: Sprite2D = cells[id].sprite
			original.hide()
			ghost = Sprite2D.new()
			ghost.texture = original.texture
			# A shared silhouette signals lift even when the board tile grows.
			shadow = Sprite2D.new()
			shadow.texture = ghost.texture
			shadow.show_behind_parent = true
			shadow.modulate = Color(0.10, 0.15, 0.14, 0)
			ghost.add_child(shadow)
			cursor = pos
			grip = (pos - original.position) / original.scale - original.texture.get_size() / 2.0
			resize_held(original.scale)
			add_child(ghost)
			motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			motion.tween_method(resize_held, original.scale, original.scale * 1.045, 0.045)
			motion.parallel().tween_property(shadow, "modulate:a", 0.23, 0.045)
			motion.parallel().tween_property(ghost, "modulate:a", 0.95, 0.045)
			motion.tween_method(resize_held, original.scale * 1.045, board.scale, 0.095)
			return

func drop(pos: Vector2) -> void:
	motion.kill()
	ghost.position = pos - grip * ghost.scale
	var center := board.transform.affine_inverse() * (pos - grip * board.scale)
	var original: Sprite2D = cells[held].sprite
	var end := original.position + original.texture.get_size() * original.scale / 2.0
	var final_scale := original.scale
	var duration := 0.21
	if session.place(key, held, center):
		destination = data.occupied.find_key(held)
		if data.discovery.is_empty():
			for pair in data.lesson.pairs:
				if destination in pair and lesson.complete(pair):
					data.discovery = pair
					discovery_delay = 1.0
					break
		var target: Dictionary = data.rows[destination]
		end = board.transform * target.box.get_center()
		final_scale = board.scale
		duration = 0.15
	held = ""
	pointer = -2
	settling = true
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(shadow, "modulate:a", 0.0, duration)
	motion.tween_property(ghost, "position", end, duration)
	motion.tween_property(ghost, "scale", final_scale, duration)
	motion.tween_property(ghost, "modulate:a", 1.0, duration)
	motion.finished.connect(cancel_drag)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_PAUSED]:
		cancel_drag()

func _input(event: InputEvent) -> void:
	if locked or closing or settling or overlay_busy:
		get_viewport().set_input_as_handled()
		return
	if presentation:
		if event.is_action_pressed("ui_cancel"):
			if presentation.event_id == 0:
				presentation.dismiss()
			get_viewport().set_input_as_handled()
		return
	if data.reward_pending:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if modal != null:
			close_zoom()
		elif held != "":
			cancel_drag()
		else:
			go_back()
		get_viewport().set_input_as_handled()
		return
	if modal != null or finished:
		return
	var index := -1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		index = event.index
	elif event is InputEventMouse:
		if not (event is InputEventMouseMotion or event is InputEventMouseButton):
			return
		if event.device == -1:
			return
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
			return
	else:
		return
	var pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if held != "" and pointer != index:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if held == "":
			return
		if event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			cancel_drag()
		else:
			cursor = pos
			ghost.position = cursor - grip * ghost.scale
	elif event.canceled:
		cancel_drag()
	elif event.pressed:
		if held == "":
			begin_drag(pos, index)
		if held == "":
			return
	elif held != "":
		drop(pos)
	else:
		return
	get_viewport().set_input_as_handled()

extends SceneTree
const Cards = preload("res://tests/cards.gd")

var home
var checks := 0
var failed := false

func _initialize():
	create_timer(60).timeout.connect(func(): check(false, "pipeline watchdog"))
	run.call_deferred()

func check(ok, info):
	checks += 1
	if not ok and not failed:
		failed = true
		push_error("Kashi test failure %d: %s" % [checks, info])
		quit(1)

func send(pos, down, touch = false, canceled = false):
	var e
	if touch:
		e = InputEventScreenTouch.new()
		e.index = 2
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = pos
	e.pressed = down
	e.canceled = canceled
	root.push_input(e, true)

func click(pos):
	send(pos, true)
	send(pos, false)

func drag(view, id, target, touch):
	var start = view.cells[id].box.get_center()
	var end = view.board.transform * view.data.rows[target].box.get_center()
	send(start, true, touch)
	check(view.held == id, "pickup " + id)
	var motion
	if touch:
		motion = InputEventScreenDrag.new()
		motion.index = 2
	else:
		motion = InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = end
	root.push_input(motion, true)
	check(view.ghost.position.is_equal_approx(end), "motion")
	send(end, false, touch)
	send(end, false, touch)
	check(view.settling and view.ghost != null,"settling")
	while view.settling:
		await process_frame
	check(view.held == "" and view.ghost == null, "release")

func validate_layout(node):
	for c in node.get_children():
		if c is Control and c.is_visible_in_tree():
			check(Rect2(0,0,720,1280).encloses(c.get_global_rect()), "bounds " + str(c.get_global_rect()))
			if c is Label:
				check(c.text_direction == Control.TEXT_DIRECTION_RTL and c.language == "fa", "RTL")
				check(c.size.y >= c.get_minimum_size().y, "text height " + c.text)
		if c is Node2D:
			validate_layout(c)

func facade():
	var images := 0
	var counter := false
	for item in home.location.get_children():
		if item is Sprite2D and item.texture.resource_path.begins_with("res://assets/mosaics/"):
			var key = item.texture.resource_path.get_base_dir().get_file()
			var state = "complete" if home.session.boards[key].remaining.is_empty() else "board"
			check(item.texture == home.art(key,state), "facade " + key)
			var b = home.session.boards[key]
			var ids = b.occupied.keys() if state == "board" else []
			check(item.get_child_count() == ids.size(), "preview count")
			for i in ids.size():
				var target = b.rows[ids[i]]
				var sprite = item.get_child(i)
				check(sprite.texture == target.texture and sprite.position == target.box.position and sprite.scale == Vector2.ONE, "canonical preview")
			images += 1
		if item is Label and item.text == "حافظیه":
			counter = true
	check(images == 2 and counter, "location panels")

func test_matrix():
	var session = home.session
	for key in ["square", "band"]:
		var rows = session.boards[key].rows
		for src in rows.values():
			for dst in rows.values():
				session.reset()
				# Independent expected classes, indexed from 01.
				var classes = "AAABBCDDCBBCDDCBBCDDCEE"
				var same = src.id == dst.id
				if key == "band":
					same = classes[int(src.id)-1] == classes[int(dst.id)-1]
				var accepted = session.place(key, src.id, dst.box.get_center())
				check(accepted == same, key + src.id + " vs " + dst.id)
				if accepted:
					check(not session.place(key, dst.id, dst.box.get_center()), "occupied")
	session.reset()

func test_metadata():
	var rows = {}
	for id in ["left","right","third"]:
		var r = home.session.boards.band.rows["04"].duplicate(true)
		r.id = id
		r.kind = "jade"
		rows[id] = r
	home.session.assign_groups(rows,[["left","right"]])
	check(rows.left.family == rows.right.family and rows.third.family != rows.left.family,"custom metadata")
	home.session.assign_groups(rows,[["left","right"],["right","third"]])
	check(rows.left.family != rows.right.family and rows.right.family != rows.third.family,"ambiguous membership")
	rows.right.kind = "amber"
	home.session.assign_groups(rows,[["left","right"]])
	check(rows.left.family != rows.right.family,"different color")
	rows.right.kind = "jade"
	rows.right.box.size += Vector2(5,0)
	home.session.assign_groups(rows,[["left","right"]])
	check(rows.left.family != rows.right.family,"different dimensions")

func check_tray(view, expected: float):
	var boxes: Array[Rect2] = []
	for id in view.cells:
		var cell = view.cells[id]
		var sprite = cell.sprite
		var visible_rect = Rect2(sprite.position, sprite.texture.get_size() * sprite.scale)
		check(sprite.scale.is_equal_approx(Vector2.ONE * expected), "uniform scale " + id)
		check(visible_rect.size.is_equal_approx(view.data.rows[id].box.size * expected), "source proportions " + id)
		check(cell.box.encloses(visible_rect) and cell.box.get_center().is_equal_approx(visible_rect.get_center()), "fit " + id)
		check(view.TRAY_AREA.encloses(cell.box) and cell.box.size.x >= 94 and cell.box.size.y >= 120, "hit area " + id)
		for earlier in boxes:
			check(not cell.box.intersects(earlier), "separate hit areas")
		boxes.append(cell.box)

func test_local_restart():
	var other = home.session.boards.band
	var current = home.session.boards.square
	for id in other.rows:
		home.session.place("band",id,other.rows[id].box.get_center())
	for id in current.rows.keys().slice(0,5):
		home.session.place("square",id,current.rows[id].box.get_center())
	home.show_hafezieh()
	facade()
	home.open_puzzle("square")
	while home.switching:
		await process_frame
	var view = home.workspace
	var initial_scale = view.tray_scale
	view.turn(1)

	click(view.restart_box.get_center())
	check(view.modal != null,"confirm reset")
	click(Vector2(215,710))
	check(current.occupied.size() == 5 and view.guidance_text == view.HINT[view.key] and current.page == 1,"cancel reset")
	click(view.restart_box.get_center())
	click(Vector2(495,710))
	check_tray(view,initial_scale)
	check(current.occupied.is_empty() and current.remaining.size() == 17 and not current.hint and current.page == 0 and view.board.get_child_count()==0,"partial reset")
	check(other.occupied.size()==23 and home.session.count_done()==1,"other intact")
	for id in current.rows.keys().slice(0,16):
		home.session.place("square",id,current.rows[id].box.get_center())
	view.refresh()
	await drag(view,"17","17",false)
	check(await Cards.acknowledge(view,2),"restart intro")
	check(await Cards.acknowledge(view,7),"restart reward")
	click(view.restart_box.get_center())
	check(view.reward == null and view.modal != null,"reward restart")
	click(Vector2(495,710))
	check(view.reward == null and view.header_back.visible and not view.finished,"completion reset")
	check(home.session.count_done()==1 and current.remaining.size()==17,"updated count")
	view.go_back()
	await process_frame
	while home.switching:
		await process_frame
	facade()

func run():
	home = load("res://scenes/Main.tscn").instantiate()
	root.add_child(home)
	check(await Cards.acknowledge(home,1),"welcome")
	await process_frame
	check(home.on_map,"map opens first")
	for point in [Vector2(270,511),Vector2(300,577),Vector2(290,647),Vector2(450,706)]:
		click(point)
		check(home.on_map and not home.switching,"inactive landmark")
	click(Vector2(306,770))
	while home.switching:
		await process_frame
	check(not home.on_map,"pavilion opens location")
	click(Vector2(650,128))
	while home.switching:
		await process_frame
	check(home.on_map,"map return")
	click(Vector2(306,770))
	while home.switching:
		await process_frame
	validate_layout(home.location)
	facade()
	test_matrix()
	test_metadata()
	for area in [Vector2i(800,600), Vector2i(1366,728), Vector2i(1920,1040), Vector2i(2560,1400)]:
		var fit = home.fitted_size(area)
		check(fit.x * 16 == fit.y * 9 and fit.x <= area.x and fit.y <= area.y, "window fit")
	for key in ["band","square"]:
		var panel = Vector2(185,976) if key == "band" else Vector2(535,975)
		var preview = Vector2(100,100)
		click(panel)
		click(panel)
		await process_frame
		while home.switching:
			await process_frame
		var v = home.workspace
		check(v != null and v.key == key,"open " + key)
		check(await Cards.acknowledge(v,2 if key=="square" else 4),"intro card")
		validate_layout(v)
		click(preview)
		check(v.modal != null, "reference")
		while v.overlay_busy:
			await process_frame
		click(Vector2(360,1080))
		while v.overlay_busy:
			await process_frame
		check(v.modal == null, "dismiss")
		await process_frame
		check(v.guidance_text == v.INTRO[key] and not v.fill.visible, "intro")
		check(v.previous_button.disabled and not v.next_button.disabled,"arrow states")
		click(Vector2(265,v.nav_y))
		check(v.data.page == 1, "next")
		click(Vector2(454,v.nav_y))
		check(v.data.page == 0, "previous")
		var reached := {}
		# Fixture values calculated independently from original dimensions.
		var expected := 113.0 / 183.0 if key == "square" else (648.0 / 1009.0) * 1.18
		var board_factor := 583.0 / 623.0 if key == "square" else 648.0 / 1009.0
		while true:
			check_tray(v,expected)
			check(v.dots.size() == ceili(float(v.data.remaining.size())/v.page_size),"dot count")
			check(v.dots[v.data.page].get_theme_stylebox("panel").bg_color == Color("#226d6a"),"RTL active dot")
			for tile_id in v.cells:
				reached[tile_id] = true
				var slot = v.cells[tile_id]
				v.begin_drag(slot.box.get_center(), -1)
				v.motion.custom_step(0.04)
				check(v.shadow.modulate.a > 0 and v.ghost.scale.x > slot.sprite.scale.x, "lift " + tile_id)
				v.motion.custom_step(0.15)
				check(v.ghost.scale.is_equal_approx(v.board.scale),"board scale " + tile_id)
				check(v.ghost.scale.is_equal_approx(Vector2.ONE * board_factor), "drag factor " + tile_id)
				check(is_equal_approx(v.ghost.scale.x / slot.sprite.scale.x, board_factor / expected), "constant ratio " + tile_id)
				v.cancel_drag()
			if reached.size() >= v.data.remaining.size() or v.data.page >= v.data.rows.size():
				break
			v.turn(1)
		check(reached.size() == v.data.rows.size(), "every page reachable")
		v.turn(-v.data.page)
		await process_frame
		var start = v.cells["01"].box.get_center()
		send(start + Vector2(10,8),true)
		check(v.ghost.position.is_equal_approx(start),"off-center pickup")
		await v.motion.finished
		check(v.ghost.scale.is_equal_approx(v.board.scale),"lift")
		v.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		for touch in [true,false]:
			send(start,true,touch)
			send(start,false,touch,true)
			check(v.held == "" and v.cells["01"].sprite.visible,"cancel")
			send(start,true,touch)
			v.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			check(v.held == "" and v.cells["01"].sprite.visible,"focus")
		send(start,true)
		send(Vector2.ZERO,false)
		root.size_changed.emit()
		check(not v.settling and v.ghost == null and v.cells["01"].sprite.visible,"resize during return")
		await drag(v,"01","04",false)
		check(v.data.occupied.is_empty() and v.cells["01"].sprite.visible,"wrong placement")
		var dst = "03" if key == "band" else "01"
		await drag(v,"01",dst,true)
		check(v.guidance_text == v.HINT[key], "during")
		check(is_equal_approx(v.fill.size.x,521.0/v.data.rows.size()) and is_equal_approx(v.fill.position.x+v.fill.size.x,621.0),"rtl fill")
		check(v.data.occupied[dst] == "01","first tile")
		var child = v.board.get_child(0)
		check(child.texture == v.data.rows[dst].texture and child.position == v.data.rows[dst].box.position, "canonical")
		send(v.cells["02"].box.get_center(),true)
		v.go_back()
		v.go_back()
		await process_frame
		while home.switching:
			await process_frame
		check(home.workspace == null, "leave")
		facade()
		click(panel)
		click(panel)
		await process_frame
		while home.switching:
			await process_frame
		v = home.workspace
		check_tray(v, expected)
		check(v.data.occupied.size() == 1 and v.board.get_child_count() == 1, "resume")
		var remaining = v.data.remaining.duplicate()
		var swapped = {"04":"05","05":"04","06":"09","09":"06","07":"08","08":"07","22":"23","23":"22"}
		for id in remaining:
			var dest = "01" if id == "03" and key == "band" else id
			if key == "band":
				dest = swapped.get(id,dest)
			await drag(v,id,dest,v.data.remaining.size() % 2 == 0)
			if not v.data.discovery.is_empty() and not v.data.discovered:
				check(await Cards.acknowledge(v,3 if key=="square" else 5),"discovery card")
			check_tray(v, expected)
			check(v.data.occupied.get(dest) == id, "placed " + id)
			var placed = v.board.get_child(-1)
			check(placed.texture == v.data.rows[dest].texture and placed.position == v.data.rows[dest].box.position, "canonical after swap")
			check(v.board.get_child_count() == v.data.occupied.size(), "mounted once")
		check(v.finished and v.board.texture == v.art(key,"complete"),"completed texture")
		await process_frame
		validate_layout(v)
		check(v.header_back.visible and v.guidance_text == v.FINISH[key],"completed message")
		check(v.data.reward_pending and v.fill.size.x == 521, "stone and progress")
		check(await Cards.acknowledge(v,7),"stone animation")
		click(Vector2(671,98))
		await process_frame
		while home.switching:
			await process_frame
		check(home.workspace == null, "back after completion")
		check(home.session.count_done() == (1 if key == "band" else 2),"count")
		if key == "square":
			check(await Cards.acknowledge(home,6),"final")
		validate_layout(home.location)
		facade()
		click(panel)
		click(panel)
		await process_frame
		while home.switching:
			await process_frame
		check(home.workspace.finished and home.workspace.reward == null,"inspect")
		click(Vector2(671,98))
		await process_frame
		while home.switching:
			await process_frame
	click(Vector2(355,1215))
	await process_frame
	facade()
	check(home.session.count_done() == 0, "restart")
	for b in home.session.boards.values():
		check(b.occupied.is_empty() and b.remaining.size() == b.rows.size() and b.page == 0 and not b.hint, "reset state")
	await test_local_restart()
	if not failed:
		print("Kashi pipeline OK ",checks)
		quit(0)

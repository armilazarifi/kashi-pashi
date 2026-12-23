extends SceneTree
const Cards = preload("res://tests/cards.gd")

var failed := false

func _initialize():
	create_timer(58).timeout.connect(func(): verify(false,"watchdog"))
	run.call_deferred()

func verify(ok, msg):
	if not ok and not failed:
		failed = true
		push_error("Metrics: " + msg)
		quit(1)

func mouse(pos, down):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_final_transform() * pos
	event.pressed = down
	root.push_input(event, false)

func text_bounds(node):
	var previous: Array[Rect2] = []
	for item in node.get_children():
		if item is Label and item.visible:
			var box = item.get_global_rect()
			for earlier in previous:
				verify(not box.intersects(earlier), "label intersection: " + item.text)
			previous.append(box)
			verify(box.end.y <= 1280 and item.get_line_count() == item.get_visible_line_count(), "clipped " + item.text)

func run():
	var home=load("res://scenes/Main.tscn").instantiate()
	root.add_child(home)
	verify(await Cards.acknowledge(home,1),"welcome")
	await process_frame
	var font = home.FONT
	var line := TextLine.new()
	line.direction = TextServer.DIRECTION_RTL
	line.add_string("کاشی",font,30,"fa")
	var ts = TextServerManager.get_primary_interface()
	var glyphs = ts.shaped_text_get_glyphs(line.get_rid())
	verify(glyphs.size() == 4 and glyphs[0].start == 3 and glyphs[3].start == 0,"RTL glyph order")
	for g in glyphs:
		verify(g.index != 0 and g.font_rid == font.get_rids()[0],"bundled font glyph")
	verify(glyphs[3].index != ts.font_get_glyph_index(font.get_rids()[0],30,"ک".unicode_at(0),0),"initial form")
	verify(home.digits(1023456789) == "۱۰۲۳۴۵۶۷۸۹","digits")
	print("Text: ",ts.get_name())
	text_bounds(home.location)
	for size in [Vector2i(405,720),Vector2i(1280,720),Vector2i(375,812),Vector2i(720,1280),Vector2i(900,1600)]:
		root.size = size
		await process_frame
		for id in range(1,8):
			var card = preload("res://scripts/dialog_card.gd").new()
			root.add_child(card)
			card.present(id)
			await process_frame
			var label = card.message
			verify(label.get_line_count()==label.get_visible_line_count(),"card lines "+str(id))
			verify(label.get_rect().end.y < card.next.position.y,"button space "+str(id))
			if id < 7:
				verify(label.get_global_rect().end.x < card.portrait.global_position.x,"portrait placement")
			card.queue_free()
			await process_frame
		if not home.on_map:
			await home.visit(true)
		if size == Vector2i(405,720):
			for down in [true,false]:
				var touch := InputEventScreenTouch.new()
				touch.index = 0
				touch.position = root.get_final_transform()*Vector2(306,770)
				touch.pressed = down
				Input.parse_input_event(touch)
				await process_frame
		else:
			mouse(Vector2(306,770),true)
			mouse(Vector2(306,770),false)
		while home.switching:
			await process_frame
		verify(not home.on_map,"scaled pavilion")
		for key in ["square","band"]:
			home.open_puzzle(key)
			await process_frame
			while home.switching:
				await process_frame
			await process_frame
			var v = home.workspace
			text_bounds(v)
			var id = v.cells.keys()[0]
			var p = v.cells[id].box.get_center()
			mouse(p,true)
			verify(v.held == id,"screen pickup " + str(size))
			mouse(v.board.transform * v.data.rows[id].box.get_center(),false)
			verify(v.data.occupied.has(id), "screen drop " + str(size))
			v.go_back()
			await process_frame
			while home.switching:
				await process_frame
			await process_frame
		print("Viewport ",size," OK")
	for b in home.session.boards.values():
		for id in b.remaining.duplicate():
			verify(home.session.place("square" if b.rows.size() == 17 else "band",id,b.rows[id].box.get_center()),"finish")
	home.show_hafezieh()
	await process_frame
	text_bounds(home.location)
	if not failed:
		print("Kashi metrics OK")
		quit()

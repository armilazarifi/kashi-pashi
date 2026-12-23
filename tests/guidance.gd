extends SceneTree
const Cards = preload("res://tests/cards.gd")

var failed := false
var session = preload("res://scripts/session.gd").new()

func _initialize():
	run.call_deferred()

func check(ok, detail):
	if not ok:
		failed = true
		push_error(detail)

func inspect_pairs(d):
	for pair in d.lesson.pairs:
		var a = d.rows[pair[0]]
		var b = d.rows[pair[1]]
		check(a.kind == b.kind and a.outline.size() == b.outline.size(),"pair type")
		for i in a.outline.size():
			var point = a.outline[i]
			if d.lesson.has("axis_x"):
				point.x = 2*d.lesson.axis_x-point.x
				var nearest = INF
				for q in b.outline:
					nearest = minf(nearest,point.distance_to(q))
				check(nearest <= 2.25,"reflected vertex")
			else:
				check(point+Vector2(304*(int(pair[1])-int(pair[0])),0) == b.outline[i],"adjacent repeat")

func open(key):
	var v = preload("res://scenes/Puzzle.tscn").instantiate()
	v.session = session
	v.key = key
	root.add_child(v)
	v.locked = false
	return v

func click(pos):
	for down in [true,false]:
		var e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.pressed = down
		root.push_input(e,true)

func put(v,id):
	v.data.page = floori(float(v.data.remaining.find(id))/v.page_size)
	v.refresh()
	v.begin_drag(v.cells[id].box.get_center(),-1)
	v.drop(v.board.transform*v.data.rows[id].box.get_center())
	v.cancel_drag()
	check(v.data.occupied.has(id),"drop "+id)

func run():
	root.size = Vector2i(405,720)
	await process_frame
	for key in ["square","band"]:
		var v = open(key)
		await process_frame
		var d = v.data
		var pairs = d.lesson.pairs
		inspect_pairs(d)
		check(await Cards.acknowledge(v,2 if key=="square" else 4),"intro")
		check(v.lesson.global_transform==v.board.global_transform,"alignment")
		var lamp = v.lamp_button.get_global_rect().get_center()
		check(lamp.x==360 and v.restart_box.position.y==1192,"alignment")
		click(lamp)
		check(v.presentation and v.presentation.message.text==v.INTRO[key] and v.lesson.animation,"empty lamp")
		check(await Cards.acknowledge(v,0),"close lamp")
		v.lesson.cancel()
		put(v,pairs[0][1])
		check(v.lesson.active==[pairs[0][1],pairs[0][0]],"reverse source")
		v.go_back()
		check(v.lesson.animation==null,"cancel navigation")
		v.free()
		v=open(key)
		await process_frame
		check(d.introduced and d.shown.size()==1,"resume")
		for down in [true,false]:
			var e=InputEventScreenTouch.new()
			e.position=root.get_final_transform()*lamp
			e.index=0
			e.pressed=down
			Input.parse_input_event(e)
			await process_frame
		check(v.presentation and v.presentation.message.text==v.HINT[key] and v.lesson.animation,"touch lamp")
		check(await Cards.acknowledge(v,0),"touch close")
		await v.zoom()
		check(v.lesson.active.is_empty(),"cancel reference")
		await v.close_zoom()
		put(v,pairs[0][0])
		check(v.lesson.paired and d.discovery==pairs[0],"joint glow")
		await create_timer(6.9).timeout
		check(v.presentation and v.lesson.pinned and not d.discovered,"wait for continue")
		v.go_back()
		v.request_restart()
		check(not v.closing and not v.modal,"modal guard")
		check(await Cards.acknowledge(v,3 if key=="square" else 5),"discovery")
		await process_frame
		check(d.discovered and v.lesson.active.is_empty(),"fade")
		if key=="square":
			put(v,"12")
			check(v.lesson.active.is_empty(),"automatic spacing")
			for id in ["05","06","07","08","09","14"]:
				put(v,id)
				if d.occupied.size()==4:
					check(v.lesson.active==pairs[1],"second cue")
					v.lesson.cancel()
			check(d.shown.size()==3 and v.lesson.active==pairs[2],"third cue")
		else:
			for i in 7:
				for j in [1,2]:
					var a=d.rows[d.lesson.motifs[0][i]]
					var b=d.rows[d.lesson.motifs[j][i]]
					check(b.box.position-a.box.position==Vector2(304*j,0),"motif")
			v.lesson.manual()
		await create_timer(5.8).timeout
		check(v.lesson.active.is_empty(),"natural fade")
		click(lamp)
		check(not v.lesson.active.is_empty(),"manual beyond cap")
		check(await Cards.acknowledge(v,0),"close")
		click(v.restart_box.get_center())
		check(v.modal != null and v.lesson.animation==null,"restart prompt")
		click(Vector2(495,710))
		check(not d.introduced and not d.discovered and d.shown.is_empty() and d.requested.is_empty() and d.occupied.is_empty(),"reset")
		check(await Cards.acknowledge(v,2 if key=="square" else 4),"new run")
		for id in d.remaining.duplicate():
			put(v,id)
		check(v.finished and not v.tray,"completion")
		check(await Cards.acknowledge(v,3 if key=="square" else 5),"before reward")
		check(await Cards.acknowledge(v,7),"reward")
		click(v.lamp_button.get_global_rect().get_center())
		check(v.presentation and v.presentation.message.text==v.FINISH[key],"finished lamp")
		check(await Cards.acknowledge(v,0),"finish close")
		v.free()
	if not failed:
		print("Kashi guidance OK")
	quit(1 if failed else 0)

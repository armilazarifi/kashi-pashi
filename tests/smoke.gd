# After import: godot --headless --path . --script res://tests/smoke.gd
extends SceneTree
const Cards = preload("res://tests/cards.gd")

var failed := false

func verify(value: bool, context: String) -> void:
	if not value and not failed:
		failed = true
		push_error("Smoke check failed: " + context)
		quit(1)

func _initialize() -> void:
	create_timer(85.0).timeout.connect(fail_timeout)
	run.call_deferred()

func fail_timeout() -> void:
	push_error("Smoke test did not reach completion")
	quit(1)

func press_at(view, pos: Vector2, down: bool, touch: bool) -> void:
	if touch:
		var tap := InputEventScreenTouch.new()
		tap.index = 0
		tap.position = pos
		tap.pressed = down
		view._input(tap)
	else:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		view._input(click)

func place_first(view, touch: bool) -> void:
	var id: String = view.cells.keys()[0]
	var before: int = view.data.remaining.size()
	var start: Vector2 = view.cells[id].box.get_center()
	var dest: Vector2 = view.board.transform * view.data.rows[id].box.get_center()
	press_at(view, start, true, touch)
	press_at(view, Vector2.ZERO, false, touch)
	while view.settling:
		await process_frame
	verify(view.held == "" and view.data.remaining.size() == before, "view.held == \"\" and view.data.remaining.size() == before")
	press_at(view, start, true, touch)
	press_at(view, dest, false, touch)
	press_at(view, dest, false, touch)
	while view.settling:
		await process_frame
	verify(view.data.remaining.size() == before - 1, "view.data.remaining.size() == before - 1")

func run() -> void:
	var home = load("res://scenes/Main.tscn").instantiate()
	root.add_child(home)
	verify(await Cards.acknowledge(home,1),"welcome")
	await process_frame
	await home.visit(false)
	for first in ["square", "band"]:
		var second := "band" if first == "square" else "square"
		home.open_puzzle(second)
		await process_frame
		while home.switching:
			await process_frame
		var view = home.workspace
		verify(await Cards.acknowledge(view,2 if second=="square" else 4),"intro")
		await view.zoom()
		await view.close_zoom()
		view.turn(1)
		view.turn(-1)
		await place_first(view, true)
		view.go_back()
		await process_frame
		while home.switching:
			await process_frame
		await process_frame
		for key in [first, second]:
			home.open_puzzle(key)
			await process_frame
			while home.switching:
				await process_frame
			view = home.workspace
			verify(view.data.occupied.size() == (1 if key == second else 0), "view.data.occupied.size() == (1 if key == second else 0)")
			if not view.data.introduced:
				verify(await Cards.acknowledge(view,2 if key=="square" else 4),"intro")
			for i in range(view.data.remaining.size()):
				await place_first(view, i % 2 == 0)
				if not view.data.discovery.is_empty() and not view.data.discovered:
					verify(await Cards.acknowledge(view,3 if key=="square" else 5),"discovery")
			verify(await Cards.acknowledge(view,7),"reward")
			verify(view.finished, "view.finished")
			view.go_back()
			await process_frame
			while home.switching:
				await process_frame
			await process_frame
		verify(home.session.count_done() == 2, "home.session.count_done() == 2")
		verify(await Cards.acknowledge(home,6),"conclusion")
		home.restart()
		verify(home.session.count_done() == 0, "home.session.count_done() == 0")
		verify(home.session.boards.square.remaining.size() == 17, "home.session.boards.square.remaining.size() == 17")
		verify(home.session.boards.band.remaining.size() == 23, "home.session.boards.band.remaining.size() == 23")
	if failed:
		return
	print("Kashi smoke OK")
	quit()

extends RefCounted

static func acknowledge(view, id: int) -> bool:
	var tree = view.get_tree()
	for i in 500:
		if view.presentation and not view.presentation.busy:
			break
		await tree.process_frame
	var card = view.presentation
	if not card or card.busy or card.event_id != id:
		push_error("Expected card "+str(id))
		return false
	var label = card.message
	print("card ",id," lines ",label.get_line_count()," visible ",label.get_visible_line_count()," size ",label.size)
	var ok = label.get_visible_line_count()==label.get_line_count() and label.get_rect().end.y < card.next.position.y
	if id in [1,2,3,4,5,6]:
		ok = ok and card.portrait.position.x > label.get_rect().end.x and card.message.text == card.TEXT[id]
	if id == 7:
		ok = ok and card.stone.position.x==360 and card.stone.modulate.a==1
	for down in [true,false]:
		var e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = card.next.get_global_rect().get_center()
		tree.root.push_input(e,true)
	if not card.busy:
		push_error("Continue inactive")
		return false
	await card.dismissed
	await tree.process_frame
	return ok and view.presentation == null

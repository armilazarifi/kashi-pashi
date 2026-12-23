extends RefCounted

var boards := {}
var welcomed := false
var concluded := false

func _init() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mosaics.json"))
	var lessons: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/guidance.json"))
	for key in catalog:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % key))
		var rows := {}
		for p in data.pieces:
			var origin := Vector2(p.target[0], p.target[1])
			p.box = Rect2(origin, Vector2(p.size[0], p.size[1]))
			var outline := PackedVector2Array()
			for point in p.polygon:
				outline.append(Vector2(point[0], point[1]))
			p.outline = outline
			p.family = p.id
			p.texture = load("res://assets/mosaics/%s/%s.png" % [key, p.id])
			rows[p.id] = p
		assign_groups(rows, catalog[key].get("groups", []))
		boards[key] = {"rows": rows, "size": Vector2(data.size[0], data.size[1])}
		boards[key].lesson = lessons.get(key, {"pairs":[]})
	reset()

# Each piece and its target use the same disjoint membership. Ambiguous
# declarations stay singletons. No rotation or reflection is permitted.
func assign_groups(rows: Dictionary, groups: Variant) -> void:
	for row in rows.values():
		row.family = row.id
	if not groups is Array:
		return
	var counts := {}
	for group in groups:
		if group is Array:
			for id in group:
				if id is String:
					counts[id] = counts.get(id, 0) + 1
	for group in groups:
		if group is Array and valid_family(rows, group, counts):
			for id in group:
				rows[id].family = group[0]

func valid_family(rows: Dictionary, group: Array, counts: Dictionary) -> bool:
	if group.size() < 2:
		return false
	for i in group.size():
		var id = group[i]
		if not id is String or not rows.has(id) or counts[id] != 1:
			return false
		var a: Dictionary = rows[id]
		for j in i:
			var b: Dictionary = rows[group[j]]
			if a.kind != b.kind or a.outline.size() != b.outline.size():
				return false
			if a.box.size.distance_to(b.box.size) > 1.0:
				return false
			for k in a.outline.size():
				var point: Vector2 = a.outline[k] - a.box.position
				if point.distance_to(b.outline[k] - b.box.position) > 3.0:
					return false
	return true

func reset() -> void:
	concluded = false
	for key in boards:
		reset_puzzle(key)

func reset_puzzle(key: String) -> void:
	var b: Dictionary = boards[key]
	b.occupied = {}
	b.remaining = b.rows.keys()
	b.page = 0
	b.hint = false
	b.introduced = false
	b.discovered = false
	b.discovery = []
	b.reward_pending = false
	b.shown = {}
	b.requested = {}
	b.manual_index = 0
	b.next_lesson = 1

func count_done() -> int:
	var total := 0
	for b in boards.values():
		if b.remaining.is_empty() and b.occupied.size() == b.rows.size():
			total += 1
	return total

func place(key: String, id: String, center: Vector2) -> bool:
	var b: Dictionary = boards[key]
	if not b.remaining.has(id) or not Rect2(Vector2.ZERO, b.size).has_point(center):
		return false
	var source: Dictionary = b.rows[id]
	for target in b.rows.values():
		if b.occupied.has(target.id) or source.kind != target.kind:
			continue
		if source.family != target.family:
			continue
		if Geometry2D.is_point_in_polygon(center, target.outline):
			b.occupied[target.id] = id
			b.remaining.erase(id)
			return true
	return false

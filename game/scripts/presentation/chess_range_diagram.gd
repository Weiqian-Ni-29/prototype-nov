extends Control

const Battle = preload("res://scripts/domain/chess_battle.gd")
const UI = preload("res://scripts/presentation/card_ui.gd")
const BOARD_SIZE := 126.0
const TILE := Color("243a31")
const GRID := Color("5f624d")
const MOVE_TILE := Color("2d5443")
const ATTACK_TILE := Color("553930")
const MOVE_INK := Color("a0e4b9")
const ATTACK_INK := Color("ffa38d")

var targets: Array[Vector2i] = []
var bends: Array[Vector2i] = []
var _radius := 1
var _attack := false

func setup(unit: Dictionary, radius: int, reach: int, diagonal: bool, attack: bool, bend: bool = false) -> void:
	_radius = radius
	_attack = attack
	custom_minimum_size = Vector2.ONE * BOARD_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = "攻击范围" if attack else "移动范围"
	accessibility_description = "横竖最多 %d 格" % reach
	if diagonal:
		accessibility_description += "，可斜向一格"
	elif bend:
		accessibility_description += "，可在己方半场绕行一格"
	for y in range(-_radius, _radius + 1):
		for x in range(-_radius, _radius + 1):
			var offset := Vector2i(x, y)
			if Battle.offset_in_range(absi(x), absi(y), reach, diagonal):
				targets.append(offset)
			elif bend and absi(x) == 1 and absi(y) == 1:
				bends.append(offset)
	var portrait := UI.art(self, unit, Vector2.ZERO)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var inset := BOARD_SIZE / float(2 * _radius + 1) * 0.5 - 2.0
	portrait.offset_left = -inset
	portrait.offset_top = -inset
	portrait.offset_right = inset
	portrait.offset_bottom = inset
	queue_redraw()

func _draw() -> void:
	var cell := BOARD_SIZE / float(2 * _radius + 1)
	var center := Vector2.ONE * BOARD_SIZE * 0.5
	var tint := ATTACK_TILE if _attack else MOVE_TILE
	draw_rect(Rect2(Vector2.ZERO, Vector2.ONE * BOARD_SIZE), TILE)
	for offset in targets:
		draw_rect(Rect2(center + Vector2(offset) * cell - Vector2.ONE * cell * 0.5, Vector2.ONE * cell), tint)
	for offset in bends:
		draw_rect(Rect2(center + Vector2(offset) * cell - Vector2.ONE * cell * 0.5, Vector2.ONE * cell), MOVE_TILE)
	for index in range(1, 2 * _radius + 1):
		var edge := floorf(index * cell) + 0.5
		draw_line(Vector2(edge, 0), Vector2(edge, BOARD_SIZE), GRID)
		draw_line(Vector2(0, edge), Vector2(BOARD_SIZE, edge), GRID)
	draw_rect(Rect2(Vector2.ONE * 0.5, Vector2.ONE * (BOARD_SIZE - 1.0)), GRID, false)
	var origin := Rect2(center - Vector2.ONE * (cell - 1.0) * 0.5, Vector2.ONE * (cell - 1.0))
	draw_rect(origin, Color("504532"))
	draw_rect(origin, UI.GOLD, false)
	var icon_scale := minf(1.15, cell / 22.0)
	for offset in targets:
		draw_set_transform(center + Vector2(offset) * cell, 0.0, Vector2.ONE * icon_scale)
		if _attack:
			_draw_swords()
		else:
			_draw_footprints()
	for offset in bends:
		draw_set_transform(center + Vector2(offset) * cell, 0.0, Vector2(offset) * icon_scale)
		_draw_bend()
	draw_set_transform(Vector2.ZERO)

func _draw_footprints() -> void:
	draw_line(Vector2(-3.4, -6), Vector2(-3.4, -2.5), MOVE_INK, 3.0, true)
	draw_circle(Vector2(-3.4, -6), 1.5, MOVE_INK, true, -1.0, true)
	draw_circle(Vector2(-3.4, 0.5), 1.35, MOVE_INK, true, -1.0, true)
	draw_line(Vector2(3.4, -2), Vector2(3.4, 1.5), MOVE_INK, 3.0, true)
	draw_circle(Vector2(3.4, -2), 1.5, MOVE_INK, true, -1.0, true)
	draw_circle(Vector2(3.4, 4.5), 1.35, MOVE_INK, true, -1.0, true)

func _draw_swords() -> void:
	for side in [-1.0, 1.0]:
		var tip := Vector2(side * 6.0, -6.0)
		var grip := -tip * 0.90
		var guard := grip.lerp(tip, 0.28)
		var across := Vector2(side * 2.3, 2.3)
		draw_line(grip, tip, ATTACK_INK, 1.8, true)
		draw_line(guard - across, guard + across, ATTACK_INK, 1.8, true)

func _draw_bend() -> void:
	var elbow := Vector2(4.5, -4.0)
	var tip := Vector2(4.5, 5.5)
	draw_line(Vector2(-5.5, -4.0), elbow, MOVE_INK, 1.7, true)
	draw_line(elbow, tip, MOVE_INK, 1.7, true)
	draw_line(tip, Vector2(1.2, 2.2), MOVE_INK, 1.7, true)
	draw_line(tip, Vector2(7.8, 2.2), MOVE_INK, 1.7, true)

extends Node2D
## The erased house number, lit panes and threshold are anchored in mud.png
## coordinates. They travel with the dock at every zoom and aspect ratio.

const WINDOW := Vector2(678, 636)
const HINGE := Vector2(786, 601)
const BRASS := Color("f4bc65")
const Lettering = preload("res://scripts/presentation/lettering.gd")
var time := 0.0
var bread := 0.0
var door := 0.0
var wall := 0.0
var halo: Texture2D

func update_scene(seconds: float, weights: Vector3) -> void:
	time = seconds
	bread = weights.x
	door = weights.y
	wall = weights.z
	queue_redraw()

func _draw() -> void:
	# A draught through the door casts a widening stripe across the boards.
	var width := 1.4 + 8.5 * door
	var glow := 0.30 + 0.42 * door
	draw_colored_polygon(PackedVector2Array([Vector2(607, 632), Vector2(607 + width, 629),
		Vector2(607 + width, 696), Vector2(607, 697)]), Color("ffcf73", glow))
	draw_line(Vector2(607, 632), Vector2(607, 696), Color("fff0a2", glow), 1.6, true)
	draw_line(Vector2(608 + width, 629), Vector2(608 + width, 696), Color("9a4620", door), 1.6, true)
	for y in [644, 665, 687]:
		draw_line(Vector2(607, y), Vector2(607 + width, y - 2), Color("a24e1c", 0.42 * door), 1.2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(607, 697), Vector2(607 + width, 696),
		Vector2(598 + width * 3, 717), Vector2(570, 715)]), Color("ffbb55", 0.44 * door))
	for i in 8:
		var t := fmod(time * 0.38 + 0.483 * i, 1.0)
		draw_circle(Vector2(615 + 11 * sin(i * 9 + t * 3), 699 - 60 * t), 0.85, Color("fff2b0", door * sin(PI * t)))
	draw_texture_rect(halo, Rect2(561, 613, 104, 111), false, Color("ff9c30", door * 0.7))
	var pulse := 0.53 + 0.08 * sin(time * 2.6) + 0.05 * sin(time * 6.1)
	draw_texture_rect(halo, Rect2(WINDOW - Vector2(74, 70), Vector2(148, 140)),
		false, Color("ff9d25", pulse + bread * 0.3))
	for x in 4:
		var shadow := smoothstep(0.0, 1.25, absf(fmod(time * 1.65, 12.0) - x - 2.0))
		for y in 2:
			var pane := WINDOW + Vector2(x * 10 - 19, y * 17 - 16)
			draw_rect(Rect2(pane, Vector2(8, 13)), Color("fff1b1", (pulse + 0.33 * bread) * shadow * 0.67))
	if bread > 0:
		# A sesame cake on folded paper, seen at the same angle as the step.
		draw_set_transform(Vector2(616, 697), -0.07, Vector2(1, 0.62))
		draw_circle(Vector2(0, 7), 13, Color("372119", bread * 0.7), true, -1, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(5, -8), Vector2(15, 9),
			Vector2(-9, 15)]), Color("fbdeaa", bread))
		draw_circle(Vector2(0, 3), 11, Color("8c4019", bread), true, -1, true)
		draw_circle(Vector2.ZERO, 10.5, Color("e3973f", bread), true, -1, true)
		draw_arc(Vector2.ZERO, 9, 2.3, 5.8, 16, Color("ffdf8e", bread), 1.6, true)
		for j in 10:
			var seed := Vector2.from_angle(j * 2.4) * sqrt(j) * 2.4
			draw_line(seed, seed + Vector2(1, 1), Color("ffedaa", bread), 1.3, true)
	_draw_sign()

func _draw_sign() -> void:
	var sway := (0.085 + wall * 0.23) * sin(time * 2.8) + 0.035 * sin(time * 4.3)
	draw_set_transform(HINGE, sway - 0.045)
	for side in [-1, 1]:
		draw_line(Vector2.ZERO, Vector2(15 * side, 19), Color("45271c"), 2.4, true)
		draw_line(Vector2.ZERO, Vector2(15 * side, 19), Color("cd773e"), 1, true)
	draw_circle(Vector2.ZERO, 2.5, BRASS)
	draw_rect(Rect2(-23, 17, 49, 24), Color("291519bf"))
	draw_rect(Rect2(-24, 16, 48, 23), Color("693520"))
	draw_line(Vector2(-24, 16), Vector2(23, 16), BRASS, 1.6, true)
	draw_rect(Rect2(-22, 18, 44, 18), Color("442220"))
	draw_texture_rect_region(Lettering.STROKES, Rect2(-24, 16, 48, 21),
		Lettering.SWATCHES[Lettering.Paint.GOLD], Color("e5965380"))
	for side in [-1, 1]:
		draw_line(Vector2(19 * side, 16), Vector2(19 * side, 39), Color("47302a"), 5, true)
		for y in [20, 33]:
			draw_circle(Vector2(19 * side, y), 1.1, BRASS)
	for n in 10:
		draw_line(Vector2(-13 + n % 3 * 3, 24 + n), Vector2(11 - n % 4 * 2, 19 + n),
			Color("edb681", 0.19 + 0.16 * sin(n * 5.2) + wall * 0.29), 1, true)
	var knot := HINGE + Vector2(0, 39).rotated(sway - 0.045)
	draw_set_transform(knot, sway * 0.65 + sin(time * 3.8 - 0.9) * 0.23)
	draw_line(Vector2.ZERO, Vector2(0, 10), Color("94231c"), 3, true)
	for i in range(-3, 4):
		draw_line(Vector2(0, 6), Vector2(i, 17 + i % 2), Color("e8562e") if i % 2 else Color("9f221a"), 1.1, true)
	draw_circle(Vector2(0, 6), 2, BRASS)

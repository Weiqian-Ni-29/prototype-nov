extends "res://scripts/presentation/sculta_stage.gd"
## The buttons remain the sole authority on hit testing. Each projected tile
## occupies one complete button, even when a window resize changes its aspect.
const Battle = preload("res://scripts/domain/chess_battle.gd")
const Attack = preload("res://scripts/presentation/chess_attack_effect.gd")
const Movement = preload("res://scripts/presentation/chess_movement_effect.gd")
const Piece = preload("res://scripts/presentation/piece_motion.gd")
const SLATE = preload("res://assets/ui/battle-board-slate.webp")
const ROW := 3.5
const SIDE := 3
var columns := 6.0
var tiles: Array[Node3D] = []
var actors := {}
var reduced := false

func setup(quiet: bool) -> void:
	name = "ScultaBoard"
	reduced = quiet
	start_stage(39,Color("101e2b"),Color("ffe1b4"),Color("d2e4ff"),74)
	# Map the painted slab once across all twelve shadow-receiving tiles.
	# Buttons above it own the grid lines and action highlights.
	for i in Battle.ROWS * Battle.COLS:
		var row := floori(float(i) / Battle.COLS)
		var material := StandardMaterial3D.new()
		material.albedo_texture = SLATE
		material.albedo_color = Color("e1aeac") if row < 2 else Color("80cede")
		material.roughness = 1.0
		material.metallic_specular = 0.0
		material.uv1_scale = Vector3(1.0 / Battle.COLS, 1.0 / Battle.ROWS, 1.0)
		material.uv1_offset = Vector3(i % Battle.COLS, row, 0.0) * material.uv1_scale
		var floor_mesh := PlaneMesh.new()
		floor_mesh.size = Vector2(6.0, ROW)
		floor_mesh.material = material
		var tile := MeshInstance3D.new()
		tile.mesh = floor_mesh
		space.add_child(tile)
		tiles.append(tile)
	resized.connect(_layout)
	_layout()
	set_process(not quiet)

func _layout() -> void:
	if size.y <= 0.0 or size.x <= 0.0:
		return
	var height := ROW*Battle.ROWS*sin(pitch)
	columns = height*maxf(size.x-2*SIDE,1.0)/size.y/Battle.COLS
	center_view(Vector3.ZERO,height)
	for i in tiles.size():
		tiles[i].position = square_center(i)
		tiles[i].scale.x = columns/6.0
	for sq in actors:
		_settle(sq)

func square_center(sq: int) -> Vector3:
	return Vector3((sq%Battle.COLS-1)*columns,0,(floorf(float(sq)/Battle.COLS)-1.5)*ROW)

func _anchor(sq: int) -> Vector3:
	return square_center(sq)+Vector3(-0.241*columns,0.052,0.92)

func _settle(sq: int) -> void:
	var piece: Piece = actors[sq]
	piece.root.position = _anchor(sq)
	piece.scale = minf(0.663,columns*0.16)
	if piece.name in ["eclipse_elite", "anchor_elite", "founder_elite", "orchid_elite", "star_reader"]:
		piece.scale *= .87
	piece.body.scale = Vector3.ONE * piece.scale

func _model(unit: Dictionary) -> String:
	var id: String = unit.get("portrait","")
	var kind: String = unit.get("enemy_art","")
	if id == "hero":
		return "courier"
	for patrol in preload("res://scripts/domain/journey.gd").PATROLS:
		if kind in patrol:
			return kind
	if kind in ["boar","lurker"]:
		return "boar"
	if kind in ["spider","swarm","hunter_elite"]:
		return "crawler"
	if kind in ["war_god","lamp_boss","councillor_wen"]:
		return "regent"
	if kind in ["doctor_su","apothecary"] or unit.get("heal",0)>0:
		return "apothecary"
	if kind == "archer" or unit.get("range",1)>1:
		return "scout"
	if unit.leader:
		return "marshal"
	return "watchman" if unit.side == Battle.ENEMY else "jadeguard"

func _create(unit: Dictionary) -> Piece:
	var piece := Piece.new()
	piece.uid = unit.uid
	piece.name = _model(unit)
	var friendly: bool = unit.side == Battle.PLAYER
	piece.rest_angle = 0.31 if friendly else -0.43
	space.add_child(piece.root)
	prop("base_jade" if friendly else "base_ember",Vector3.ZERO,piece.root)
	piece.halo = prop("halo",Vector3.ZERO,piece.root)
	piece.root.add_child(piece.body)
	piece.body.position.y = 0.275
	piece.player = animated(piece.name,Vector3.ZERO,"idle",piece.body)
	if piece.name == "courier":
		dress(piece.body,int(unit.get("coat",0)))
	if not reduced:
		piece.player.seek(fposmod(piece.uid*0.617,piece.player.current_animation_length),true)
	return piece

func sync(board: Array, selected: int, hold: int = -1) -> void:
	for sq in board.size():
		if sq == hold:
			continue
		var unit: Dictionary = board[sq]
		var piece: Piece = actors.get(sq)
		if piece and (unit.is_empty() or piece.uid != unit.uid or piece.name != _model(unit)):
			piece.root.queue_free()
			actors.erase(sq)
			piece = null
		if unit.is_empty():
			continue
		if piece == null:
			piece = _create(unit)
			actors[sq] = piece
		piece.selected = selected == sq
		piece.reset_pose(reduced)
		_settle(sq)

# Use the very same positions as the floating labels and damage cues. This
# includes angled moves, intervening squares, recoil and occupying a won tile.
func _track(piece: Piece, square: int, plate: Control, tile: Control) -> void:
	var change := plate.get_global_rect().get_center()-tile.get_global_rect().get_center()
	var units := camera.size/maxf(1.0,size.y)
	piece.root.position = _anchor(square)+Vector3(change.x,0,change.y/sin(pitch))*units
	piece.root.scale = Vector3.ONE*maxf(0.001,plate.modulate.a)
	piece.halo.hide()

func move_pose(effect: Movement, source: int) -> void:
	var piece: Piece = actors.get(source)
	if not piece:
		return
	_track(piece,source,effect.mover,effect.source_tile)
	if not reduced:
		piece.play("idle" if effect.landed else "walk",1.8)
		var delta := effect.target_rect.get_center()-effect.source_rect.get_center()
		piece.body.rotation.y = piece.rest_angle if effect.landed else atan2(delta.x,delta.y)

func attack_pose(effect: Attack) -> void:
	var source: int = effect.attack.from
	var target: int = effect.attack.target
	var striker: Piece = actors.get(source)
	var victim: Piece = actors.get(target)
	var age := effect.elapsed-effect.contact_time
	if striker:
		_track(striker,source,effect.attacker,effect.source_tile)
		if not reduced:
			striker.play("strike",0.27/effect.contact_time)
			var aim := _anchor(target)-_anchor(source)
			var windup := smoothstep(-effect.contact_time,-0.025,age)
			var weight := windup*(1.0-smoothstep(0.065,0.28,age))
			striker.body.rotation.y = lerp_angle(striker.rest_angle,atan2(aim.x,aim.z),weight)
			if not effect.ranged:
				striker.root.position += aim.normalized()*0.79*weight
				striker.root.position.y += 0.17*weight
	if victim:
		_track(victim,target,effect.defender,effect.target_tile)
		if effect.contacted and not reduced:
			victim.play("hurt")
	if effect.contacted:
		if effect.attack.lethal:
			fall(target, 1.0 - effect.defender.modulate.a)
		if effect.retaliation.get("lethal", false):
			fall(source, 1.0 - effect.attacker.modulate.a)

func fall(square: int, progress: float) -> void:
	var piece: Piece = actors.get(square)
	if not piece:
		return
	piece.halo.hide()
	if not reduced:
		piece.body.rotation.z = 0.84 * progress * (1.0 if piece.rest_angle > 0 else -1.0)
		piece.root.scale = Vector3.ONE * maxf(0.001, 1.0 - progress * progress)
	piece.root.visible = progress < 1.0

func _process(delta: float) -> void:
	for piece: Piece in actors.values():
		if piece.halo.visible:
			piece.halo.rotate_y(delta*1.5)
			piece.body.position.y = 0.328+0.049*sin(piece.halo.rotation.y*3.0)
		else:
			piece.body.position.y = 0.275

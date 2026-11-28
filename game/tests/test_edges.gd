extends SceneTree
## Adversarial state fixtures; these are not claimed as full player journeys.
const Run = preload("res://scripts/domain/expedition.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
var checks = 0
var failures = 0

func _initialize() -> void:
	call_deferred("execute")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ", label)

func fresh(profession: String = "wayfarer") -> RefCounted:
	var r = Run.new()
	r.save_path = "user://test-edges.json"
	r.new_run(20261104, profession)
	return r

func execute() -> void:
	checkpoint_edges()
	print("EDGE TESTS: %d checks, %d failures (invalid saves, encounter checkpoints)" % [checks, failures])
	quit(0 if failures == 0 else 1)

func checkpoint_edges() -> void:
	var r = fresh()
	expect(r.save_game().ok, "Valid edge checkpoint")
	var valid = JSON.parse_string(FileAccess.get_file_as_string(r.save_path))
	for issue in ["version", "old_version", "day", "steps", "name", "speed", "energy", "maximum", "fractional", "equipment", "choices", "explored"]:
		var broken = valid.duplicate(true)
		match issue:
			"version": broken.version = {}
			"old_version": broken.version = 1
			"day": broken.day = []
			"steps": broken.steps_today = 5
			"name": broken.actors.hero.erase("name")
			"speed": broken.actors.hero.speed = 0
			"energy": broken.actors.hero.energy = 101
			"maximum": broken.actors.hero.hp_max = "wrong"
			"fractional": broken.actors.hero.inventory.trail_food = 0.5
			"equipment": broken.actors.hero.equipment.weapon = "999999"
			"choices": broken.choices = {}
			"explored": broken.explored["99,99"] = true
		var path = "user://test-invalid.json"
		var file = FileAccess.open(path, FileAccess.WRITE)
		var raw = JSON.stringify(broken)
		file.store_string(raw)
		file.close()
		var before = JSON.stringify(r.data)
		expect(not r.load_game(path).ok, "Reject corrupt field " + issue)
		expect(JSON.stringify(r.data) == before and FileAccess.get_file_as_string(path) == raw, "Rejected load leaves memory and source intact " + issue)
	var position: String = r.actor("hero").position
	r.data.tiles[position].enemies = ["boar"]
	var injured_hp := 40
	r.actor("hero").hp = injured_hp
	var b := Chess.new()
	expect(b.begin(r, {"position": position, "origin": position, "npc": "", "ambush": false}, r.card_deck()).ok,
		"Edge encounter starts")
	expect(b.commanders[Chess.PLAYER].hp == b.commanders[Chess.PLAYER].hp_max and r.actor("hero").hp == injured_hp,
		"An injured traveler starts with full combat health and keeps expedition health for settlement")
	b.commanders[Chess.PLAYER].hp -= 3
	expect(not r.save_game().ok, "No partial battle checkpoint")
	var continued = fresh()
	expect(continued.load_game().ok, "Load prebattle checkpoint")
	expect(not continued.data.pending_battle.is_empty(), "Checkpoint preserves the pending battle")
	var resumed := Chess.new()
	expect(resumed.begin(continued, continued.data.pending_battle, continued.card_deck()).ok, "Resume pending encounter")
	expect(resumed.commanders[Chess.PLAYER].hp == resumed.commanders[Chess.PLAYER].hp_max,
		"The prebattle checkpoint starts a fresh battle at full health")
	resumed.commanders[Chess.PLAYER].hp -= 3
	resumed.commanders[Chess.PLAYER].armor = 0
	resumed.commanders[Chess.ENEMY].hp = 0
	resumed._check_outcome()
	var inventory: Dictionary = continued.actor("hero").inventory.duplicate()
	var coins: int = continued.data.lamp_coins
	resumed._check_outcome()
	expect(resumed.outcome == "victory" and continued.actor("hero").inventory == inventory
		and continued.data.lamp_coins == coins, "Repeated finish cannot duplicate victory rewards")
	expect(continued.actor("hero").hp < injured_hp and continued.data.relic_effect_flags.has("last_battle_wounded_victory"),
		"Settlement records this battle's damage and wounded victory")
	var opponent: Dictionary = continued.actor("eve")
	opponent.position = position
	var duel_hp := int(Chess.enemy_definition(continued, "npc:eve", true).hp)
	opponent.hp = 1
	var next := Chess.new()
	var duel := {"position": position, "origin": position, "npc": "eve", "ambush": false}
	expect(next.begin(continued, duel, continued.card_deck()).ok, "A new encounter starts after a wounded victory")
	expect(next.commanders[Chess.PLAYER].hp == next.commanders[Chess.PLAYER].hp_max
		and next.commanders[Chess.PLAYER].armor == Chess.commander_definition(continued).armor
		and next.mana[Chess.PLAYER] == 1 and next.hands[Chess.PLAYER].size() == 3,
		"The next battle opens with full health, starting armor, mana and hand")
	expect(next.commanders[Chess.ENEMY].hp == duel_hp,
		"A wounded duel opponent opens with its normal full combat health")

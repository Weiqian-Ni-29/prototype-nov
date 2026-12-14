extends SceneTree

const Run = preload("res://scripts/domain/expedition.gd")
const Catalog = preload("res://scripts/domain/catalog.gd")
const Opening = preload("res://scripts/domain/opening_story.gd")
const Story = preload("res://scripts/domain/narrative.gd")
const Journey = preload("res://scripts/domain/journey.gd")
const Chess = preload("res://scripts/domain/chess_battle.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("execute")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		print("FAIL: ", label)
		failures += 1

func execute() -> void:
	expect(Opening.DEPARTURE.length() <= 80 and "砂港" in Opening.DEPARTURE
		and "钟心" in Opening.DEPARTURE, "The opening states the predicament and goal in one line")
	var run := Run.new()
	run.save_path = "user://test-harvest-story-%d.json" % OS.get_process_id()
	run.new_run(41, "wayfarer", true)
	var narrative := Story.new(run)
	for id in Catalog.COMPANIONS:
		expect(narrative.character_records(id).is_empty(), "Unknown profile stays hidden: " + id)
		run.data.story[id].met = true
		var records := narrative.character_records(id)
		expect(records.size() == 1 and not records[0].body.is_empty() and records[0].body.length() <= 40,
			"Each known companion gets one short story line: " + id)
	run.data.status = "won"
	expect(narrative.main_ending().title == "余夜", "An archived victory without a chosen ending uses the quiet epilogue")
	run.data.status = "exploring"
	check_saved_story_migration(run)
	check_all_map_routes()
	check_patrols()
	check_endings_and_gates()
	check_chosen_endings_with_full_side_route()
	check_failed_journey_endings()
	check_old_route_preserved()
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(run.save_path + suffix)
	print("STORY TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_saved_story_migration(run: RefCounted) -> void:
	run.data.version = 14
	run.actor("hero").name = "旧主角名"
	run.data.flags.hero_identity_revealed = true
	run.data.story.seasons.personal_choice = "god_a"
	run.data.pending_story_rewards = {"kind": "starter_deck", "source": "旧序章", "items": []}
	run.data.lamp_coins = 24
	var route: Array = run.data.journey.route.duplicate()
	var deck: Array = run.card_deck()
	expect(run.save_game().ok, "The old campaign checkpoint is writable")
	var continued := Run.new()
	expect(continued.load_game(run.save_path).ok, "The old campaign still loads")
	expect(continued.data.journey.route == route and continued.data.lamp_coins == 24 and continued.card_deck() == deck,
		"Story migration keeps route, wallet and deck")
	expect(continued.actor("hero").name == "无名客" and not continued.data.flags.has("hero_identity_revealed")
		and not continued.data.story.seasons.has("personal_choice") and continued.data.pending_story_rewards.source == "阿墨",
		"Old identity and story choices are no longer surfaced")
	expect(Journey.encounter(continued.data).scene == Journey.scene_path(0), "Resuming opens the first district")

# Resolve real battle state deterministically; these are story-flow tests, not balance tests.
func reach_stop(side_choices: Array, beacon_result: String = "victory", stop: int = Journey.STOPS - 1,
		map_id: String = Journey.DEFAULT_MAP, branch: int = -1) -> RefCounted:
	var run := Run.new()
	run.save_path = "user://harvest-route-test-%d.json" % OS.get_process_id()
	run.new_run(41, "wayfarer", true, map_id)
	while int(run.data.journey.step) < stop:
		var step: int = int(run.data.journey.step)
		var id := Journey.node_id(run.data)
		var index: int = side_choices[Journey.INTERLUDES.find(id)] if id in Journey.INTERLUDES else 0
		expect(Journey.choose(run, step, index).ok, "Story route choice is accepted: " + id)
		var entry := Journey.current(run.data)
		if entry.kind in Journey.BATTLES:
			var battle = preload("res://scripts/domain/chess_battle.gd").new()
			expect(battle.begin(run, run.data.pending_battle, run.card_deck()).ok, "Story battle begins: " + id)
			if id == "girl_reply" and beacon_result == "retreat":
				expect(battle.retreat(), "The optional beacon battle permits retreat")
			else:
				battle.commanders[1].hp = 0
				battle._check_outcome()
			run.resolve_victory_card("")
			run.data.erase("pending_victory")
		elif entry.kind == "shop":
			Journey.close_shop(run)
		run.data.erase("pending_story_rewards")
		expect(Journey.valid(run.data), "Checkpoint validates: " + id)
		var destination: String = run.data.journey.route[step + 1] if Journey.at_fork(step) else ""
		if Journey.at_fork(step) and branch >= 0:
			destination = Journey.roads(run.data.journey, Journey.chapter_index(step))[branch]
		var advanced := Journey.advance(run, step, destination)
		expect(advanced.ok, "Story route advances: " + id)
		if not advanced.ok:
			break
	return run

func check_all_map_routes() -> void:
	for map_id in Journey.MAPS.keys() + [Journey.DEFAULT_MAP]:
		for branch in 2:
			var run := reach_stop([0, 0, 0], "victory", Journey.STOPS - 1, map_id, branch)
			for chapter in Journey.CHAPTERS.size():
				var expected: String = Journey.roads(run.data.journey, chapter)[branch]
				expect(run.data.journey.route[chapter * Journey.CHAPTER_LENGTH + 1] == expected, "Recorded stop " + expected)
			expect(Journey.choose(run, Journey.STOPS - 1, 2).ok and run.load_game().ok and run.data.journey.ending == "dawn",
				"All maps preserve the full beacon thread and dawn ending: " + map_id)

func check_patrols() -> void:
	var seen := {}
	for chapter in 4:
		for index in 2:
			var place: String = Journey.OUTPOSTS[chapter][index]
			var itinerary := Run.new()
			itinerary.new_run(41,"wayfarer",true)
			var step: int = itinerary.data.journey.route.find(place)
			var run := reach_stop([1,1,1], "victory", step)
			var before: Dictionary = run.data.duplicate(true)
			var outcomes: Array = Journey.OUTCOMES[Journey.STATIONS[place][1]]
			for i in 3:
				run.data = before.duplicate(true)
				expect(Journey.choose(run, step, i).ok and Journey.current(run.data).kind == outcomes[i]
					and Journey.valid(run.data), "Declared outpost choice at " + place)
				if outcomes[i] not in Journey.BATTLES:
					continue
				var group := Journey.battle_enemies(run.data, run.data.pending_battle)
				var lead: String = group[0]
				expect(not seen.has(lead) and lead in Journey.PATROLS[chapter], "A distinct local opponent leads " + place)
				seen[lead] = true
				expect(run.load_game().ok and Journey.battle_enemies(run.data, run.data.pending_battle) == group,
					"Reload keeps " + lead)
				var battle := Chess.new()
				expect(battle.begin(run, run.data.pending_battle, run.card_deck()).ok and battle.commanders[1].enemy_art == lead,
					"Battle starts with " + lead)
				var deck: Array = battle.hands[1] + battle.piles[1]
				expect(deck.size() == Chess.ENEMY_DECK_SIZE and deck.all(func(id): return not battle.definition(id).is_empty()),
					"Every card resolves for " + lead)
				expect(battle.end_turn(), "Pass to " + lead)
				battle.enemy_turn()
				expect(battle.turn == Chess.PLAYER or not battle.outcome.is_empty(), "Opponent finishes its turn")
			remove_test_save(run.save_path)
	expect(seen.size() == 12, "All twelve patrol leaders can be challenged")

func check_endings_and_gates() -> void:
	for ending in [0, 1]:
		var run := reach_stop([1, 1, 1])
		expect(not Journey.good_ending_ready(run.data) and Journey.encounter(run.data).choices[2].disabled,
			"Skipping the girl leaves the beacon ending visibly unavailable")
		expect(not Journey.choose(run, Journey.STOPS - 1, 2).ok and Journey.current(run.data).is_empty(), "The model also rejects a locked ending")
		var file: String = run.save_path
		run.save_path += "/missing"
		expect(not Journey.choose(run, Journey.STOPS - 1, ending).ok and run.data.status == "exploring" and run.data.journey.ending == "",
			"Failed ending save rolls back both the choice and won status")
		run.save_path = file
		expect(Journey.choose(run, Journey.STOPS - 1, ending).ok and run.data.status == "won" and Journey.valid(run.data), "Both ordinary endings are reachable")
		expect(run.load_game().ok and Story.new(run).main_ending().title == ["明天照常", "余夜"][ending], "Ordinary ending survives reload")
		remove_test_save(file)
	var retreat := reach_stop([0, 0, 0], "retreat")
	expect(retreat.data.journey.side.lamp and retreat.data.journey.side.berth and not retreat.data.journey.side.reply
		and not Journey.choose(retreat, Journey.STOPS - 1, 2).ok, "Retreat preserves earlier keepsakes but earns no reply")
	retreat.data.journey.side.reply = true
	expect(not Journey.valid(retreat.data), "A forged reply without beacon victory is rejected")
	remove_test_save(retreat.save_path)
	var unearned := Run.new()
	unearned.new_run(41, "wayfarer", true)
	unearned.data.journey.side.lamp = true
	expect(not Journey.valid(unearned.data), "A keepsake cannot be injected ahead of its encounter")
	for skipped in [[1, 1, 1], [0, 1, 1], [0, 0, 1]]:
		var run := reach_stop(skipped)
		expect(not Journey.good_ending_ready(run.data), "Every skipped stage leaves the good ending locked")
		remove_test_save(run.save_path)

func check_chosen_endings_with_full_side_route() -> void:
	var run := reach_stop([0, 0, 0])
	var before: Dictionary = run.data.duplicate(true)
	var scenes: Array[String] = []
	for choice in [0, 1, 2]:
		run.data = before.duplicate(true)
		expect(Journey.choose(run, Journey.STOPS - 1, choice).ok and run.load_game().ok,
			"Every final choice remains available with all three keepsakes")
		var ending := Story.new(run).main_ending()
		expect(ending.title == ["明天照常", "余夜", "天亮以后"][choice],
			"Completing the side route does not override the explicitly chosen ending")
		expect(not ending.summary.is_empty() and not ending.text.is_empty()
			and ResourceLoader.exists("res://assets/story/%s.png" % ending.scene, "Texture2D"),
			"The selected ending has its own text, summary and loadable artwork")
		expect(ending.scene != "harvest_night" and ending.scene not in scenes,
			"Final choices do not reuse the journey backdrop or each other's artwork")
		scenes.append(ending.scene)
	remove_test_save(run.save_path)

func check_failed_journey_endings() -> void:
	var run := reach_stop([1, 1, 1], "victory", 4)
	expect(Journey.choose(run, 4, 0).ok, "The defeat test enters the first chapter boss")
	var battle = preload("res://scripts/domain/chess_battle.gd").new()
	expect(battle.begin(run, run.data.pending_battle, run.card_deck()).ok, "The actual boss battle starts")
	battle.commanders[0].hp = 0
	expect(battle._check_outcome() and battle.outcome == "defeat", "Losing the commander resolves defeat")
	expect(run.load_game().ok and run.data.status == "failed", "The defeated journey survives reload")
	var ending := Story.new(run).main_ending()
	expect(ending.title == "未投递" and ending.scene == "harvest_undelivered"
		and ending.text != run.data.flags.failure_reason and "钟" in ending.text,
		"Defeat has a harbor epilogue rather than only the mechanical failure message")
	expect(ResourceLoader.exists("res://assets/story/%s.png" % ending.scene, "Texture2D"),
		"The defeat scene is loadable")
	remove_test_save(run.save_path)
	run.new_run(41, "wayfarer", true)
	expect(Journey.abandon(run).ok and run.load_game().ok, "An abandoned journey survives reload")
	ending = Story.new(run).main_ending()
	expect(ending.title == "未投递" and "主动结束" in run.data.flags.failure_reason,
		"Abandonment retains its own cause without claiming the hero died")
	remove_test_save(run.save_path)

func check_old_route_preserved() -> void:
	var run := Run.new()
	run.save_path = "user://harvest-legacy-test-%d.json" % OS.get_process_id()
	run.new_run(41, "wayfarer", true)
	run.data.version = 17
	run.data.journey.route = ["valley", "kiln", "ridge", "quarry", "camp", "breach", "war_camp"]
	run.save_game()
	var before := FileAccess.get_file_as_string(run.save_path)
	var loaded := Run.new()
	var result := loaded.load_game(run.save_path)
	expect(not result.ok and "旧版七段" in result.message and before == FileAccess.get_file_as_string(run.save_path),
		"Legacy seven-stop saves fail clearly without changing their bytes")
	remove_test_save(run.save_path)

func remove_test_save(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)

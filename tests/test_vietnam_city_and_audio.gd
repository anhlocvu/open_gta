extends SceneTree
## Headless TDD suite for Vietnamese neighborhood venues, expanded 18-place radar, and genny WAV audio integration.
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, msg: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + msg)
	else:
		failures += 1
		push_error("FAIL: " + msg)

func frames(n: int) -> void:
	for _i in n:
		await physics_frame
		await process_frame

func run() -> void:
	var ow = load("res://scenes/main.tscn").instantiate()
	root.add_child(ow)
	current_scene = ow
	await process_frame

	ow.begin()
	await frames(4)

	# 1. Unified Places registry exposes 18 landmarks (8 original + 4 unlisted + 6 Vietnamese venues)
	var places: Array = ow.city.places_data()
	check(places.size() == 18, "City.places_data() registers all 18 landmarks")
	var expected_ids := [
		"place:gun_shop", "place:bar", "place:spray", "place:garage",
		"place:hospital", "place:station", "place:base", "place:dealership",
		"place:pier", "place:park", "place:landmark", "place:airfield",
		"place:pho", "place:cafe", "place:market", "place:pagoda",
		"place:petrol", "place:mart"
	]
	var got_ids := {}
	for p in places:
		got_ids[str(p["id"])] = true
	var all_present := true
	for eid in expected_ids:
		if not got_ids.has(eid):
			all_present = false
	check(all_present, "All 18 original, previously unlisted, and new Vietnamese place IDs are present")

	# 2. Static collision clearance for all 6 new venues + 4 newly added existing places
	var space: PhysicsDirectSpaceState3D = ow.player.get_world_3d().direct_space_state
	for p in places:
		var pos: Vector3 = p["position"]
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = pos + Vector3(0.0, 1.0, 0.0)
		pq.collision_mask = 1
		check(space.intersect_point(pq).is_empty(), "%s arrival position is clear of static building colliders" % str(p["label"]))

	# 3. Vietnamese district naming (preserving legacy Harbor Pier / Army Base / Warehouse District)
	check(ow.district_name(Vector3(0.0, 0.0, ow.city.st_zs[0] - 12.0)) == "Harbor Pier", "Waterfront keeps Harbor Pier compatibility")
	check(ow.district_name(ow.city.market_pos) == "Cho Lon Market", "Market area resolves to Cho Lon Market")
	check(ow.district_name(ow.city.pagoda_pos) == "Jade Pagoda Quarter", "Pagoda area resolves to Jade Pagoda Quarter")
	check(ow.district_name(ow.city.park_pos) == "Tao Dan Park", "Central park resolves to Tao Dan Park")

	# 4. Interactive services for all 6 new Vietnamese venues
	ow.money = 500
	ow.player.health = 40.0
	ow.player.stamina = 20.0
	ow.player.global_position = ow.city.pho_pos
	ow._try_interact()
	check(ow.money == 475 and ow.player.health >= 85.0 and ow.player.stamina >= 99.0, "Pho Saigon heals +50 HP, restores stamina, and costs $25")

	ow.player.global_position = ow.city.cafe_pos
	ow._try_interact()
	check(ow.money == 460 and ow.player.stamina_boost_remaining > 5.0, "Street Cafe costs $15 and grants iced coffee stamina boost")

	ow.player.global_position = ow.city.mart_pos
	ow.player.health = 50.0
	ow._try_interact()
	check(ow.money == 425 and ow.player.health >= 84.0, "Corner Mart costs $35 and heals +35 HP")

	ow.player.global_position = ow.city.market_pos
	var plates_before: int = ow.player.armor_plates
	ow._try_interact()
	check(ow.money == 340 and ow.player.armor_plates > plates_before, "Ben Thanh Market costs $85 and supplies tactical armor plate")

	ow.heat.report("assault", true, ow.city.bar_pos)
	ow.heat.in_sight = false
	ow.player.global_position = ow.city.pagoda_pos
	var stars_before: int = ow.heat.stars
	ow._try_interact()
	check(stars_before >= 1 and ow.heat.stars == stars_before - 1 and ow.money == 290, "Jade Pagoda blessing ($50) calms 1 wanted star when unseen")
	ow.heat.clear()

	# Petrol station vehicle quick-repair pad
	ow.player.global_position = ow.coupe.global_position + Vector3(2.0, 0.0, 0.0)
	ow._enter_vehicle(ow.coupe)
	ow.coupe.hp = 45.0
	ow.coupe.global_position = ow.city.petrol_pos + Vector3(0.0, 0.35, 0.0)
	ow.coupe.speed = 0.0
	ow.coupe.force_update_transform()
	ow._spray_cd = 0.0
	await frames(4)
	ow._check_services()
	check(ow.coupe.hp >= 99.0 and ow.money == 190, "Petrol Station pad repairs vehicle for $100")
	ow.coupe.speed = 0.0
	ow._exit_vehicle()

	# 5. Auto-Walk reaches newly added Pho Saigon cleanly
	ow.heat.clear()
	for _k in 35:
		await physics_frame
		await process_frame
		if not ow.player.locked:
			break
	ow.player.global_position = ow.city.pho_pos + Vector3(0.0, 0.0, 6.5)
	ow.player.velocity = Vector3.ZERO
	ow.a11y.radar.locked_target_id = "place:pho"
	ow.a11y.nav.target_label = "Pho Saigon"
	ow.a11y.nav.target_position = ow.city.pho_pos
	ow.a11y.nav.start_autowalk()
	for _i in 320:
		await physics_frame
		await process_frame
		if not ow.a11y.nav.autowalk_active:
			break
	check(not ow.a11y.nav.autowalk_active and ow.player.global_position.distance_to(ow.city.pho_pos) <= 2.4, "Auto-Walk arrives cleanly at Pho Saigon")

	# 6. Genny WAV assets loaded & loop-configured in A11ySpatialAudio and CityAudio
	var audio: A11ySpatialAudio = ow.a11y.audio
	check(audio.using_genny_assets(), "A11ySpatialAudio loads genny WAV assets from res://audio/")
	check(audio._wav_shot_player != null and audio._wav_shot_player.resource_path.begins_with("res://audio/"), "Shot audio comes from genny WAV file")
	check(audio._wav_siren != null and audio._wav_siren.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Siren genny WAV uses LOOP_FORWARD")
	check(audio._wav_market != null and audio._wav_pagoda != null and audio._wav_park != null, "New market, pagoda, and park genny ambience loops loaded")
	check(ow.sfx._engine_loop != null and ow.sfx._engine_loop.resource_path.begins_with("res://audio/vehicles/"), "CityAudio player engine uses genny WAV loop")

	print("VIETNAM_CITY_AUDIO: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

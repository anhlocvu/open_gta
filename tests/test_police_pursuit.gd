extends SceneTree
## Headless TDD suite for GTA-style active police pursuit, out-of-sight dispatch, obstacle/traffic recovery, and backup deployment.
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
	await frames(5)

	# 1. Crime out of police sight still dispatches police units toward crime location
	ow.heat.clear()
	var crime_pos := Vector3(ow.city.ave_xs[5], 0.15, ow.city.st_zs[6])
	ow.player.global_position = crime_pos
	ow.player.force_update_transform()
	# Move existing cops far away so _cops_can_see() is false
	for i in ow.cops.size():
		ow.cops[i].global_position = Vector3(ow.city.ave_xs[0], 0.35, ow.city.st_zs[0])
		ow.cops[i].speed = 0.0
		ow.cops[i].force_update_transform()
	await frames(2)
	ow._report("hit_ped", crime_pos)
	ow._update_wanted(0.016)
	ow._update_cops()
	check(ow.heat.stars >= 1, "Out-of-sight hit_ped raises wanted stars >= 1")
	check(ow.heat.last_seen.distance_to(crime_pos) < 1.0 and ow.heat.searching(), "WantedSystem records crime_pos and enters active search immediately")
	var any_dispatched := false
	for cop in ow.cops:
		if is_instance_valid(cop) and cop.chase_target != null:
			any_dispatched = true
	check(any_dispatched, "Police cruisers receive chase_target immediately on out-of-sight crime")

	# 2. Chasing cop actually moves toward player & closes distance (does not stand still)
	var test_cop: Vehicle = ow.cops[0]
	var cop_start := Vector3(ow.city.ave_xs[5], 0.35, ow.city.st_zs[8])
	test_cop.global_position = cop_start
	test_cop.rotation.y = 0.0
	test_cop.speed = 0.0
	test_cop.bind_graph(ow.roads)
	test_cop.force_update_transform()
	var dist_before := test_cop.global_position.distance_to(ow.player.global_position)
	var peak_spd := 0.0
	for _i in 65:
		await physics_frame
		await process_frame
		peak_spd = maxf(peak_spd, absf(test_cop.speed))
		if test_cop.global_position.distance_to(ow.player.global_position) < 8.0:
			break
	var dist_after := test_cop.global_position.distance_to(ow.player.global_position)
	check(dist_after < dist_before - 8.0 and peak_spd > 4.0, "Pursuing police car accelerates and closes distance to player (%.1f -> %.1f, peak spd %.1f)" % [dist_before, dist_after, peak_spd])

	# 3. Police car blocked by traffic/car does NOT freeze forever; steers/recovers past blocker
	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	var blocker := Vehicle.new()
	blocker.kind = Vehicle.Kind.PARKED
	ow.add_child(blocker)
	blocker.setup(Vehicle.Kind.PARKED, Vector3(ow.city.ave_xs[5], 0.35, ow.city.st_zs[7] + 10.0), PI * 0.5)
	test_cop.global_position = Vector3(ow.city.ave_xs[5], 0.35, ow.city.st_zs[7] + 16.0)
	test_cop.rotation.y = 0.0
	test_cop.speed = 0.0
	test_cop.bind_graph(ow.roads)
	test_cop.force_update_transform()
	ow.player.global_position = Vector3(ow.city.ave_xs[5], 0.15, ow.city.st_zs[5])
	ow.heat.report("shoot_cop", true, ow.player.global_position)
	ow._update_cops()
	await frames(140)
	check(test_cop.global_position.z < blocker.global_position.z + 2.0 or absf(test_cop.global_position.x - blocker.global_position.x) > 2.5, "Police car steers/recovers past blocking parked car instead of freezing")

	# 4. Chasing cop does NOT brake permanently when approaching player inside a vehicle
	ow.player.global_position = ow.coupe.global_position + Vector3(2.0, 0.0, 0.0)
	ow._enter_vehicle(ow.coupe)
	ow.coupe.global_position = Vector3(ow.city.ave_xs[6], 0.35, ow.city.st_zs[6])
	ow.coupe.speed = 0.0
	test_cop.global_position = Vector3(ow.city.ave_xs[6], 0.35, ow.city.st_zs[6] + 7.5)
	test_cop.rotation.y = 0.0
	test_cop.speed = 12.0
	ow.heat.report("ram_cop", true, ow.coupe.global_position)
	ow._update_cops()
	var ai_cmd: Vector2 = test_cop._ai_drive()
	check(ai_cmd.y > 0.0, "Cop car maintains forward pursuit throttle even when chase_target vehicle is within 9m")
	ow.coupe.speed = 0.0
	ow._exit_vehicle()

	# 5. Wrecked/distant cops trigger nearby backup spawn + >=2 stars deploys foot officer on close range
	ow.heat.clear()
	for cop in ow.cops:
		if is_instance_valid(cop):
			cop.global_position = Vector3(-400.0, 0.35, -400.0)
	ow.player.global_position = Vector3(ow.city.ave_xs[4], 0.15, ow.city.st_zs[8])
	ow.heat.report("destroy_cop", true, ow.player.global_position)
	ow.heat.report("shoot_cop", true, ow.player.global_position)
	ow._update_cops()
	await frames(4)
	var has_nearby_backup := false
	for cop in ow.cops:
		if is_instance_valid(cop) and not cop.wrecked and cop.global_position.distance_to(ow.player.global_position) <= 130.0:
			has_nearby_backup = true
			break
	check(ow.heat.stars >= 2 and has_nearby_backup, "High wanted stars spawns nearby police backup when existing cops are distant")

	print("POLICE_PURSUIT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

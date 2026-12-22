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
	test_cop.repair()
	test_cop.has_driver = true
	test_cop.ai_enabled = true
	test_cop.braking = false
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
	test_cop.repair()
	test_cop.has_driver = true
	test_cop.ai_enabled = true
	test_cop._ai_recover_t = 0.0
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

	# 6. 1-star far-range pursuit persists past 24s and redeploys cruiser within <= 95m after player relocates
	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	for i in ow.cops.size():
		if is_instance_valid(ow.cops[i]):
			ow.cops[i].global_position = Vector3(ow.city.ave_xs[0], 0.35, ow.city.st_zs[0])
			ow.cops[i].speed = 0.0
			ow.cops[i].chase_target = null
			ow.cops[i].force_update_transform()
	var initial_crime := Vector3(ow.city.ave_xs[5], 0.15, ow.city.st_zs[6])
	ow.player.global_position = initial_crime
	ow.player.force_update_transform()
	ow._report("hit_ped", initial_crime)
	check(ow.heat.stars == 1, "Single hit_ped starts at 1 star")
	# Move player far from initial_crime and simulate 24s (beyond old 18s search timeout)
	var relocated := Vector3(ow.city.ave_xs[8], 0.15, ow.city.st_zs[11])
	ow.player.global_position = relocated
	ow.player.force_update_transform()
	for _s in 25:
		ow.heat.heat = maxf(ow.heat.heat, 24.0)
		ow.heat._refresh_stars()
		ow._update_wanted(1.0)
		ow._update_cops(1.0)
	var close_pursuer := false
	for cop in ow.cops:
		if is_instance_valid(cop) and not cop.wrecked and cop.chase_target != null and cop.global_position.distance_to(relocated) <= 105.0:
			close_pursuer = true
			break
	check(close_pursuer, "1-star far-range pursuit persists past 24s and brings active pursuer within 105m")

	# 7. Civilian flee radius limited (<= 70m) so distant cars don't panic-crash across the whole map
	ow._update_civilians()
	var far_civ_fleeing := false
	var near_civ_count := 0
	var near_civ_fleeing := 0
	for node in get_nodes_in_group("vehicles"):
		var cv := node as Vehicle
		if cv == null or cv.kind != Vehicle.Kind.CIVILIAN or cv.occupied or not cv.has_driver:
			continue
		var d := cv.global_position.distance_to(relocated)
		if d > 110.0 and cv.fleeing:
			far_civ_fleeing = true
		elif d <= 60.0:
			near_civ_count += 1
			if cv.fleeing:
				near_civ_fleeing += 1
	check(not far_civ_fleeing, "Distant civilian vehicles (>110m) do not panic-flee and crash offscreen")
	if near_civ_count > 0:
		check(near_civ_fleeing > 0, "Nearby civilian vehicles (<=60m) react to wanted heat")

	# 8. 1-star close range deploys foot officer & clearing wanted ends non-base chase
	ow._foot_cop_cd = 0.0
	var close_cop: Vehicle = ow.cops[0]
	close_cop.global_position = relocated + Vector3(8.0, 0.2, 0.0)
	close_cop.wrecked = false
	close_cop.exploded = false
	close_cop.has_driver = true
	close_cop.force_update_transform()
	ow._update_cops(0.1)
	await frames(2)
	var active_foot := 0
	for node in get_nodes_in_group("foot_cops"):
		var fc := node as Pedestrian
		if fc and is_instance_valid(fc) and not fc.downed and fc.mood == Pedestrian.Mood.CHASE:
			active_foot += 1
	check(active_foot >= 1, "1-star close range cruiser deploys pursuing foot officer")
	ow.heat.clear()
	ow._update_cops(0.1)
	await frames(3)
	var lingering_temp := 0
	for node in get_nodes_in_group("foot_cops"):
		var fc := node as Pedestrian
		if fc and is_instance_valid(fc) and fc.temp_pursuit:
			lingering_temp += 1
	check(lingering_temp == 0, "Clearing wanted stars cleanly frees temporary pursuit foot officers")

	# 9. Mid-block A* pursuit advances forward instead of U-turning back to start_i (even around a corner from low speed)
	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	for cop in ow.cops:
		if is_instance_valid(cop):
			cop.repair()
			cop.has_driver = true
			cop.ai_enabled = true
			cop.braking = false
			cop.global_position = Vector3(-350.0, 0.35, -350.0)
			cop.force_update_transform()
	var north_player := Vector3(ow.city.ave_xs[6], 0.15, ow.city.st_zs[5])
	ow.player.global_position = north_player
	ow.player.force_update_transform()
	var mid_cop: Vehicle = ow.cops[0]
	var mid_start_z: float = ow.city.st_zs[7] - 14.0
	mid_cop.global_position = Vector3(ow.city.ave_xs[5], 0.35, mid_start_z)
	mid_cop.rotation.y = 0.0
	mid_cop.speed = 2.0
	mid_cop.bind_graph(ow.roads)
	mid_cop.force_update_transform()
	ow.heat.report("shoot_cop", true, north_player)
	ow._update_wanted(0.016)
	ow._update_cops(0.016)
	await frames(35)
	check(mid_cop.global_position.z < mid_start_z - 3.0, "Mid-block pursuing cruiser continues forward toward player (z %.1f -> %.1f)" % [mid_start_z, mid_cop.global_position.z])

	# 10. GTA cruiser braking + dismount on close LOS + 1-star arrest-only (no shooting)
	ow.heat.clear()
	await frames(3)
	for cop in ow.cops:
		if is_instance_valid(cop):
			cop.global_position = Vector3(-350.0, 0.35, -350.0)
			cop.force_update_transform()
	var dismount_player := Vector3(ow.city.ave_xs[6], 0.15, ow.city.st_zs[6] + 10.0)
	ow.player.global_position = dismount_player
	ow.player.health = 100.0
	ow.player.vitality.armor = 0.0
	ow.player.locked = false
	ow.player.force_update_transform()
	var dismount_cop: Vehicle = ow.cops[0]
	dismount_cop.repair()
	dismount_cop.has_driver = true
	dismount_cop.ai_enabled = true
	dismount_cop.global_position = dismount_player + Vector3(0.0, 0.2, 13.0)
	dismount_cop.rotation.y = 0.0
	dismount_cop.speed = 14.0
	dismount_cop.bind_graph(ow.roads)
	dismount_cop.force_update_transform()
	ow._foot_cop_cd = 0.0
	ow.heat.report("hit_ped", true, dismount_player)
	check(ow.heat.stars == 1, "Single witnessed hit_ped yields 1 star for arrest-only check")
	await frames(45)
	var one_star_officers := 0
	for node in get_nodes_in_group("foot_cops"):
		var fc := node as Pedestrian
		if fc and is_instance_valid(fc) and fc.temp_pursuit and not fc.downed and fc.mood == Pedestrian.Mood.CHASE:
			one_star_officers += 1
	check(not dismount_cop.has_driver and not dismount_cop.ai_enabled and absf(dismount_cop.speed) < 6.0, "Cruiser brakes to a stop and vacates driver upon dismount (has_driver=%s, speed=%.1f)" % [str(dismount_cop.has_driver), dismount_cop.speed])
	check(one_star_officers >= 1 and ow.player.health >= 99.9, "1-star dismounted officer chases to arrest without firing shots (officers=%d, hp=%.1f)" % [one_star_officers, ow.player.health])

	# 11. 2-star dismounted officer shoots on-foot player even at close range, and shoots into slow/stopped player vehicle
	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	await frames(3)
	for cop in ow.cops:
		if is_instance_valid(cop):
			cop.global_position = Vector3(-350.0, 0.35, -350.0)
			cop.force_update_transform()
	ow.player.global_position = dismount_player
	ow.player.health = 100.0
	ow.player.vitality.armor = 0.0
	ow.player.locked = false
	ow.player.force_update_transform()
	var shoot_cop: Vehicle = ow.cops[0]
	shoot_cop.repair()
	shoot_cop.has_driver = true
	shoot_cop.ai_enabled = true
	shoot_cop.global_position = dismount_player + Vector3(0.0, 0.2, 9.5)
	shoot_cop.rotation.y = 0.0
	shoot_cop.speed = 6.0
	shoot_cop.bind_graph(ow.roads)
	shoot_cop.force_update_transform()
	ow._foot_cop_cd = 0.0
	ow.heat.report("shoot_cop", true, dismount_player)
	ow.heat.report("ram_cop", true, dismount_player)
	check(ow.heat.stars >= 2, "2+ star wanted level triggers armed police response")
	await frames(75)
	check(ow.player.health < 100.0 and ow.player.health > 0.0, "2-star dismounted officer actively shoots on-foot player with fair TTK (hp=%.1f)" % ow.player.health)

	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	await frames(3)
	for cop in ow.cops:
		if is_instance_valid(cop):
			cop.global_position = Vector3(-350.0, 0.35, -350.0)
			cop.force_update_transform()
	ow.coupe.repair()
	ow.coupe.global_position = Vector3(ow.city.ave_xs[7], 0.35, ow.city.st_zs[7])
	ow.coupe.rotation.y = 0.0
	ow.coupe.speed = 0.0
	ow.coupe.force_update_transform()
	ow.player.health = 100.0
	ow.player.global_position = ow.coupe.global_position + Vector3(1.8, 0.0, 0.0)
	ow._enter_vehicle(ow.coupe)
	ow.player.locked = false
	var veh_cop: Vehicle = ow.cops[0]
	veh_cop.repair()
	veh_cop.has_driver = true
	veh_cop.ai_enabled = true
	veh_cop.global_position = ow.coupe.global_position + Vector3(0.0, 0.2, 11.0)
	veh_cop.rotation.y = 0.0
	veh_cop.speed = 5.0
	veh_cop.bind_graph(ow.roads)
	veh_cop.force_update_transform()
	ow._foot_cop_cd = 0.0
	ow.heat.report("shoot_cop", true, ow.coupe.global_position)
	ow.heat.report("ram_cop", true, ow.coupe.global_position)
	await frames(75)
	check(not veh_cop.has_driver and ow.coupe.hp < 100.0 and ow.coupe.hp > 0.0, "2-star cruiser dismounts near stopped player car and officer shoots into vehicle (has_driver=%s, coupe_hp=%.1f)" % [str(veh_cop.has_driver), ow.coupe.hp])
	ow.coupe.speed = 0.0
	ow._exit_vehicle()
	ow.heat.clear()

	# 12. Off-axis cruiser turns toward target (no inverted AI steering)
	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	await frames(3)
	for cop in ow.cops:
		if is_instance_valid(cop):
			cop.global_position = Vector3(-350.0, 0.35, -350.0)
			cop.force_update_transform()
	var turn_player := Vector3(ow.city.ave_xs[6], 0.15, ow.city.st_zs[6])
	ow.player.global_position = turn_player
	ow.player.force_update_transform()
	var offaxis_cop: Vehicle = ow.cops[0]
	offaxis_cop.repair()
	offaxis_cop.has_driver = true
	offaxis_cop.ai_enabled = true
	offaxis_cop.braking = false
	# Facing West (+PI/2) at intersection South of turn_player: target is to its RIGHT (-Z)
	offaxis_cop.global_position = Vector3(ow.city.ave_xs[6] + 12.0, 0.35, ow.city.st_zs[7])
	offaxis_cop.rotation.y = PI * 0.5
	offaxis_cop.speed = 14.0
	offaxis_cop.bind_graph(ow.roads)
	offaxis_cop.force_update_transform()
	ow.heat.report("shoot_cop", true, turn_player)
	ow._update_wanted(0.016)
	ow._update_cops(0.016)
	var steer_cmd: Vector2 = offaxis_cop._ai_drive(0.016)
	check(steer_cmd.x > 0.1, "Off-axis cruiser steers right (+x) when target is to its right (cmd.x=%.2f)" % steer_cmd.x)
	await frames(120)
	var d_offaxis := offaxis_cop.global_position.distance_to(turn_player)
	check(d_offaxis < 26.0 or not offaxis_cop.has_driver, "Off-axis cruiser completes corner turn and reaches player area (d=%.1f, has_driver=%s)" % [d_offaxis, str(offaxis_cop.has_driver)])

	# 13. Real star rank-up from distant initial cops brings an active cruiser/officer near player within 8s
	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	await frames(3)
	for i in ow.cops.size():
		if is_instance_valid(ow.cops[i]):
			ow.cops[i].repair()
			ow.cops[i].has_driver = true
			ow.cops[i].ai_enabled = true
			ow.cops[i].braking = false
			ow.cops[i].global_position = ow.city.cop_spawns[i % ow.city.cop_spawns.size()]
			ow.cops[i].speed = 0.0
			ow.cops[i].force_update_transform()
	ow.coupe.repair()
	ow.coupe.global_position = Vector3(ow.city.ave_xs[6] - 6.0, 0.35, ow.city.st_zs[8])
	ow.coupe.rotation.y = -PI * 0.5
	ow.coupe.speed = 0.0
	ow.coupe.force_update_transform()
	ow.player.global_position = ow.coupe.global_position + Vector3(1.5, 0.0, 0.0)
	ow._stolen = false
	ow._enter_vehicle(ow.coupe)
	await frames(360)
	var min_cop_dist := INF
	for cop in ow.cops:
		if is_instance_valid(cop) and not cop.wrecked and not cop.occupied:
			min_cop_dist = minf(min_cop_dist, cop.global_position.distance_to(ow.coupe.global_position))
	check(min_cop_dist <= 36.0, "Stealing coupe (2 stars) brings a police cruiser near player within 6s (min_d=%.1f)" % min_cop_dist)
	ow.coupe.speed = 0.0
	ow._exit_vehicle()

	# 14. Full 6-cop pool with wrecked & mid-range vacated cars still recycles an active cruiser near player on star increase
	if ow.phase in [ow.Phase.BUSTED, ow.Phase.WASTED]:
		ow._respawn()
	ow.heat.clear()
	await frames(3)
	var test_spot := Vector3(ow.city.ave_xs[5], 0.15, ow.city.st_zs[5])
	ow.player.global_position = test_spot
	ow.player.force_update_transform()
	while ow.cops.size() < 6:
		ow._make_cop(Vector3(ow.city.ave_xs[0], 0.35, ow.city.st_zs[0]), ow.cops.size())
	for i in ow.cops.size():
		var c: Vehicle = ow.cops[i]
		if i < 3:
			c.global_position = Vector3(ow.city.ave_xs[0], 0.35, ow.city.st_zs[0] + float(i) * 6.0)
			c.wrecked = true
			c.exploded = true
			c.ai_enabled = false
		else:
			c.repair()
			c.has_driver = false
			c.ai_enabled = false
			c.global_position = test_spot + Vector3(52.0, 0.2, float(i) * 3.0)
		c.force_update_transform()
	ow._cop_dispatch_cd = 1.5
	ow.heat.report("shoot_cop", true, test_spot)
	ow._update_wanted(0.016)
	ow._update_cops(0.016)
	var active_near := 0
	for c in ow.cops:
		if is_instance_valid(c) and not c.wrecked and not c.exploded and c.has_driver and c.global_position.distance_to(test_spot) <= 95.0:
			active_near += 1
	check(active_near >= 1, "Raising stars with wrecked/vacated 6-cop pool immediately deploys active cruiser nearby (active_near=%d)" % active_near)
	ow.heat.clear()

	print("POLICE_PURSUIT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

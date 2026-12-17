extends SceneTree
## Headless TDD suite for vehicle burning/explosion VFX+SFX and cinematic death/respawn fades.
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

	# 1. Genny audio assets loaded properly
	var audio: A11ySpatialAudio = ow.a11y.audio if (ow.a11y and ow.a11y.audio) else null
	check(audio != null, "A11ySpatialAudio is initialized")
	if audio:
		check(audio._wav_vehicle_fire != null and audio._wav_vehicle_fire.loop_mode == AudioStreamWAV.LOOP_FORWARD, "vehicle_fire_loop.wav loads as looping WAV")
		check(audio._wav_death_cinematic != null and CityAudio.peak(audio._wav_death_cinematic) > 0.2, "death_cinematic.wav loads with audible boom + breath")
		check(audio._wav_explosion != null and CityAudio.peak(audio._wav_explosion) > 0.3, "upgraded explosion.wav loads with strong peak")
		check(audio._wav_car_crash != null and CityAudio.peak(audio._wav_car_crash) > 0.2, "car_crash.wav loads cleanly")

	# 2. Vehicle burning VFX/loop + multi-layer explosion VFX + clean repair reset
	var test_car: Vehicle = ow.coupe
	test_car.global_position = ow.player.global_position + Vector3(14.0, 0.2, 0.0)
	test_car.force_update_transform()
	test_car.apply_damage(100.0)
	await frames(2)
	check(test_car.burning and not test_car.exploded, "0 HP vehicle enters burning state before explosion")
	check(ow.shot_effects.has_method("has_vehicle_fire") and ow.shot_effects.has_vehicle_fire(test_car), "Burning vehicle attaches pooled fire/smoke VFX")
	if audio:
		check(audio.has_method("is_vehicle_fire_active") and audio.is_vehicle_fire_active(test_car), "Burning vehicle plays vehicle fire audio loop")

	# Trigger explosion
	test_car.burn_timer = 0.01
	await frames(3)
	check(test_car.exploded and test_car.wrecked, "Burning vehicle explodes after countdown")
	check(ow.shot_effects.has_method("active_explosion_count") and ow.shot_effects.active_explosion_count() >= 1, "ShotEffects activates multi-layer explosion rig")
	if audio:
		check(not audio.is_vehicle_fire_active(test_car), "Active burning loop stops on explosion")

	test_car.repair()
	await frames(2)
	check(not test_car.burning and not test_car.exploded and not ow.shot_effects.has_vehicle_fire(test_car), "Vehicle.repair() clears burning, exploded, and fire/smolder VFX")

	# 3. Cinematic death -> slow fade-out + audio fade -> YOU DIED -> respawn -> fade-in + audio restore
	ow.heat.report("shoot_cop", true, ow.player.global_position)
	ow.player.health = 10.0
	Engine.time_scale = 8.0
	ow.player.take_damage(50.0)
	await frames(2)
	check(ow.phase == ow.Phase.WASTED, "Fatal damage triggers Phase.WASTED")
	check(ow.hud.has_method("death_overlay_alpha") and ow.hud.has_method("death_label_alpha"), "GameHUD exposes death overlay and YOU DIED label fade accessors")

	# Mid fade-out check (~1.1s game time)
	await create_timer(1.1).timeout
	var mid_alpha: float = ow.hud.death_overlay_alpha() if ow.hud.has_method("death_overlay_alpha") else 0.0
	var mid_audio_fade: float = float(ow.get("world_audio_fade")) if ow.get("world_audio_fade") != null else 1.0
	check(mid_alpha > 0.05 and mid_alpha < 0.99, "Death screen fades out gradually (mid alpha=%.2f)" % mid_alpha)
	check(mid_audio_fade > 0.01 and mid_audio_fade < 0.95, "World audio fades down in sync with visual fade-out (fade=%.2f)" % mid_audio_fade)

	# Full black + YOU DIED visible check (~3.0s total game time)
	await create_timer(1.9).timeout
	var dark_alpha: float = ow.hud.death_overlay_alpha() if ow.hud.has_method("death_overlay_alpha") else 0.0
	var text_alpha: float = ow.hud.death_label_alpha() if ow.hud.has_method("death_label_alpha") else 0.0
	var sfx_idx := AudioServer.get_bus_index("SFX")
	var veh_idx := AudioServer.get_bus_index("Vehicles")
	var amb_idx := AudioServer.get_bus_index("Ambience")
	var a11y_idx := AudioServer.get_bus_index("A11y")
	check(dark_alpha >= 0.95, "Death overlay reaches full black before YOU DIED card (alpha=%.2f)" % dark_alpha)
	check(text_alpha > 0.1, "YOU DIED label fades in on black screen (alpha=%.2f)" % text_alpha)
	if ow.hud.has_method("death_label_text"):
		check(ow.hud.death_label_text() == "YOU DIED", "Death text displays YOU DIED")
	if sfx_idx >= 0 and veh_idx >= 0 and amb_idx >= 0:
		check(AudioServer.get_bus_volume_db(sfx_idx) <= -50.0 and AudioServer.get_bus_volume_db(veh_idx) <= -50.0 and AudioServer.get_bus_volume_db(amb_idx) <= -50.0, "World buses (SFX, Vehicles, Ambience) fade to silence during black screen")
	if a11y_idx >= 0:
		check(not AudioServer.is_bus_mute(a11y_idx) and AudioServer.get_bus_volume_db(a11y_idx) > -30.0, "A11y bus remains audible during death fade")

	# Wait for respawn & fade-in completion (~5.5s more game time)
	var settled := false
	for _w in 60:
		await create_timer(0.15).timeout
		if ow.phase != ow.Phase.WASTED and not ow.player.locked and (ow.hud.death_overlay_alpha() if ow.hud.has_method("death_overlay_alpha") else 1.0) == 0.0 and float(ow.world_audio_fade) == 1.0:
			settled = true
			break
	Engine.time_scale = 1.0
	check(settled, "Death sequence automatically respawns and fades spawn scene back in")
	check(ow.player.global_position.distance_to(ow.city.hospital_pos) < 6.0, "Player respawns at hospital")
	check(ow.player.health == 100.0 and not ow.player.locked, "Player health restored and controls unlocked after fade-in")
	check(ow.heat.stars == 0, "Wanted heat cleared on respawn")
	if sfx_idx >= 0 and veh_idx >= 0 and amb_idx >= 0:
		check(is_equal_approx(AudioServer.get_bus_volume_db(sfx_idx), 0.0) and is_equal_approx(AudioServer.get_bus_volume_db(veh_idx), 0.0) and is_equal_approx(AudioServer.get_bus_volume_db(amb_idx), 0.0), "World audio buses restore to 0 dB after spawn fade-in")

	# 4. Direct _respawn() interruption safely resets overlay and bus volumes immediately
	ow.player.health = 5.0
	ow.player.take_damage(50.0)
	await frames(2)
	ow._respawn()
	await frames(1)
	check(ow.phase != ow.Phase.WASTED, "Direct _respawn() interrupts death sequence")
	check((ow.hud.death_overlay_alpha() if ow.hud.has_method("death_overlay_alpha") else 1.0) == 0.0, "Direct _respawn() clears black overlay immediately")
	if sfx_idx >= 0:
		check(is_equal_approx(AudioServer.get_bus_volume_db(sfx_idx), 0.0), "Direct _respawn() restores world audio bus immediately")

	print("DEATH_AND_EXPLOSION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

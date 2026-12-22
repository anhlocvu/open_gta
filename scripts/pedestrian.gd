class_name Pedestrian
extends CharacterBody3D

const Models = preload("res://scripts/models.gd")

enum Mood { WALK, WAIT, LOOK, FLEE, COWER, CHASE, DOWN }
enum WealthTier { POOR, MIDDLE, WEALTHY, RICH }

const WALK_SPEED := 1.65
const FLEE_SPEED := 5.6

var path: Array[Vector3] = []
var path_i := 0
var mood: Mood = Mood.WALK
var downed := false
var is_officer := false
var temp_pursuit := false
var vitality := HealthComponent.new()
var wealth_tier: WealthTier = WealthTier.MIDDLE
var cash_dropped := false
var loot_weapon_id: int = Arsenal.Id.NONE

var _down_t := 0.0
var _wait_t := 0.0
var _chase_fire_cd := 0.35
var _look: Node3D
var _anim: AnimationPlayer
var _flee_target := Vector3.ZERO
var _has_flee_target := false


func setup(p_path: Array[Vector3], start_i: int, slots := 6) -> void:
	path = p_path
	_has_flee_target = false
	if path.size() >= 2:
		var n := maxi(slots, 1)
		var t := (float(posmod(start_i, n)) + 0.12) / float(n)
		global_position = path[0].lerp(path[1], clampf(t, 0.04, 0.96))
		path_i = 1
	elif path.size() == 1:
		path_i = 0
		global_position = path[0]


func _ready() -> void:
	add_to_group("peds")
	if is_officer:
		add_to_group("foot_cops")
	_assign_loot_profile()
	collision_layer = 16
	collision_mask = 1 | 4 | 8
	floor_snap_length = 0.25
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.6
	col.shape = shape
	col.position.y = 0.8
	add_child(col)
	_mesh()


func _assign_loot_profile() -> void:
	var roll := randf()
	if is_officer:
		if roll < 0.50:
			wealth_tier = WealthTier.MIDDLE
		elif roll < 0.85:
			wealth_tier = WealthTier.WEALTHY
		else:
			wealth_tier = WealthTier.RICH
		var officer_weapons := [Arsenal.Id.PISTOL, Arsenal.Id.SMG, Arsenal.Id.RIFLE, Arsenal.Id.SHOTGUN]
		loot_weapon_id = int(officer_weapons[randi() % officer_weapons.size()])
	else:
		if roll < 0.45:
			wealth_tier = WealthTier.POOR
		elif roll < 0.80:
			wealth_tier = WealthTier.MIDDLE
		elif roll < 0.95:
			wealth_tier = WealthTier.WEALTHY
		else:
			wealth_tier = WealthTier.RICH


func roll_cash_drop() -> int:
	match wealth_tier:
		WealthTier.POOR:
			return randi_range(30, 350)
		WealthTier.MIDDLE:
			return randi_range(400, 3500)
		WealthTier.WEALTHY:
			return randi_range(4000, 25000)
		WealthTier.RICH:
			return randi_range(30000, 100000)
	return randi_range(30, 350)


func wealth_label() -> String:
	if is_officer:
		return "Officer"
	match wealth_tier:
		WealthTier.POOR: return "Poor civilian"
		WealthTier.MIDDLE: return "Civilian"
		WealthTier.WEALTHY: return "Wealthy civilian"
		WealthTier.RICH: return "Rich civilian"
	return "Civilian"


func knock_down() -> void:
	if downed:
		return
	downed = true
	mood = Mood.DOWN
	_down_t = 7.0 if not is_officer else 3.2
	rotation.z = 1.15
	_emit_npc_audio(true)
	_emit_loot_drop()


func _emit_loot_drop() -> void:
	if cash_dropped:
		return
	cash_dropped = true
	if not is_inside_tree():
		return
	var game := get_tree().current_scene
	if game and game.has_method("on_pedestrian_knocked_down"):
		game.on_pedestrian_knocked_down(self)

func take_damage(amount: float, region_multiplier := 1.0) -> void:
	vitality.apply_damage(amount, region_multiplier)
	if vitality.current <= 0.0:
		knock_down()
	else:
		scare(global_position - global_transform.basis.z)


func scare(from: Vector3) -> void:
	if downed:
		return
	var was_calm := mood in [Mood.WALK, Mood.WAIT, Mood.LOOK]
	if is_officer:
		mood = Mood.CHASE
		if was_calm:
			_emit_npc_audio(false)
		return
	if was_calm:
		_emit_npc_audio(false)
	if randf() < 0.28:
		mood = Mood.COWER
		_wait_t = 2.2
		return
	mood = Mood.FLEE
	var away_dir := global_position - from
	away_dir.y = 0.0
	if away_dir.length_squared() < 0.01:
		away_dir = -global_transform.basis.z
	_flee_target = global_position + away_dir.normalized() * (12.0 + randf() * 10.0)
	_flee_target.y = 0.15
	_has_flee_target = true


func _emit_npc_audio(is_down: bool) -> void:
	if not is_inside_tree():
		return
	var game := get_tree().current_scene
	if game and game.get("a11y") and game.a11y and game.a11y.get("audio"):
		game.a11y.audio.play_npc_reaction(global_position, is_down)


func _mesh() -> void:
	var skin := Models.officer_skin() if is_officer else Models.civilian_skin()
	var made := Models.instance_person(skin)
	add_child(made["root"])
	_anim = made["anim"]


func _physics_process(delta: float) -> void:
	if downed:
		_down_t -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= 24.0 * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		Models.play_move(_anim, false)
		if _down_t <= 0.0:
			vitality.reset()
			downed = false
			mood = Mood.CHASE if is_officer else Mood.WALK
			rotation.z = 0.0
		return
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	else:
		velocity.y = 0.0

	if mood == Mood.COWER or mood == Mood.WAIT or mood == Mood.LOOK:
		_wait_t -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if is_instance_valid(_look):
			var to := _look.global_position - global_position
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * delta))
		if _wait_t <= 0.0:
			mood = Mood.WALK
			_look = null
		Models.play_move(_anim, false)
		move_and_slide()
		return

	if mood == Mood.CHASE:
		var game := get_tree().current_scene
		var wanted := int(game.get_wanted()) if (game and game.has_method("get_wanted")) else 0
		if wanted <= 0:
			if temp_pursuit:
				queue_free()
				return
			mood = Mood.WALK
			velocity.x = 0.0
			velocity.z = 0.0
			Models.play_move(_anim, false)
			move_and_slide()
			return
		var ply := get_tree().get_first_node_in_group("player") as Player
		if ply:
			var active_veh: Vehicle = game.get("active_vehicle") as Vehicle if (game and ply.in_vehicle) else null
			var aim_target := active_veh.global_position if (active_veh and is_instance_valid(active_veh)) else ply.global_position
			var to := aim_target - global_position
			to.y = 0.0
			var dist := to.length()
			var shot_target := aim_target + Vector3(0.0, 0.9 if (active_veh and is_instance_valid(active_veh)) else 1.2, 0.0)
			var space_chase := get_world_3d().direct_space_state
			var has_los := WantedSystem.has_los(get_world_3d(), global_position, aim_target)
			var armed_hold := is_officer and wanted >= 2 and dist < 11.5 and has_los and not ply.locked and ply.health > 0.0
			var dir := to.normalized() if dist > 0.2 else -global_transform.basis.z
			if dist > 0.2:
				var eye := global_position + Vector3(0, 0.9, 0)
				if not armed_hold and not space_chase.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * 1.6, 1 | 4 | 8)).is_empty():
					var left_d := dir.rotated(Vector3.UP, 0.85)
					var right_d := dir.rotated(Vector3.UP, -0.85)
					var hit_l := not space_chase.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + left_d * 1.6, 1 | 4 | 8)).is_empty()
					var hit_r := not space_chase.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + right_d * 1.6, 1 | 4 | 8)).is_empty()
					if not hit_l and hit_r:
						dir = left_d
					elif not hit_r and hit_l:
						dir = right_d
					else:
						dir = left_d if (get_instance_id() % 2 == 0) else right_d
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-10.0 * delta))
			if armed_hold:
				var move_spd := 1.4 if dist > 6.5 else 0.0
				velocity.x = dir.x * move_spd
				velocity.z = dir.z * move_spd
			elif dist > 0.2:
				var chase_spd := 6.5 if wanted <= 1 else 6.1
				velocity.x = dir.x * chase_spd
				velocity.z = dir.z * chase_spd
			else:
				velocity.x = 0.0
				velocity.z = 0.0
			_chase_fire_cd = maxf(_chase_fire_cd - delta, 0.0)
			if is_officer and wanted >= 2 and dist >= 1.4 and dist < 30.0 and not ply.locked and ply.health > 0.0 and _chase_fire_cd <= 0.0 and has_los:
				_chase_fire_cd = maxf(1.45 - float(wanted) * 0.12, 0.85)
				var muzzle := global_position + Vector3(0, 1.4, 0)
				if game and game.get("shot_effects") and game.shot_effects:
					game.shot_effects.emit_shot(muzzle, shot_target)
				if game and game.get("a11y") and game.a11y:
					game.a11y.on_weapon_fired(1, muzzle, false)
				if active_veh and is_instance_valid(active_veh):
					active_veh.apply_damage(3.5 + float(wanted) * 0.7)
					if game and game.get("a11y") and game.a11y and game.a11y.get("audio"):
						game.a11y.audio.play_vehicle_hit(shot_target, false)
					if dist < 18.0:
						ply.take_damage(1.5 + float(wanted) * 0.4)
				else:
					ply.take_damage(4.5 + float(wanted) * 1.0)
		var moving_now := Vector2(velocity.x, velocity.z).length() > 0.35
		Models.play_move(_anim, moving_now, moving_now)
		move_and_slide()
		return

	var fleeing_to_target := mood == Mood.FLEE and _has_flee_target
	if not fleeing_to_target and path.is_empty():
		return
	var dest: Vector3 = _flee_target if fleeing_to_target else path[path_i % path.size()]
	var to := dest - global_position
	to.y = 0.0
	if to.length() < 1.1:
		if mood == Mood.FLEE and _has_flee_target:
			_has_flee_target = false
			mood = Mood.WALK
		elif path.size() > 0:
			path_i = (path_i + 1) % path.size()
			if mood == Mood.WALK and randf() < 0.34:
				mood = Mood.WAIT
				_wait_t = randf_range(0.8, 2.6)
				var ply := get_tree().get_first_node_in_group("player") as Node3D
				if ply and global_position.distance_to(ply.global_position) < 8.0:
					mood = Mood.LOOK
					_look = ply
	var fwd := to.normalized() if to.length() > 0.05 else Vector3.ZERO
	# Don't walk into traffic.
	var space := get_world_3d().direct_space_state
	var car := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 0.8, 0),
		global_position + Vector3(0, 0.8, 0) + fwd * 2.4,
		4 | 8
	))
	if car:
		mood = Mood.WAIT
		_wait_t = 0.7
		velocity = Vector3.ZERO
		move_and_slide()
		return
	var spd := FLEE_SPEED if mood == Mood.FLEE else WALK_SPEED
	velocity.x = fwd.x * spd
	velocity.z = fwd.z * spd
	move_and_slide()
	if fwd.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-fwd.x, -fwd.z), 1.0 - exp(-8.0 * delta))
	Models.play_move(_anim, fwd.length_squared() > 0.01, mood == Mood.FLEE)

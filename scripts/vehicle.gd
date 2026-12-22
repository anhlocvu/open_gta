class_name Vehicle
extends CharacterBody3D

const Models = preload("res://scripts/models.gd")

enum Kind { COUPE, COP, PARKED, CIVILIAN, MILITARY }

const GRAVITY := 32.0

@export var kind: Kind = Kind.COUPE

var save_id := ""
var player_owned := false
var custom_model_path := ""
var custom_display_name := ""
var custom_tint := ""
var occupied := false
var ai_enabled := false
var chase_target: Node3D
var patrol: Array[Vector3] = []
var stolen := false
var fleeing := false
var wrecked := false
var has_driver := true
var chase_slot := 0
var display_name := "Car"
var speed := 0.0
var throttle_input := 0.0
var max_speed := 22.0
var ai_max_speed := 17.5
var accel := 120.0
var brake_rate := 48.0
var coast := 8.0
var turn_rate := 1.9
var hp := 100.0
var burning := false
var burn_timer := 0.0
var exploded := false
var _damage_stage := 0
var a11y_drive_override := Vector2.ZERO
var a11y_handbrake := false
var last_impact := 0.0
var graph: RoadGraph
var node_i := 0
var next_i := 1
var prev_i := -1
var braking := false

var patrol_i := 0
var _near: Area3D
var _light_a: OmniLight3D
var _light_b: OmniLight3D
var _head_l: OmniLight3D
var _head_r: OmniLight3D
var _head_mats: Array[StandardMaterial3D] = []
var _tail_mats: Array[StandardMaterial3D] = []
var _wheels: Array[Node3D] = []
var _blink := 0.0
var _night := false
var _horn_cd := 0.0
var _screech_cd := 0.0
var _last_headlights_on := false
var _orig_mesh_mats: Dictionary = {}
var _ai_path: PackedVector3Array = PackedVector3Array()
var _ai_path_i := 0
var _ai_repath_t := 0.0
var _ai_last_dest := Vector3.ZERO
var _ai_stuck_t := 0.0
var _ai_stuck_pos := Vector3.ZERO
var _ai_recover_t := 0.0
var _ai_recover_steer := 0.0
var _ai_wait_stuck_t := 0.0
var _ai_blocked_edges: Dictionary = {}
var _ai_evade_side := 0.0


func setup(p_kind: Kind, spawn: Vector3, facing_y := 0.0) -> void:
	kind = p_kind
	_apply_kind()
	if is_inside_tree():
		global_position = spawn
		rotation.y = facing_y
	else:
		position = spawn
		rotation.y = facing_y


static func profile(p_kind: Kind) -> Dictionary:
	match p_kind:
		Kind.COUPE:
			return {"max_speed": 112.0, "ai_max_speed": 17.5, "accel": 188.0, "brake": 74.0, "coast": 6.5, "turn": 2.25, "ai": false, "driver": true}
		Kind.COP:
			return {"max_speed": 78.0, "ai_max_speed": 68.0, "accel": 150.0, "brake": 108.0, "coast": 11.0, "turn": 1.82, "ai": true, "driver": true}
		Kind.PARKED:
			return {"max_speed": 64.0, "ai_max_speed": 17.5, "accel": 112.0, "brake": 60.0, "coast": 8.0, "turn": 1.68, "ai": false, "driver": false}
		Kind.CIVILIAN:
			return {"max_speed": 56.0, "ai_max_speed": 36.0, "accel": 84.0, "brake": 46.0, "coast": 7.0, "turn": 1.5, "ai": true, "driver": true}
		_:
			return {"max_speed": 46.0, "ai_max_speed": 17.5, "accel": 48.0, "brake": 32.0, "coast": 4.0, "turn": 1.08, "ai": false, "driver": false}


func _apply_kind() -> void:
	var spec := profile(kind)
	max_speed = spec["max_speed"]
	ai_max_speed = spec["ai_max_speed"]
	accel = spec["accel"]
	brake_rate = spec["brake"]
	coast = spec["coast"]
	turn_rate = spec["turn"]
	ai_enabled = spec["ai"]
	has_driver = spec["driver"]


func _ready() -> void:
	_apply_kind()
	add_to_group("vehicles")
	add_to_group("time_sensitive")
	if kind == Kind.COP:
		add_to_group("cops")
		collision_layer = 8
	else:
		collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8 | 16
	floor_snap_length = 0.4
	motion_mode = MOTION_MODE_GROUNDED
	_build_collision()
	_build_mesh()
	_build_near()
	var clock := get_tree().get_first_node_in_group("day_night") as DayNight
	apply_time(clock.is_night if clock else false)


func apply_time(night: bool) -> void:
	_night = night
	var on := night or occupied
	_last_headlights_on = on
	if _head_l:
		_head_l.visible = on
		_head_r.visible = on
		_head_l.light_energy = 1.5 if on else 0.0
		_head_r.light_energy = 1.5 if on else 0.0
	for m in _head_mats:
		m.emission_energy_multiplier = 2.2 if on else 0.15
	for m in _tail_mats:
		m.emission_energy_multiplier = 2.8 if night else 0.8


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.78, 1.48, 4.25)
	col.shape = box
	col.position.y = 0.74
	add_child(col)


func _build_near() -> void:
	_near = Area3D.new()
	_near.collision_layer = 0
	_near.collision_mask = 2
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 3.4
	col.shape = sph
	col.position.y = 0.6
	_near.add_child(col)
	add_child(_near)


func _build_mesh() -> void:
	var spec := Models.car_for(kind, save_id)
	if custom_model_path != "":
		spec = {"path": custom_model_path, "name": custom_display_name if custom_display_name != "" else str(spec["name"])}
	display_name = spec["name"]
	var vis := Models.instance_car(spec["path"])
	add_child(vis)
	_wheels = Models.car_wheels(vis)
	if custom_tint != "" and Color.html_is_valid(custom_tint):
		Models.tint_car(vis, Color(custom_tint))
	elif kind == Kind.COUPE:
		Models.tint_car(vis, Color("e39a22"))
	elif kind == Kind.MILITARY:
		Models.tint_car(vis, Color("4a5336"))

	_head_l = _spot(Vector3(-0.5, 0.55, -2.15), Color("fff3c8"))
	_head_r = _spot(Vector3(0.5, 0.55, -2.15), Color("fff3c8"))
	_add_light_pod(Vector3(-0.55, 0.52, -2.12), Color("fff4cc"), true)
	_add_light_pod(Vector3(0.55, 0.52, -2.12), Color("fff4cc"), true)
	_add_light_pod(Vector3(-0.55, 0.52, 2.05), Color("ff3344"), false)
	_add_light_pod(Vector3(0.55, 0.52, 2.05), Color("ff3344"), false)

	if kind == Kind.COP:
		_light_a = OmniLight3D.new()
		_light_a.light_color = Color("ff3344")
		_light_a.light_energy = 2.8
		_light_a.omni_range = 9.0
		_light_a.position = Vector3(-0.32, 1.42, 0.15)
		add_child(_light_a)
		_light_b = OmniLight3D.new()
		_light_b.light_color = Color("3a66ff")
		_light_b.light_energy = 2.8
		_light_b.omni_range = 9.0
		_light_b.position = Vector3(0.32, 1.42, 0.15)
		add_child(_light_b)


func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = mat
	add_child(m)


func _add_light_pod(pos: Vector3, glow: Color, is_head: bool) -> void:
	var mat := Palette.mat(glow, 0.2, 0.15, glow, 0.2)
	if is_head:
		_head_mats.append(mat)
	else:
		_tail_mats.append(mat)
	_box(pos, Vector3(0.32, 0.14, 0.08), mat)


func _spot(pos: Vector3, color: Color) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = 1.5
	l.omni_range = 8.0
	add_child(l)
	return l


func _physics_process(delta: float) -> void:
	_horn_cd = maxf(_horn_cd - delta, 0.0)
	_screech_cd = maxf(_screech_cd - delta, 0.0)
	if global_position.y < -0.05:
		global_position.y = 0.16
		velocity.y = 0.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	var throttle := 0.0
	var steer := 0.0
	if burning and not exploded:
		burn_timer = maxf(burn_timer - delta, 0.0)
		if burn_timer <= 0.0:
			_explode()
	var manual_handbrake := false
	var auto_brake := false
	var forced_brake := kind == Kind.COP and not has_driver and not occupied
	if occupied:
		var input := _player_input()
		manual_handbrake = Input.is_action_pressed("jump") or Input.is_physical_key_pressed(KEY_SPACE)
		var pads := get_tree().get_first_node_in_group("touch") as TouchControls
		if pads and pads.handbrake:
			manual_handbrake = true
		if input.length_squared() > 0.001 or manual_handbrake:
			a11y_handbrake = false
			steer = input.x
			throttle = -input.y
		elif a11y_drive_override.length_squared() > 0.0001:
			steer = clampf(a11y_drive_override.x, -1.0, 1.0)
			throttle = clampf(a11y_drive_override.y, -1.0, 1.0)
		elif a11y_handbrake and absf(speed) <= 0.25:
			a11y_handbrake = false
		auto_brake = a11y_handbrake and not manual_handbrake
	elif ai_enabled and not forced_brake:
		a11y_handbrake = false
		var ai := _ai_drive(delta)
		steer = ai.x
		throttle = ai.y
	else:
		a11y_handbrake = false

	var cap := ai_max_speed if (ai_enabled and not occupied) else max_speed
	if fleeing and not occupied:
		cap *= 1.12
	if not occupied:
		cap *= clampf(0.4 + hp / 160.0, 0.35, 1.0)
	if wrecked or exploded:
		cap = 0.0 if exploded else cap * 0.12
		throttle = 0.0
		if exploded:
			speed = 0.0
	throttle_input = clampf(throttle, -1.0, 1.0) if (occupied or (ai_enabled and not forced_brake)) and not wrecked and not exploded else 0.0
	var handbrake := manual_handbrake or auto_brake or forced_brake
	braking = throttle < -0.05 or handbrake
	if throttle > 0.05 and not handbrake:
		var push := accel - absf(speed) * 0.16
		speed = move_toward(speed, cap * throttle, maxf(push, accel * 0.32) * delta)
	elif throttle < -0.05 and not handbrake:
		if a11y_drive_override.length_squared() > 0.0001 and speed > 1.5:
			speed = move_toward(speed, 0.0, maxf(brake_rate * 2.8, absf(speed) * 6.5) * delta)
		else:
			var rev_cap := minf(cap * 0.22, 12.0) if a11y_drive_override.length_squared() > 0.0001 else cap * 0.38
			speed = move_toward(speed, -rev_cap, brake_rate * delta)
	else:
		var stop_rate := brake_rate * 1.35
		if auto_brake:
			stop_rate = maxf(brake_rate * 2.8, absf(speed) * 6.5)
		elif forced_brake:
			stop_rate = maxf(brake_rate * 1.55, absf(speed) * 4.5)
		elif not handbrake:
			stop_rate = coast
		speed = move_toward(speed, 0.0, stop_rate * delta)

	var speed_turn := clampf(1.55 - absf(speed) / 100.0, 0.4, 1.3)
	var turn := (turn_rate * 1.5 if handbrake else turn_rate) * speed_turn
	if abs(speed) > 0.35:
		rotate_y(-steer * turn * signf(speed) * delta)

	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.001:
		forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	var slip := steer * speed * (0.18 if manual_handbrake else (0.03 if auto_brake else 0.06))
	velocity.x = forward.x * speed + right.x * slip
	velocity.z = forward.z * speed + right.z * slip
	var before := speed
	move_and_slide()
	if occupied and handbrake and absf(speed) > 14.0 and _screech_cd <= 0.0:
		_screech_cd = 0.55
		_emit_vehicle_audio(&"screech", 0.7)
	if get_slide_collision_count() > 0 and abs(before) > 10.0:
		var head_on := 0.0
		for i in get_slide_collision_count():
			head_on = maxf(head_on, (-get_slide_collision(i).get_normal()).dot(forward))
		if head_on > 0.62:
			speed *= 0.84 if occupied else 0.68
			if abs(before) > 15.0:
				_emit_vehicle_audio(&"crash", clampf(absf(before) / 50.0, 0.2, 1.0))
			if abs(before) > 22.0:
				var dmg_mult := 0.22 if occupied else (0.12 if ai_enabled else 1.4)
				apply_damage(absf(before) * dmg_mult)
				last_impact = absf(before)
		elif occupied:
			speed = maxf(speed, before * 0.97)

	for wheel in _wheels:
		wheel.rotate_x(speed * delta * 1.35)
	for m in _tail_mats:
		m.emission_energy_multiplier = 5.5 if braking else (2.4 if _night else 0.7)

	var want_lights := _night or occupied
	if want_lights != _last_headlights_on:
		apply_time(_night)

	if kind == Kind.COP and _light_a:
		var wanted := 0
		var game := get_tree().current_scene
		if game and game.has_method("get_wanted"):
			wanted = game.get_wanted()
		_blink += delta * (10.0 if wanted > 0 else 1.2)
		var on := sin(_blink) > 0.0
		_light_a.light_energy = 4.4 if on and wanted > 0 else 0.15
		_light_b.light_energy = 4.4 if (not on) and wanted > 0 else 0.15


func _player_input() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1
	var touch := get_tree().get_first_node_in_group("touch") as TouchControls
	if touch:
		v.x += touch.move.x
		if touch.gas:
			v.y -= 1
		if touch.brake:
			v.y += 1
		if abs(touch.move.y) > 0.25:
			v.y += touch.move.y
	return Vector2(clampf(v.x, -1, 1), clampf(v.y, -1, 1))


func bind_graph(g: RoadGraph) -> void:
	graph = g
	node_i = g.nearest(global_position)
	next_i = g.next_toward(node_i, global_position + (-global_transform.basis.z * 20.0))


func _ai_drive(delta := 0.016) -> Vector2:
	var dest := _ai_destination()
	var chasing := is_instance_valid(chase_target)
	if not chasing:
		_ai_path = PackedVector3Array()
		_ai_path_i = 0
		_ai_blocked_edges.clear()
	if _ai_recover_t > 0.0:
		_ai_recover_t = maxf(_ai_recover_t - delta, 0.0)
		return Vector2(_ai_recover_steer, -0.78)
	var excl: Array[RID] = [get_rid()]
	if chasing and chase_target is CollisionObject3D:
		excl.append((chase_target as CollisionObject3D).get_rid())
	if graph:
		if chasing:
			var space_chk := get_world_3d().direct_space_state
			var dist_direct := global_position.distance_to(chase_target.global_position)
			var clear_direct := dist_direct < 24.0 and RoadGraph.corridor_clear(space_chk, global_position, chase_target.global_position, 0.95, excl, 1 | 4 | 8)
			if not clear_direct:
				_ai_repath_t -= delta
				if _ai_repath_t <= 0.0 or _ai_path.is_empty() or dest.distance_to(_ai_last_dest) > 10.0:
					var res := graph.astar_path(global_position, dest, _ai_blocked_edges, space_chk, excl, "drive", 1.0)
					_ai_path = res.get("points", PackedVector3Array([dest])) as PackedVector3Array
					_ai_path_i = 0
					if _ai_path.size() >= 2:
						var p0 := Vector2(_ai_path[0].x, _ai_path[0].z)
						var p1 := Vector2(_ai_path[1].x, _ai_path[1].z)
						var cur2 := Vector2(global_position.x, global_position.z)
						var seg := p1 - p0
						var seg_len_sq := seg.length_squared()
						if seg_len_sq > 1.0 and (cur2 - p0).dot(seg) / seg_len_sq > 0.08:
							_ai_path_i = 1
					_ai_repath_t = 0.45
					_ai_last_dest = dest
				while _ai_path_i < _ai_path.size() - 1 and Vector2(global_position.x - _ai_path[_ai_path_i].x, global_position.z - _ai_path[_ai_path_i].z).length() < 8.5:
					_ai_path_i += 1
				if _ai_path_i < _ai_path.size():
					dest = _ai_path[_ai_path_i]
		else:
			if global_position.distance_to(graph.nodes[next_i]) < 6.0:
				prev_i = node_i
				node_i = next_i
				if fleeing:
					next_i = graph.next_away(node_i, dest)
				else:
					next_i = graph.next_toward(node_i, dest, prev_i)
			dest = graph.nodes[next_i]
			var ignore_light := fleeing
			if not graph.light_open(node_i, next_i, ignore_light) and global_position.distance_to(graph.nodes[next_i]) < 14.0:
				_ai_wait_stuck_t = 0.0
				return Vector2(0.0, -0.15)
	var to := dest - global_position
	to.y = 0.0
	var dist := to.length()
	var desired := to.normalized() if dist > 0.2 else -global_transform.basis.z
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()
	var angle := fwd.signed_angle_to(desired, Vector3.UP)
	# rotate_y(-steer * turn * sign(speed) * dt): positive angle (target on left) needs negative steer.
	var steer := -clampf(angle / 0.42, -1.0, 1.0)
	if chasing or fleeing:
		_ai_stuck_t += delta
		if _ai_stuck_t >= 1.1:
			var moved := _ai_stuck_pos.distance_to(global_position)
			_ai_stuck_pos = global_position
			_ai_stuck_t = 0.0
			if moved < 0.85:
				_ai_recover_t = 0.72
				# While reversing (speed < 0), positive steer rotates nose left (+yaw).
				_ai_recover_steer = 1.0 if angle >= 0.0 else -1.0
				_ai_repath_t = 0.0
				if graph and _ai_path_i > 0 and _ai_path_i < _ai_path.size():
					var a := graph.nearest(global_position)
					var b := graph.nearest(_ai_path[_ai_path_i])
					if a >= 0 and b >= 0 and a != b:
						var k := RoadGraph.edge_key(a, b)
						_ai_blocked_edges[k] = int(_ai_blocked_edges.get(k, 0)) + 1
				return Vector2(_ai_recover_steer, -0.78)
	var space := get_world_3d().direct_space_state
	var origin_wall := global_position + Vector3(0, 0.65, 0)
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_wall, origin_wall + fwd * 8.5, 1))
	var left_dir := fwd.rotated(Vector3.UP, 0.62)
	var right_dir := fwd.rotated(Vector3.UP, -0.62)
	var wall_l := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_wall, origin_wall + left_dir * 7.5, 1))
	var wall_r := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_wall, origin_wall + right_dir * 7.5, 1))
	if wall:
		if wall_l and not wall_r:
			steer = 0.95
		elif wall_r and not wall_l:
			steer = -0.95
		else:
			steer += -0.95 if angle >= 0.0 else 0.95
	var origin_car := global_position + Vector3(0, 0.72, 0)
	var right_vec := Vector3(-fwd.z, 0.0, fwd.x)
	var car := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_car, origin_car + fwd * 8.5, 4 | 8, excl))
	var car_fl := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_car - right_vec * 0.85, origin_car - right_vec * 0.85 + fwd * 6.5, 4 | 8, excl)) if chasing else {}
	var car_fr := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_car + right_vec * 0.85, origin_car + right_vec * 0.85 + fwd * 6.5, 4 | 8, excl)) if chasing else {}
	if (car or car_fl or car_fr) and not fleeing:
		if chasing:
			var car_l := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_car, origin_car + left_dir * 7.2, 1 | 4 | 8, excl))
			var car_r := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin_car, origin_car + right_dir * 7.2, 1 | 4 | 8, excl))
			if car_l.is_empty() and not car_r.is_empty():
				_ai_evade_side = -1.0
			elif car_r.is_empty() and not car_l.is_empty():
				_ai_evade_side = 1.0
			elif not car and car_fr and not car_fl:
				_ai_evade_side = -1.0
			elif not car and car_fl and not car_fr:
				_ai_evade_side = 1.0
			elif _ai_evade_side == 0.0:
				_ai_evade_side = 1.0 if (angle < -0.1 or (absf(angle) <= 0.1 and get_instance_id() % 2 == 0)) else -1.0
			var hit_dict := car if not car.is_empty() else (car_fl if not car_fl.is_empty() else car_fr)
			var hit_d := global_position.distance_to(hit_dict.get("position", global_position + fwd * 8.5))
			var bypass_thr := 0.34 if hit_d < 4.8 else 0.62
			if _horn_cd <= 0.0 and randf() < 0.2:
				_horn_cd = 3.5
				_emit_vehicle_audio(&"horn", 0.8)
			return Vector2(_ai_evade_side * 0.92, bypass_thr)
		_ai_wait_stuck_t += delta
		if _ai_wait_stuck_t > 2.2:
			_ai_wait_stuck_t = 0.0
			_ai_recover_t = 0.5
			_ai_recover_steer = 0.85
			return Vector2(0.85, -0.55)
		if _horn_cd <= 0.0 and randf() < 0.25:
			_horn_cd = 3.5
			_emit_vehicle_audio(&"horn", 0.8)
		return Vector2(steer * 0.3, -0.2)
	_ai_evade_side = 0.0
	_ai_wait_stuck_t = 0.0
	var throttle := 0.96 if dist > 10.0 else (0.72 if chasing else 0.45)
	if chasing and dist < 3.4 and not (chase_target is Vehicle):
		throttle = 0.45
	if chasing and not (chase_target is Player or chase_target is Vehicle or chase_target is Aircraft) and dist < 3.5:
		steer *= 0.55
		throttle = 0.45
	if absf(angle) > 0.38:
		throttle *= lerpf(1.0, 0.30, clampf((absf(angle) - 0.38) / 0.95, 0.0, 1.0))
	if chasing and _ai_path.size() >= 2 and _ai_path_i < _ai_path.size() - 1 and dist < 24.0:
		var next_seg := _ai_path[_ai_path_i + 1] - _ai_path[_ai_path_i]
		next_seg.y = 0.0
		if next_seg.length_squared() > 1.0:
			var corner_ang := absf(desired.signed_angle_to(next_seg.normalized(), Vector3.UP))
			if corner_ang > 0.45:
				throttle = minf(throttle, lerpf(0.75, 0.34, clampf((corner_ang - 0.45) / 1.1, 0.0, 1.0)))
	if wall and absf(speed) > 16.0:
		throttle = minf(throttle, 0.25)
	return Vector2(clampf(steer, -1, 1), throttle)


func _ai_destination() -> Vector3:
	if fleeing:
		var ply := get_tree().get_first_node_in_group("player") as Node3D
		if ply:
			return global_position + (global_position - ply.global_position).normalized() * 24.0
	if is_instance_valid(chase_target):
		var lead := Vector3.ZERO
		if chase_target is CharacterBody3D:
			lead = (chase_target as CharacterBody3D).velocity * 0.45
		var d_now := global_position.distance_to(chase_target.global_position)
		var flank := Vector3.ZERO
		if chase_slot > 0 and d_now > 16.0:
			var side := 1.0 if chase_slot % 2 == 0 else -1.0
			flank = chase_target.global_transform.basis.x * (side * minf(2.0 + float(chase_slot) * 1.4, 6.0))
		return chase_target.global_position + lead + flank
	if patrol.size() == 0:
		return global_position
	return patrol[patrol_i % patrol.size()]


func eject_driver() -> Pedestrian:
	if not has_driver:
		return null
	var parent := get_parent()
	if parent == null:
		return null
	has_driver = false
	var ped := Pedestrian.new()
	ped.is_officer = kind == Kind.COP
	parent.add_child(ped)
	ped.global_position = global_position + global_transform.basis.x * 1.9 + Vector3(0, 0.1, 0)
	ped.scare(global_position)
	return ped


func apply_damage(amount: float) -> void:
	if exploded or amount <= 0.0:
		return
	hp = clampf(hp - amount, 0.0, 100.0)
	if hp <= 0.0:
		wrecked = true
		if not burning:
			_start_burning()
		elif amount >= 25.0:
			burn_timer = minf(burn_timer, 0.15)
	elif hp <= 25.0 and _damage_stage < 2:
		_damage_stage = 2
		_notify_damage_stage(2)
	elif hp <= 50.0 and _damage_stage < 1:
		_damage_stage = 1
		_notify_damage_stage(1)


func _start_burning() -> void:
	burning = true
	burn_timer = 1.8
	a11y_drive_override = Vector2.ZERO
	if is_inside_tree():
		var game := get_tree().current_scene
		if game and game.has_method("on_vehicle_burning"):
			game.on_vehicle_burning(self)


func _explode() -> void:
	if exploded:
		return
	exploded = true
	burning = false
	wrecked = true
	ai_enabled = false
	a11y_drive_override = Vector2.ZERO
	a11y_handbrake = false
	speed = 0.0
	velocity = Vector3.ZERO
	_char_vehicle_visuals()
	if is_inside_tree():
		var game := get_tree().current_scene
		if game and game.has_method("on_vehicle_exploded"):
			game.on_vehicle_exploded(self)
		else:
			occupied = false
			_apply_explosion_aoe(get_tree(), global_position)
	else:
		occupied = false


func _apply_explosion_aoe(tree: SceneTree, blast_pos: Vector3) -> void:
	for node in tree.get_nodes_in_group("peds"):
		var ped := node as Pedestrian
		if ped and is_instance_valid(ped) and not ped.downed and blast_pos.distance_to(ped.global_position) <= 9.5:
			ped.knock_down()
	for node in tree.get_nodes_in_group("vehicles"):
		var other := node as Vehicle
		if other == null or other == self or not is_instance_valid(other) or other.exploded:
			continue
		var d := blast_pos.distance_to(other.global_position)
		if d <= 8.5:
			other.apply_damage(lerpf(80.0, 30.0, d / 8.5))


func _char_vehicle_visuals() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi:
			var iid := mi.get_instance_id()
			if not _orig_mesh_mats.has(iid):
				_orig_mesh_mats[iid] = mi.material_override
			mi.material_override = Palette.mat(Color("1a1818"), 0.15, 0.92)
	if _head_l:
		_head_l.visible = false
	if _head_r:
		_head_r.visible = false
	if _light_a:
		_light_a.light_energy = 0.0
	if _light_b:
		_light_b.light_energy = 0.0


func _notify_damage_stage(stage: int) -> void:
	if not is_inside_tree():
		return
	var game := get_tree().current_scene
	if game and game.has_method("on_vehicle_damage_stage"):
		game.on_vehicle_damage_stage(self, stage)


func repair() -> void:
	if not _orig_mesh_mats.is_empty():
		for node in find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi and _orig_mesh_mats.has(mi.get_instance_id()):
				mi.material_override = _orig_mesh_mats[mi.get_instance_id()]
	hp = 100.0
	wrecked = false
	burning = false
	burn_timer = 0.0
	exploded = false
	_damage_stage = 0
	if is_inside_tree():
		var game := get_tree().current_scene
		if game and game.has_method("on_vehicle_repaired"):
			game.on_vehicle_repaired(self)
	apply_time(_night)


func to_save_dict() -> Dictionary:
	return {
		"id": save_id,
		"kind": int(kind),
		"player_owned": player_owned,
		"custom_model_path": custom_model_path,
		"custom_display_name": custom_display_name,
		"custom_tint": custom_tint,
		"pos": SaveManager.vec3_to_array(global_position),
		"rot_y": rotation.y,
		"hp": hp,
		"stolen": stolen,
		"wrecked": wrecked,
		"burning": burning,
		"burn_timer": burn_timer,
		"exploded": exploded,
		"ai_enabled": ai_enabled,
		"has_driver": has_driver,
		"fleeing": fleeing,
		"patrol_i": patrol_i,
		"node_i": node_i,
		"next_i": next_i,
		"prev_i": prev_i,
		"chase_slot": chase_slot,
	}


func apply_save_dict(d: Dictionary) -> void:
	repair()
	var pos := SaveManager.array_to_vec3(d.get("pos"), global_position)
	pos.y = maxf(pos.y, 0.15)
	if is_inside_tree():
		global_position = pos
	else:
		position = pos
	rotation.y = SaveManager.safe_angle(d.get("rot_y"), rotation.y)
	speed = 0.0
	velocity = Vector3.ZERO
	throttle_input = 0.0
	a11y_drive_override = Vector2.ZERO
	a11y_handbrake = false
	occupied = false
	chase_target = null
	last_impact = 0.0
	player_owned = bool(d.get("player_owned", false))
	hp = SaveManager.safe_float(d.get("hp"), 100.0, 0.0, 100.0)
	stolen = bool(d.get("stolen", false))
	wrecked = bool(d.get("wrecked", false))
	burning = bool(d.get("burning", false))
	burn_timer = SaveManager.safe_float(d.get("burn_timer"), 0.0, 0.0, 10.0)
	exploded = bool(d.get("exploded", false))
	has_driver = bool(d.get("has_driver", kind != Kind.PARKED and kind != Kind.MILITARY))
	var allow_ai := kind == Kind.COP or kind == Kind.CIVILIAN
	ai_enabled = bool(d.get("ai_enabled", allow_ai)) and has_driver and not wrecked and not exploded and allow_ai
	fleeing = bool(d.get("fleeing", false)) and ai_enabled
	patrol_i = SaveManager.safe_int(d.get("patrol_i"), patrol_i, 0, 10000)
	var max_node := maxi(graph.nodes.size() - 1, 0) if graph else 0
	node_i = SaveManager.safe_int(d.get("node_i"), node_i, 0, max_node)
	next_i = SaveManager.safe_int(d.get("next_i"), next_i, 0, max_node)
	prev_i = SaveManager.safe_int(d.get("prev_i"), prev_i, -1, max_node)
	chase_slot = SaveManager.safe_int(d.get("chase_slot"), chase_slot, 0, 128)
	_damage_stage = 2 if hp <= 25.0 else (1 if hp <= 50.0 else 0)
	if exploded:
		ai_enabled = false
		_char_vehicle_visuals()
	if is_inside_tree():
		force_update_transform()


func _emit_vehicle_audio(kind_name: StringName, intensity := 1.0) -> void:
	if not is_inside_tree():
		return
	var game := get_tree().current_scene
	if game and game.get("a11y") and game.a11y and game.a11y.get("audio"):
		game.a11y.audio.play_vehicle_event(kind_name, global_position, intensity)

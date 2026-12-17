class_name ShotEffects
extends Node3D
## Fixed-pool 3D VFX manager: bullet tracers, multi-layer explosions, and vehicle burning/smolder effects.

const CAPACITY := 12
const EXPLOSION_POOL := 4
const FIRE_POOL := 6
const EXPLOSION_DURATION := 1.15

var _slots: Array[Node3D] = []
var _life: Array[float] = []
var _impact_life: Array[float] = []
var _cursor := 0

var _exp_slots: Array[Dictionary] = []
var _exp_cursor := 0
var _fire_slots: Array[Dictionary] = []
var _fire_cursor := 0

var _spark_mesh: QuadMesh
var _smoke_mesh: QuadMesh
var _flame_mesh: QuadMesh
var _spark_mat: ParticleProcessMaterial
var _smoke_mat: ParticleProcessMaterial
var _fire_flame_mat: ParticleProcessMaterial
var _fire_smoke_mat: ParticleProcessMaterial


func _ready() -> void:
	_build_shot_pool()


func prewarm_vfx() -> void:
	_ensure_explosion_pool()
	_ensure_fire_pool()


func _build_shot_pool() -> void:
	var tracer_material := StandardMaterial3D.new()
	tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer_material.albedo_color = Color("fff2c0")
	var geometry := BoxMesh.new()
	geometry.size = Vector3(0.018, 0.018, 1.0)
	var flash_geometry := SphereMesh.new()
	flash_geometry.radius = 0.07
	flash_geometry.height = 0.14
	for _i in CAPACITY:
		var slot := Node3D.new()
		var tracer := MeshInstance3D.new()
		tracer.mesh = geometry
		tracer.material_override = tracer_material
		slot.add_child(tracer)
		var flash := MeshInstance3D.new()
		flash.mesh = flash_geometry
		flash.material_override = tracer_material
		slot.add_child(flash)
		var impact := MeshInstance3D.new()
		impact.mesh = flash_geometry
		impact.material_override = tracer_material
		impact.scale = Vector3.ONE * 0.5
		slot.add_child(impact)
		add_child(slot)
		slot.visible = false
		_slots.append(slot)
		_life.append(0.0)
		_impact_life.append(0.0)


func _make_particle_quad(size_xy: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size_xy, size_xy)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.no_depth_test = false
	q.material = mat
	return q


func _make_color_ramp(colors: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = colors
	g.offsets = offsets
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


func _ensure_explosion_pool() -> void:
	if not _exp_slots.is_empty():
		return
	if _smoke_mesh == null:
		_smoke_mesh = _make_particle_quad(1.9)
	_spark_mesh = _make_particle_quad(0.32)

	_spark_mat = ParticleProcessMaterial.new()
	_spark_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_spark_mat.emission_sphere_radius = 1.2
	_spark_mat.direction = Vector3(0.0, 1.0, 0.0)
	_spark_mat.spread = 85.0
	_spark_mat.initial_velocity_min = 9.0
	_spark_mat.initial_velocity_max = 20.0
	_spark_mat.gravity = Vector3(0.0, -18.0, 0.0)
	_spark_mat.damping_min = 1.5
	_spark_mat.damping_max = 3.5
	_spark_mat.scale_min = 0.6
	_spark_mat.scale_max = 1.6
	_spark_mat.color_ramp = _make_color_ramp(
		PackedColorArray([Color(1.0, 0.96, 0.72, 1.0), Color(1.0, 0.45, 0.08, 0.95), Color(0.25, 0.12, 0.06, 0.0)]),
		PackedFloat32Array([0.0, 0.35, 1.0])
	)

	_smoke_mat = ParticleProcessMaterial.new()
	_smoke_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_smoke_mat.emission_sphere_radius = 1.8
	_smoke_mat.direction = Vector3(0.0, 1.0, 0.0)
	_smoke_mat.spread = 52.0
	_smoke_mat.initial_velocity_min = 3.0
	_smoke_mat.initial_velocity_max = 8.5
	_smoke_mat.gravity = Vector3(0.0, 1.8, 0.0)
	_smoke_mat.damping_min = 2.0
	_smoke_mat.damping_max = 4.0
	_smoke_mat.scale_min = 1.2
	_smoke_mat.scale_max = 3.2
	_smoke_mat.color_ramp = _make_color_ramp(
		PackedColorArray([Color(1.0, 0.52, 0.14, 0.85), Color(0.16, 0.15, 0.15, 0.82), Color(0.10, 0.10, 0.10, 0.0)]),
		PackedFloat32Array([0.0, 0.25, 1.0])
	)

	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = 1.0
	ball_mesh.height = 2.0
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.78
	ring_mesh.outer_radius = 1.0

	for _i in EXPLOSION_POOL:
		var root := Node3D.new()
		root.visible = false
		add_child(root)

		var core := MeshInstance3D.new()
		core.mesh = ball_mesh
		var core_mat := StandardMaterial3D.new()
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		core_mat.albedo_color = Color(1.0, 0.95, 0.72, 0.95)
		core.material_override = core_mat
		root.add_child(core)

		var fireball := MeshInstance3D.new()
		fireball.mesh = ball_mesh
		var fire_mat := StandardMaterial3D.new()
		fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fire_mat.albedo_color = Color(1.0, 0.42, 0.08, 0.88)
		fireball.material_override = fire_mat
		root.add_child(fireball)

		var shockwave := MeshInstance3D.new()
		shockwave.mesh = ring_mesh
		var ring_mat := StandardMaterial3D.new()
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.albedo_color = Color(1.0, 0.78, 0.42, 0.78)
		shockwave.material_override = ring_mat
		root.add_child(shockwave)

		var light := OmniLight3D.new()
		light.light_color = Color("ff7b24")
		light.omni_range = 24.0
		light.light_energy = 0.0
		root.add_child(light)

		var sparks := GPUParticles3D.new()
		sparks.amount = 42
		sparks.lifetime = 0.85
		sparks.one_shot = true
		sparks.explosiveness = 0.95
		sparks.local_coords = false
		sparks.emitting = false
		sparks.visibility_aabb = AABB(Vector3(-18, -8, -18), Vector3(36, 28, 36))
		sparks.process_material = _spark_mat
		sparks.draw_pass_1 = _spark_mesh
		root.add_child(sparks)

		var smoke := GPUParticles3D.new()
		smoke.amount = 32
		smoke.lifetime = 1.6
		smoke.one_shot = true
		smoke.explosiveness = 0.82
		smoke.local_coords = false
		smoke.emitting = false
		smoke.visibility_aabb = AABB(Vector3(-18, -4, -18), Vector3(36, 36, 36))
		smoke.process_material = _smoke_mat
		smoke.draw_pass_1 = _smoke_mesh
		root.add_child(smoke)

		_exp_slots.append({
			"root": root,
			"core": core,
			"core_mat": core_mat,
			"fireball": fireball,
			"fire_mat": fire_mat,
			"shockwave": shockwave,
			"ring_mat": ring_mat,
			"light": light,
			"sparks": sparks,
			"smoke": smoke,
			"life": 0.0,
		})


func _ensure_fire_pool() -> void:
	if not _fire_slots.is_empty():
		return
	if _smoke_mesh == null:
		_smoke_mesh = _make_particle_quad(1.9)
	_flame_mesh = _make_particle_quad(0.9)

	_fire_flame_mat = ParticleProcessMaterial.new()
	_fire_flame_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_fire_flame_mat.emission_box_extents = Vector3(0.55, 0.25, 0.75)
	_fire_flame_mat.direction = Vector3(0.0, 1.0, 0.0)
	_fire_flame_mat.spread = 22.0
	_fire_flame_mat.initial_velocity_min = 2.2
	_fire_flame_mat.initial_velocity_max = 4.4
	_fire_flame_mat.gravity = Vector3(0.0, 2.5, 0.0)
	_fire_flame_mat.scale_min = 0.7
	_fire_flame_mat.scale_max = 1.4
	_fire_flame_mat.color_ramp = _make_color_ramp(
		PackedColorArray([Color(1.0, 0.92, 0.45, 0.92), Color(1.0, 0.36, 0.06, 0.8), Color(0.2, 0.05, 0.02, 0.0)]),
		PackedFloat32Array([0.0, 0.45, 1.0])
	)

	_fire_smoke_mat = ParticleProcessMaterial.new()
	_fire_smoke_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_fire_smoke_mat.emission_box_extents = Vector3(0.6, 0.3, 0.8)
	_fire_smoke_mat.direction = Vector3(0.0, 1.0, 0.0)
	_fire_smoke_mat.spread = 18.0
	_fire_smoke_mat.initial_velocity_min = 2.0
	_fire_smoke_mat.initial_velocity_max = 3.8
	_fire_smoke_mat.gravity = Vector3(0.0, 1.4, 0.0)
	_fire_smoke_mat.scale_min = 0.9
	_fire_smoke_mat.scale_max = 2.2
	_fire_smoke_mat.color_ramp = _make_color_ramp(
		PackedColorArray([Color(0.22, 0.21, 0.21, 0.72), Color(0.14, 0.14, 0.14, 0.45), Color(0.08, 0.08, 0.08, 0.0)]),
		PackedFloat32Array([0.0, 0.45, 1.0])
	)

	for _i in FIRE_POOL:
		var root := Node3D.new()
		root.visible = false
		add_child(root)

		var flames := GPUParticles3D.new()
		flames.amount = 24
		flames.lifetime = 0.55
		flames.local_coords = false
		flames.emitting = false
		flames.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 14, 16))
		flames.process_material = _fire_flame_mat
		flames.draw_pass_1 = _flame_mesh
		root.add_child(flames)

		var smoke := GPUParticles3D.new()
		smoke.amount = 20
		smoke.lifetime = 1.5
		smoke.local_coords = false
		smoke.emitting = false
		smoke.visibility_aabb = AABB(Vector3(-10, -2, -10), Vector3(20, 20, 20))
		smoke.process_material = _fire_smoke_mat
		smoke.draw_pass_1 = _smoke_mesh
		root.add_child(smoke)

		var light := OmniLight3D.new()
		light.light_color = Color("ff6a18")
		light.omni_range = 10.0
		light.light_energy = 0.0
		root.add_child(light)

		_fire_slots.append({
			"root": root,
			"flames": flames,
			"smoke": smoke,
			"light": light,
			"owner_id": 0,
			"mode": 0,
			"smolder_ttl": 0.0,
		})


func emit_shot(from: Vector3, to: Vector3, has_impact := false) -> void:
	if from.distance_squared_to(to) < 0.0001:
		return
	var slot := _slots[_cursor]
	var tracer := slot.get_child(0) as MeshInstance3D
	var flash := slot.get_child(1) as MeshInstance3D
	var impact := slot.get_child(2) as MeshInstance3D
	tracer.visible = true
	flash.visible = true
	flash.scale = Vector3.ONE
	impact.visible = has_impact
	impact.scale = Vector3.ONE * 0.5
	tracer.global_position = (from + to) * 0.5
	tracer.look_at(to)
	tracer.scale = Vector3(1, 1, from.distance_to(to))
	flash.global_position = from
	impact.global_position = to
	slot.visible = true
	_life[_cursor] = 0.055
	_impact_life[_cursor] = 0.18 if has_impact else 0.0
	_cursor = (_cursor + 1) % CAPACITY


func emit_explosion(pos: Vector3) -> void:
	_ensure_explosion_pool()
	if _exp_slots.is_empty():
		return
	var slot: Dictionary = _exp_slots[_exp_cursor]
	_exp_cursor = (_exp_cursor + 1) % _exp_slots.size()
	var root := slot["root"] as Node3D
	root.global_position = pos
	root.visible = true
	(slot["core"] as MeshInstance3D).scale = Vector3.ONE * 1.4
	(slot["fireball"] as MeshInstance3D).scale = Vector3.ONE * 2.0
	(slot["shockwave"] as MeshInstance3D).scale = Vector3(1.2, 0.35, 1.2)
	(slot["core_mat"] as StandardMaterial3D).albedo_color.a = 0.95
	(slot["fire_mat"] as StandardMaterial3D).albedo_color.a = 0.90
	(slot["ring_mat"] as StandardMaterial3D).albedo_color.a = 0.80
	(slot["light"] as OmniLight3D).light_energy = 11.0
	(slot["sparks"] as GPUParticles3D).global_position = pos
	(slot["sparks"] as GPUParticles3D).restart()
	(slot["smoke"] as GPUParticles3D).global_position = pos + Vector3.UP * 0.4
	(slot["smoke"] as GPUParticles3D).restart()
	slot["life"] = EXPLOSION_DURATION


func active_explosion_count() -> int:
	var n := 0
	for slot in _exp_slots:
		if float(slot["life"]) > 0.0:
			n += 1
	return n


func _find_fire_slot(owner: Node3D) -> int:
	if owner == null or not is_instance_valid(owner):
		return -1
	var oid := owner.get_instance_id()
	for i in _fire_slots.size():
		if int(_fire_slots[i]["owner_id"]) == oid and int(_fire_slots[i]["mode"]) > 0:
			return i
	return -1


func _fire_origin(owner: Node3D) -> Vector3:
	return owner.global_position + (-owner.global_transform.basis.z * 1.1) + Vector3(0.0, 0.95, 0.0)


func start_vehicle_fire(owner: Node3D) -> void:
	if owner == null or not is_instance_valid(owner):
		return
	_ensure_fire_pool()
	if _fire_slots.is_empty():
		return
	var idx := _find_fire_slot(owner)
	if idx < 0:
		for i in _fire_slots.size():
			if int(_fire_slots[i]["mode"]) == 0:
				idx = i
				break
	if idx < 0:
		idx = _fire_cursor
		_fire_cursor = (_fire_cursor + 1) % _fire_slots.size()
	var slot := _fire_slots[idx]
	var pos := _fire_origin(owner)
	slot["owner_id"] = owner.get_instance_id()
	slot["mode"] = 1
	slot["smolder_ttl"] = 0.0
	var root := slot["root"] as Node3D
	root.global_position = pos
	root.visible = true
	var flames := slot["flames"] as GPUParticles3D
	var smoke := slot["smoke"] as GPUParticles3D
	flames.emitting = true
	smoke.emitting = true
	(slot["light"] as OmniLight3D).light_energy = 2.8


func switch_fire_to_smolder(owner: Node3D, duration := 8.0) -> void:
	if owner == null or not is_instance_valid(owner) or _fire_slots.is_empty():
		return
	var idx := _find_fire_slot(owner)
	if idx < 0:
		start_vehicle_fire(owner)
		idx = _find_fire_slot(owner)
	if idx < 0:
		return
	var slot := _fire_slots[idx]
	slot["mode"] = 2
	slot["smolder_ttl"] = maxf(duration, 0.5)
	(slot["flames"] as GPUParticles3D).emitting = false
	(slot["smoke"] as GPUParticles3D).emitting = true
	(slot["light"] as OmniLight3D).light_energy = 0.0


func stop_vehicle_fire(owner: Node3D) -> void:
	var idx := _find_fire_slot(owner)
	if idx < 0:
		return
	var slot := _fire_slots[idx]
	slot["owner_id"] = 0
	slot["mode"] = 0
	slot["smolder_ttl"] = 0.0
	(slot["flames"] as GPUParticles3D).emitting = false
	(slot["smoke"] as GPUParticles3D).emitting = false
	(slot["light"] as OmniLight3D).light_energy = 0.0
	(slot["root"] as Node3D).visible = false


func has_vehicle_fire(owner: Node3D) -> bool:
	return _find_fire_slot(owner) >= 0


func _process(delta: float) -> void:
	for i in CAPACITY:
		if _life[i] > 0.0 or _impact_life[i] > 0.0:
			_life[i] = maxf(_life[i] - delta, 0.0)
			_impact_life[i] = maxf(_impact_life[i] - delta, 0.0)
			var flash := _slots[i].get_child(1) as MeshInstance3D
			var impact := _slots[i].get_child(2) as MeshInstance3D
			flash.scale = Vector3.ONE
			impact.scale = Vector3.ONE * 0.5
			_slots[i].get_child(0).visible = _life[i] > 0.0
			flash.visible = _life[i] > 0.0
			impact.visible = _impact_life[i] > 0.0
			_slots[i].visible = _life[i] > 0.0 or _impact_life[i] > 0.0

	for slot in _exp_slots:
		var life := float(slot["life"])
		if life <= 0.0:
			continue
		life = maxf(life - delta, 0.0)
		slot["life"] = life
		var u := 1.0 - (life / EXPLOSION_DURATION)
		var core := slot["core"] as MeshInstance3D
		var fireball := slot["fireball"] as MeshInstance3D
		var shockwave := slot["shockwave"] as MeshInstance3D
		var core_mat := slot["core_mat"] as StandardMaterial3D
		var fire_mat := slot["fire_mat"] as StandardMaterial3D
		var ring_mat := slot["ring_mat"] as StandardMaterial3D
		var light := slot["light"] as OmniLight3D

		var core_s := lerpf(1.4, 4.8, clampf(u * 3.0, 0.0, 1.0))
		core.scale = Vector3.ONE * core_s
		core_mat.albedo_color.a = maxf(0.0, 1.0 - u * 3.2)
		core.visible = core_mat.albedo_color.a > 0.01

		var fire_s := lerpf(2.0, 6.8, pow(clampf(u * 1.4, 0.0, 1.0), 0.55))
		fireball.scale = Vector3.ONE * fire_s
		fire_mat.albedo_color.a = maxf(0.0, 0.90 * (1.0 - clampf(u * 1.35, 0.0, 1.0)))
		fireball.visible = fire_mat.albedo_color.a > 0.01

		var ring_s := lerpf(1.2, 12.5, pow(u, 0.6))
		shockwave.scale = Vector3(ring_s, 0.25, ring_s)
		ring_mat.albedo_color.a = maxf(0.0, 0.80 * (1.0 - clampf(u * 1.9, 0.0, 1.0)))
		shockwave.visible = ring_mat.albedo_color.a > 0.01

		light.light_energy = 11.0 * pow(maxf(0.0, 1.0 - u * 1.8), 2.0)
		if life <= 0.0:
			light.light_energy = 0.0
			(slot["root"] as Node3D).visible = false

	var flicker := 2.4 + sin(float(Time.get_ticks_msec()) * 0.025) * 0.8
	for slot in _fire_slots:
		var mode := int(slot["mode"])
		if mode == 0:
			continue
		var obj := instance_from_id(int(slot["owner_id"]))
		if not (obj is Node3D) or not is_instance_valid(obj):
			slot["owner_id"] = 0
			slot["mode"] = 0
			(slot["flames"] as GPUParticles3D).emitting = false
			(slot["smoke"] as GPUParticles3D).emitting = false
			(slot["light"] as OmniLight3D).light_energy = 0.0
			(slot["root"] as Node3D).visible = false
			continue
		var root := slot["root"] as Node3D
		root.global_position = _fire_origin(obj as Node3D)
		if mode == 1:
			(slot["light"] as OmniLight3D).light_energy = flicker
		else:
			var ttl := float(slot["smolder_ttl"]) - delta
			slot["smolder_ttl"] = ttl
			if ttl <= 0.0:
				slot["owner_id"] = 0
				slot["mode"] = 0
				(slot["smoke"] as GPUParticles3D).emitting = false
				root.visible = false

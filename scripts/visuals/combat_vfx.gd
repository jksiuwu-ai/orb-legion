class_name CombatVfx
extends RefCounted

## Luminous 3D combat VFX scaled cleanly by star level (1★ subtle -> 5★ grand spectacle)
## for all player classes and enemy units in HD-2D combat.


static func _star_power(stars: int) -> float:
	var s: int = clampi(stars, 1, 5)
	return [0.70, 0.90, 1.12, 1.38, 1.68][s - 1]


static func _make_add_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


static func _spawn_light_flash(parent: Node3D, pos: Vector3, color: Color, energy: float, rng: float, dur: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = rng
	parent.add_child(light)
	var tw: Tween = light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, dur)
	tw.tween_callback(light.queue_free)


static func _spawn_burst_particles(parent: Node3D, pos: Vector3, color: Color, amount: int, speed_min: float, speed_max: float, radius: float, life: float) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = maxi(4, amount)
	p.lifetime = life
	p.spread = 180.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.gravity = Vector3(0.0, -3.2, 0.0)
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.material = _make_add_mat(color)
	p.mesh = mesh
	parent.add_child(p)
	p.emitting = true
	var tw: Tween = p.create_tween()
	tw.tween_interval(life + 0.15)
	tw.tween_callback(p.queue_free)


static func _spawn_shockwave_ring(parent: Node3D, pos: Vector3, color: Color, inner_r: float, outer_r: float, end_scale: float, dur: float) -> void:
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = inner_r
	tor.outer_radius = outer_r
	tor.rings = 24
	tor.ring_segments = 10
	ring.mesh = tor
	ring.position = pos
	ring.scale = Vector3(0.3, 0.14, 0.3)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _make_add_mat(color)
	ring.material_override = mat
	parent.add_child(ring)
	var tw: Tween = ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(end_scale, 0.1, end_scale), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(ring.queue_free)


static func play_warrior_slash(parent: Node3D, from_pos: Vector3, target_pos: Vector3, stars: int = 1) -> void:
	var s: int = clampi(stars, 1, 5)
	var p: float = _star_power(s)
	var hit_pos: Vector3 = target_pos + Vector3(0.0, 0.72, 0.0)
	var dir: Vector3 = (target_pos - from_pos).normalized()
	var blade_count: int = 1 if s <= 2 else (2 if s <= 4 else 3)

	for idx: int in range(blade_count):
		var blade := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.15 * p, 0.14 * p, 0.09)
		blade.mesh = box
		blade.position = from_pos + dir * 0.55 + Vector3(0.0, 0.72 + float(idx) * 0.08, 0.14)
		blade.rotation_degrees = Vector3(0.0, 0.0, -34.0 + float(idx) * 26.0)
		blade.scale = Vector3(0.35, 1.0, 1.0)
		var col := Color(1.0, 0.92, 0.50, 0.92) if idx % 2 == 0 else Color(0.38, 0.88, 1.0, 0.88)
		var mat := _make_add_mat(col)
		blade.material_override = mat
		parent.add_child(blade)
		var tw: Tween = blade.create_tween().set_parallel(true)
		tw.tween_property(blade, "scale", Vector3(1.45 * p, 0.28, 1.0), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
		tw.chain().tween_callback(blade.queue_free)

	if s >= 4:
		_spawn_shockwave_ring(parent, Vector3(hit_pos.x, 0.14, hit_pos.z), Color(1.0, 0.86, 0.36, 0.88), 0.42, 0.66, 1.4 * p, 0.28)
	_spawn_light_flash(parent, hit_pos, Color(1.0, 0.88, 0.45), 1.8 * p, 3.2 * p, 0.22)
	_spawn_burst_particles(parent, hit_pos, Color(1.0, 0.90, 0.52, 0.95), 6 + s * 6, 1.5, 2.8 + p * 1.4, 0.05 + p * 0.012, 0.30 + s * 0.03)


static func play_assassin_cross_slash(parent: Node3D, target_pos: Vector3, stars: int = 1) -> void:
	var s: int = clampi(stars, 1, 5)
	var p: float = _star_power(s)
	var hit_pos: Vector3 = target_pos + Vector3(0.0, 0.75, 0.15)
	var angles: Array[float] = []
	if s == 1:
		angles = [-38.0]
	elif s <= 3:
		angles = [-42.0, 42.0]
	else:
		angles = [-45.0, 45.0, 0.0, 90.0]

	for i: int in range(angles.size()):
		var blade := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.10 * p, 0.10 * p, 0.07)
		blade.mesh = box
		blade.position = hit_pos
		blade.rotation_degrees = Vector3(0.0, 0.0, angles[i])
		blade.scale = Vector3(0.25, 1.0, 1.0)
		var col := Color(0.84, 0.40, 1.0, 0.95) if i % 2 == 0 else Color(0.95, 0.97, 1.0, 0.95)
		var mat := _make_add_mat(col)
		blade.material_override = mat
		parent.add_child(blade)
		var tw: Tween = blade.create_tween().set_parallel(true)
		tw.tween_property(blade, "scale", Vector3(1.38 * p, 0.30, 1.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
		tw.chain().tween_callback(blade.queue_free)

	if s >= 5:
		_spawn_shockwave_ring(parent, Vector3(hit_pos.x, 0.16, hit_pos.z), Color(0.84, 0.42, 1.0, 0.9), 0.45, 0.70, 1.6 * p, 0.28)
	_spawn_light_flash(parent, hit_pos, Color(0.82, 0.38, 1.0), 2.0 * p, 3.0 * p, 0.20)
	_spawn_burst_particles(parent, hit_pos, Color(0.86, 0.56, 1.0, 0.95), 6 + s * 6, 1.8, 3.2 + p * 1.4, 0.048 + p * 0.01, 0.28 + s * 0.03)


static func play_skill_cast_aura(parent: Node3D, pos: Vector3, color: Color, is_ult: bool) -> void:
	var scale_mult: float = 1.65 if is_ult else 1.25
	var glow_col := Color(color.r, color.g, color.b, 0.95).lerp(Color(1.0, 0.94, 0.56, 0.95), 0.35 if is_ult else 0.15)
	_spawn_shockwave_ring(parent, Vector3(pos.x, 0.12, pos.z), glow_col, 0.42, 0.72, 1.55 * scale_mult, 0.36)
	if is_ult:
		_spawn_shockwave_ring(parent, Vector3(pos.x, 0.18, pos.z), Color(1.0, 0.92, 0.46, 0.95), 0.34, 0.58, 1.95, 0.42)
	_spawn_light_flash(parent, pos + Vector3(0.0, 0.75, 0.0), glow_col, 3.8 if is_ult else 2.5, 5.2 if is_ult else 3.8, 0.34)
	_spawn_burst_particles(parent, pos + Vector3(0.0, 0.45, 0.0), glow_col, 18 if is_ult else 10, 1.4, 3.6, 0.065, 0.38)


static func play_arrow_projectile(parent: Node3D, from_pos: Vector3, target_pos: Vector3, is_enemy: bool = false, stars: int = 1) -> void:
	var s: int = 1 if is_enemy else clampi(stars, 1, 5)
	var p: float = _star_power(s)
	var volley_count: int = 1 if (is_enemy or s <= 2) else (2 if s <= 4 else 3)

	for i: int in range(volley_count):
		var spread_z: float = (float(i) - float(volley_count - 1) * 0.5) * 0.26
		var start: Vector3 = from_pos + Vector3(0.0, 0.78, spread_z)
		var end: Vector3 = target_pos + Vector3(0.0, 0.72, spread_z * 0.3)
		_spawn_single_arrow(parent, start, end, is_enemy, p, s)


static func _spawn_single_arrow(parent: Node3D, start: Vector3, end: Vector3, is_enemy: bool, p: float, s: int) -> void:
	var col: Color = Color(1.0, 0.32, 0.26, 0.95) if is_enemy else Color(0.45, 1.0, 0.56, 0.95)
	var tip_col: Color = Color(1.0, 0.78, 0.42, 1.0) if is_enemy else Color(1.0, 0.96, 0.58, 1.0)

	var holder := Node3D.new()
	holder.position = start
	parent.add_child(holder)

	var shaft := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.82 * clampf(p, 0.75, 1.35), 0.055 * clampf(p, 0.8, 1.4), 0.055 * clampf(p, 0.8, 1.4))
	shaft.mesh = sbox
	shaft.material_override = _make_add_mat(col)
	holder.add_child(shaft)

	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.01
	cone.bottom_radius = 0.13 * clampf(p, 0.85, 1.45)
	cone.height = 0.32 * clampf(p, 0.85, 1.40)
	tip.mesh = cone
	tip.rotation_degrees.z = -90.0 if not is_enemy else 90.0
	tip.position = Vector3(-0.52 * clampf(p, 0.75, 1.35) if not is_enemy else 0.52 * clampf(p, 0.75, 1.35), 0.0, 0.0)
	tip.material_override = _make_add_mat(tip_col)
	holder.add_child(tip)

	# Dynamic arrow light + emerald/gold particle trail for player archer presence
	if not is_enemy:
		var alight := OmniLight3D.new()
		alight.light_color = tip_col
		alight.light_energy = 2.2 * clampf(p, 0.85, 1.5)
		alight.omni_range = 3.8
		holder.add_child(alight)

		var atrail := CPUParticles3D.new()
		atrail.amount = 14 + s * 4
		atrail.lifetime = 0.24
		atrail.local_coords = false
		atrail.gravity = Vector3.ZERO
		atrail.initial_velocity_min = 0.1
		atrail.initial_velocity_max = 0.5
		var tmesh := SphereMesh.new()
		tmesh.radius = 0.065 * clampf(p, 0.8, 1.35)
		tmesh.height = tmesh.radius * 2.0
		tmesh.material = _make_add_mat(col)
		atrail.mesh = tmesh
		holder.add_child(atrail)

	var d: Vector3 = end - start
	holder.rotation.y = atan2(-d.z, d.x)

	var dist: float = maxf(0.5, start.distance_to(end))
	var dur: float = clampf(dist / 13.5, 0.14, 0.34)
	var tw: Tween = holder.create_tween()
	tw.tween_property(holder, "position", end, dur).set_trans(Tween.TRANS_LINEAR)
	tw.tween_callback(func() -> void:
		if is_instance_valid(parent):
			if not is_enemy:
				_spawn_shockwave_ring(parent, Vector3(end.x, 0.18, end.z), col, 0.28, 0.46, 1.05 * clampf(p, 0.8, 1.45), 0.24)
			_spawn_light_flash(parent, end, tip_col, 2.2 * p, 3.6 * p, 0.22)
			_spawn_burst_particles(parent, end, col, 8 + s * 6, 1.6, 3.4 + p * 1.2, 0.055 + p * 0.012, 0.28 + s * 0.03)
		holder.queue_free()
	)


static func play_mage_fireball(parent: Node3D, from_pos: Vector3, target_pos: Vector3, stars: int = 1) -> void:
	var s: int = clampi(stars, 1, 5)
	var p: float = _star_power(s)
	var start: Vector3 = from_pos + Vector3(0.0, 0.92, 0.0)
	var end: Vector3 = target_pos + Vector3(0.0, 0.65, 0.0)

	var holder := Node3D.new()
	holder.position = start
	parent.add_child(holder)

	var core := MeshInstance3D.new()
	var csph := SphereMesh.new()
	csph.radius = 0.16 * p
	csph.height = 0.32 * p
	core.mesh = csph
	core.material_override = _make_add_mat(Color(1.0, 0.96, 0.68, 1.0))
	holder.add_child(core)

	var outer := MeshInstance3D.new()
	var osph := SphereMesh.new()
	osph.radius = 0.26 * p
	osph.height = 0.52 * p
	outer.mesh = osph
	outer.material_override = _make_add_mat(Color(1.0, 0.42, 0.12, 0.85))
	holder.add_child(outer)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.18)
	light.light_energy = 2.0 * p
	light.omni_range = 3.8 * p
	holder.add_child(light)

	var trail := CPUParticles3D.new()
	trail.amount = 8 + s * 5
	trail.lifetime = 0.24 + s * 0.03
	trail.local_coords = false
	trail.gravity = Vector3(0.0, 0.8, 0.0)
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.8
	var tmesh := SphereMesh.new()
	tmesh.radius = 0.065 * p
	tmesh.height = 0.13 * p
	tmesh.material = _make_add_mat(Color(1.0, 0.52, 0.15, 0.85))
	trail.mesh = tmesh
	holder.add_child(trail)

	var dist: float = maxf(0.5, start.distance_to(end))
	var dur: float = clampf(dist / 9.5, 0.18, 0.42)
	var tw: Tween = holder.create_tween()
	tw.tween_property(holder, "position", end, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(parent):
			_spawn_shockwave_ring(parent, Vector3(end.x, 0.14, end.z), Color(1.0, 0.48, 0.14, 0.95), 0.45, 0.72, 1.45 * p, 0.30 + s * 0.03)
			if s >= 3:
				_spawn_shockwave_ring(parent, Vector3(end.x, 0.18, end.z), Color(1.0, 0.90, 0.46, 0.90), 0.34, 0.54, 1.15 * p, 0.26)
			_spawn_light_flash(parent, end + Vector3(0.0, 0.35, 0.0), Color(1.0, 0.54, 0.16), 3.0 * p, 5.2 * p, 0.32 + s * 0.04)
			_spawn_burst_particles(parent, end, Color(1.0, 0.52, 0.14, 0.95), 8 + s * 7, 1.8, 3.4 + p * 1.6, 0.065 + p * 0.015, 0.34 + s * 0.04)
			if s >= 4:
				_spawn_burst_particles(parent, end, Color(1.0, 0.95, 0.58, 0.95), 6 + s * 4, 1.4, 3.2 + p, 0.055, 0.30)
		holder.queue_free()
	)


static func play_priest_heal_orb(parent: Node3D, from_pos: Vector3, target_pos: Vector3, stars: int = 1) -> void:
	var s: int = clampi(stars, 1, 5)
	var p: float = _star_power(s)
	var start: Vector3 = from_pos + Vector3(0.0, 0.92, 0.0)
	var end: Vector3 = target_pos + Vector3(0.0, 0.72, 0.0)
	var mid: Vector3 = start.lerp(end, 0.5) + Vector3(0.0, 1.25, 0.0)

	var orb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.15 * p
	sph.height = 0.30 * p
	orb.mesh = sph
	orb.position = start
	orb.material_override = _make_add_mat(Color(0.45, 1.0, 0.64, 0.95))
	parent.add_child(orb)

	var light := OmniLight3D.new()
	light.light_color = Color(0.48, 1.0, 0.66)
	light.light_energy = 1.6 * p
	light.omni_range = 3.2 * p
	orb.add_child(light)

	var tw: Tween = orb.create_tween()
	tw.tween_property(orb, "position", mid, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(orb, "position", end, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(parent):
			if s >= 3:
				_spawn_shockwave_ring(parent, Vector3(target_pos.x, 0.14, target_pos.z), Color(0.46, 1.0, 0.64, 0.9), 0.36, 0.52, 1.1 * p, 0.32)
			_spawn_light_flash(parent, end, Color(0.55, 1.0, 0.72), 1.8 * p, 3.4 * p, 0.28)
			_spawn_burst_particles(parent, end, Color(0.68, 1.0, 0.76, 0.95), 6 + s * 5, 1.0, 2.2 + p * 0.7, 0.045 + p * 0.01, 0.34 + s * 0.04)
		orb.queue_free()
	)


static func play_enemy_slash(parent: Node3D, target_pos: Vector3) -> void:
	var hit_pos: Vector3 = target_pos + Vector3(0.0, 0.68, 0.12)
	var slash := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.05, 0.12, 0.08)
	slash.mesh = box
	slash.position = hit_pos
	slash.rotation_degrees = Vector3(0.0, 0.0, 34.0)
	var mat := _make_add_mat(Color(1.0, 0.28, 0.24, 0.9))
	slash.material_override = mat
	parent.add_child(slash)
	var tw: Tween = slash.create_tween().set_parallel(true)
	tw.tween_property(slash, "scale", Vector3(1.3, 0.3, 1.0), 0.18)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.chain().tween_callback(slash.queue_free)
	_spawn_burst_particles(parent, hit_pos, Color(1.0, 0.36, 0.28, 0.9), 8, 1.4, 3.0, 0.05, 0.24)

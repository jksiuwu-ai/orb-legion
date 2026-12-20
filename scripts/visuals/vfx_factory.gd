class_name VfxFactory
extends RefCounted

## Lightweight, flashy 3D additive VFX + OmniLight3D optimized for GL Compatibility / mobile Web.

static func _make_additive_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.no_depth_test = false
	return m


static func spawn_helix_flight(
	parent: Node3D,
	start_pos: Vector3,
	end_pos: Vector3,
	main_color: Color,
	trail_color: Color,
	is_phantom_capsule: bool,
	duration: float,
	on_arrive: Callable
) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = start_pos

	# Core flying visual
	var core := MeshInstance3D.new()
	if is_phantom_capsule:
		var cap := CapsuleMesh.new()
		cap.radius = 0.24
		cap.height = 0.85
		core.mesh = cap
	else:
		var sp := SphereMesh.new()
		sp.radius = 0.22
		sp.height = 0.44
		core.mesh = sp
	core.material_override = _make_additive_mat(Color(main_color.r, main_color.g, main_color.b, 0.95))
	root.add_child(core)

	# Dynamic OmniLight3D illuminates hex tiles as it flies
	var light := OmniLight3D.new()
	light.light_color = main_color
	light.light_energy = 2.6
	light.omni_range = 4.2
	light.shadow_enabled = false
	root.add_child(light)

	# Two orbiting helix sub-nodes
	var orbit_a := MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.1
	orb_mesh.height = 0.2
	orbit_a.mesh = orb_mesh
	orbit_a.material_override = _make_additive_mat(trail_color)
	root.add_child(orbit_a)

	var orbit_b := MeshInstance3D.new()
	orbit_b.mesh = orb_mesh
	orbit_b.material_override = _make_additive_mat(Color.WHITE)
	root.add_child(orbit_b)

	var mid_pos: Vector3 = start_pos.lerp(end_pos, 0.5) + Vector3(0.0, 2.35, 0.0)
	var tw: Tween = parent.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(root):
			return
		# Quadratic Bezier arc
		var a: Vector3 = start_pos.lerp(mid_pos, t)
		var b: Vector3 = mid_pos.lerp(end_pos, t)
		var pos: Vector3 = a.lerp(b, t)
		root.global_position = pos

		# Dual helix spin
		var angle: float = t * TAU * 2.5
		var rad: float = 0.34 * sin(t * PI) + 0.12
		orbit_a.position = Vector3(cos(angle) * rad, sin(angle) * rad * 0.5, sin(angle) * rad)
		orbit_b.position = Vector3(cos(angle + PI) * rad, sin(angle + PI) * rad * 0.5, sin(angle + PI) * rad)

		# Spawn fading trail sparkles
		_spawn_trail_dot(parent, root.global_position + orbit_a.position, trail_color, 0.11)
		_spawn_trail_dot(parent, root.global_position + orbit_b.position, main_color, 0.09)
	, 0.0, 1.0, duration)
	tw.tween_callback(func() -> void:
		if is_instance_valid(root):
			root.queue_free()
		on_arrive.call()
	)


static func _spawn_trail_dot(parent: Node3D, world_pos: Vector3, col: Color, radius: float) -> void:
	var dot := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	dot.mesh = sm
	var mat := _make_additive_mat(Color(col.r, col.g, col.b, 0.72))
	dot.material_override = mat
	parent.add_child(dot)
	dot.global_position = world_pos

	var tw: Tween = dot.create_tween().set_parallel(true)
	tw.tween_property(dot, "scale", Vector3.ONE * 0.1, 0.22)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tw.chain().tween_callback(dot.queue_free)


static func spawn_star_up_burst(parent: Node3D, ground_pos: Vector3) -> void:
	var gold := Color(1.0, 0.85, 0.22, 0.95)
	var warm_white := Color(1.0, 0.97, 0.82, 0.95)

	_spawn_pulse_light(parent, ground_pos + Vector3(0.0, 1.1, 0.0), gold, 4.5, 5.5, 0.55)
	_spawn_magic_hex_circle(parent, ground_pos + Vector3(0.0, 0.08, 0.0), gold, 1.25, 0.6)
	_spawn_shockwave_ring(parent, ground_pos + Vector3(0.0, 0.09, 0.0), warm_white, 1.65, 0.38)
	_spawn_shockwave_ring(parent, ground_pos + Vector3(0.0, 0.11, 0.0), gold, 2.05, 0.56)
	_spawn_holy_pillar(parent, ground_pos + Vector3(0.0, 2.6, 0.0), gold, 0.58, 5.2, 0.5)
	_spawn_cross_flare(parent, ground_pos + Vector3(0.0, 0.95, 0.0), warm_white, 1.8, 0.34)
	_spawn_rising_sparks(parent, ground_pos + Vector3(0.0, 0.2, 0.0), gold, 14, 0.62)


static func spawn_buff_burst(parent: Node3D, ground_pos: Vector3) -> void:
	var emerald := Color(0.22, 0.98, 0.62, 0.95)
	_spawn_pulse_light(parent, ground_pos + Vector3(0.0, 0.9, 0.0), emerald, 2.8, 3.8, 0.42)
	_spawn_rising_up_arrows(parent, ground_pos + Vector3(0.0, 0.4, 0.0), emerald, 5, 0.62)


static func spawn_emerald_arrow_volley(
	parent: Node3D,
	start_pos: Vector3,
	target_actor: UnitActor,
	on_arrive: Callable
) -> void:
	var emerald := Color(0.22, 0.98, 0.62, 0.95)
	var bright := Color(0.82, 1.0, 0.92, 0.95)
	var volley_count: int = 3

	for i: int in range(volley_count):
		var delay: float = float(i) * 0.065
		var offset_x: float = (float(i) - 1.0) * 0.35
		var launch_pos: Vector3 = start_pos + Vector3(offset_x, float(i % 2) * 0.25, 0.0)
		var is_last: bool = (i == volley_count - 1)

		var tw_delay: Tween = parent.create_tween()
		if delay > 0.0:
			tw_delay.tween_interval(delay)
		tw_delay.tween_callback(func() -> void:
			if not is_instance_valid(parent) or not is_instance_valid(target_actor):
				return
			_launch_single_emerald_arrow(parent, launch_pos, target_actor, emerald, bright, is_last, on_arrive)
		)


static func _launch_single_emerald_arrow(
	parent: Node3D,
	start_pos: Vector3,
	target_actor: UnitActor,
	col: Color,
	bright: Color,
	trigger_arrive: bool,
	on_arrive: Callable
) -> void:
	var arrow := Node3D.new()
	parent.add_child(arrow)
	arrow.global_position = start_pos

	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.09, 0.09, 0.78)
	shaft.mesh = sm
	shaft.material_override = _make_additive_mat(col)
	arrow.add_child(shaft)

	var tip := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.14
	cm.height = 0.34
	cm.radial_segments = 4
	tip.mesh = cm
	tip.rotation_degrees.x = -90.0
	tip.position.z = -0.52
	tip.material_override = _make_additive_mat(bright)
	arrow.add_child(tip)

	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 1.6
	light.omni_range = 2.8
	light.shadow_enabled = false
	arrow.add_child(light)

	var end_pos: Vector3 = target_actor.global_position + Vector3(0.0, 0.85, 0.0)
	arrow.look_at(end_pos, Vector3.UP)

	var tw: Tween = arrow.create_tween()
	tw.tween_property(arrow, "global_position", end_pos, 0.22).set_trans(Tween.TRANS_LINEAR)
	tw.tween_callback(func() -> void:
		if is_instance_valid(arrow):
			arrow.queue_free()
		if trigger_arrive and is_instance_valid(target_actor) and target_actor.stats.is_alive():
			on_arrive.call()
	)


static func _spawn_rising_up_arrows(parent: Node3D, base_pos: Vector3, col: Color, count: int, dur: float) -> void:
	for i: int in range(count):
		var holder := Node3D.new()
		parent.add_child(holder)
		var ang: float = TAU * float(i) / float(count)
		var rad: float = 0.42 + float(i % 2) * 0.22
		holder.global_position = base_pos + Vector3(cos(ang) * rad, randf_range(-0.1, 0.25), sin(ang) * rad)

		var mat := _make_additive_mat(col)
		var head := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.14
		cone.height = 0.26
		cone.radial_segments = 4
		head.mesh = cone
		head.position.y = 0.18
		head.material_override = mat
		holder.add_child(head)

		var stem := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.22, 0.08)
		stem.mesh = bm
		stem.material_override = mat
		holder.add_child(stem)

		var target_pos: Vector3 = holder.global_position + Vector3(0.0, randf_range(1.25, 1.95), 0.0)
		var tw: Tween = holder.create_tween().set_parallel(true)
		tw.tween_property(holder, "global_position", target_pos, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(holder.queue_free)


static func _spawn_pulse_light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float, dur: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = energy
	light.omni_range = rng
	light.shadow_enabled = false
	parent.add_child(light)
	light.global_position = pos
	var tw: Tween = light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(light.queue_free)


static func _spawn_magic_hex_circle(parent: Node3D, pos: Vector3, col: Color, target_scale: float, dur: float) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = pos

	var outer := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.72
	tor.outer_radius = 0.82
	tor.rings = 6
	tor.ring_segments = 6
	outer.mesh = tor
	var mat := _make_additive_mat(col)
	outer.material_override = mat
	holder.add_child(outer)

	var inner := MeshInstance3D.new()
	var tor2 := TorusMesh.new()
	tor2.inner_radius = 0.44
	tor2.outer_radius = 0.50
	tor2.rings = 6
	tor2.ring_segments = 6
	inner.mesh = tor2
	inner.rotation_degrees.y = 30.0
	inner.material_override = mat
	holder.add_child(inner)

	holder.scale = Vector3.ONE * 0.25
	var tw: Tween = holder.create_tween().set_parallel(true)
	tw.tween_property(holder, "scale", Vector3(target_scale, 1.0, target_scale), dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(outer, "rotation_degrees:y", 180.0, dur)
	tw.tween_property(inner, "rotation_degrees:y", -150.0, dur)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(holder.queue_free)


static func _spawn_shockwave_ring(parent: Node3D, pos: Vector3, col: Color, end_scale: float, dur: float) -> void:
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.52
	tor.outer_radius = 0.62
	tor.rings = 20
	tor.ring_segments = 8
	ring.mesh = tor
	var mat := _make_additive_mat(col)
	ring.material_override = mat
	parent.add_child(ring)
	ring.global_position = pos
	ring.scale = Vector3(0.2, 0.3, 0.2)

	var tw: Tween = ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(end_scale, 0.2, end_scale), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(ring.queue_free)


static func _spawn_holy_pillar(parent: Node3D, pos: Vector3, col: Color, radius: float, height: float, dur: float) -> void:
	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.15
	cyl.height = height
	cyl.radial_segments = 14
	pillar.mesh = cyl
	var mat := _make_additive_mat(Color(col.r, col.g, col.b, 0.45))
	pillar.material_override = mat
	parent.add_child(pillar)
	pillar.global_position = pos
	pillar.scale = Vector3(1.2, 0.1, 1.2)

	var tw: Tween = pillar.create_tween().set_parallel(true)
	tw.tween_property(pillar, "scale", Vector3(0.35, 1.0, 0.35), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(pillar.queue_free)


static func _spawn_cross_flare(parent: Node3D, pos: Vector3, col: Color, length: float, dur: float) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	var mat := _make_additive_mat(col)

	var angles: Array[Vector3] = [
		Vector3(0, 0, 0),
		Vector3(0, 0, 90),
		Vector3(0, 90, 0),
		Vector3(0, 45, 45),
	]
	for ang: Vector3 in angles:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(length, 0.09, 0.09)
		bar.mesh = bm
		bar.rotation_degrees = ang
		bar.material_override = mat
		root.add_child(bar)

	root.scale = Vector3.ONE * 0.25
	var tw: Tween = root.create_tween().set_parallel(true)
	tw.tween_property(root, "scale", Vector3.ONE * 1.15, dur * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(root.queue_free)


static func _spawn_rising_sparks(parent: Node3D, pos: Vector3, col: Color, count: int, dur: float) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.15
	for i: int in range(count):
		var sp := MeshInstance3D.new()
		sp.mesh = sm
		var mat := _make_additive_mat(col)
		sp.material_override = mat
		parent.add_child(sp)
		var ang: float = (TAU * float(i) / float(count)) + randf_range(-0.2, 0.2)
		var rad: float = randf_range(0.25, 0.72)
		sp.global_position = pos + Vector3(cos(ang) * rad, randf_range(0.0, 0.3), sin(ang) * rad)
		var target_pos: Vector3 = sp.global_position + Vector3(cos(ang) * 0.35, randf_range(1.6, 2.8), sin(ang) * 0.35)
		var tw: Tween = sp.create_tween().set_parallel(true)
		tw.tween_property(sp, "global_position", target_pos, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "scale", Vector3.ONE * 0.15, dur)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur)
		tw.chain().tween_callback(sp.queue_free)

class_name VfxChargeFx
extends Node2D

## Pooled class-specific skill charge / wind-up VFX (GL Compatibility / WebGL2 safe).
## Every player class has a distinct silhouette, vertical anchor, motion direction, and timing:
##   - WARRIOR : Feet-level heavy magma double shockwave ring + straight upward embers (0.42s)
##   - ASSASSIN: Snappy inward-contracting violet X-cross & razor needles (0.28s)
##   - ARCHER  : Orbiting emerald wind ribbons + upward aiming arrow streak (0.38s)
##   - MAGE    : Rotating flat-perspective arcane hexagram sigil + spiraling mana orbs (0.48s)
##   - PRIEST  : Overhead halo + gentle downward-falling holy 4-point starbursts (0.50s)

signal finished(fx: VfxChargeFx)

const SHOCKWAVE_SHADER: Shader = preload("res://assets/shaders/shockwave_ring.gdshader")
const GLOW_SHADER: Shader = preload("res://assets/shaders/additive_glow.gdshader")

var _glow: Sprite2D
var _glow_mat: ShaderMaterial
var _flash_star: Sprite2D
var _ring_a: Sprite2D
var _ring_a_mat: ShaderMaterial
var _ring_b: Sprite2D
var _ring_b_mat: ShaderMaterial

# Shared geometric containers toggled per class
var _cross_lines: Array[Line2D] = []      # Assassin X-slash + inward needles
var _needle_lines: Array[Line2D] = []     # Assassin 6 inward needles
var _wind_root: Node2D                    # Archer spinning wind arcs
var _wind_arcs: Array[Line2D] = []
var _arrow_streak: Line2D                 # Archer upward aiming line
var _sigil_root: Node2D                   # Mage flat-perspective rotating hexagram
var _sigil_spin: Node2D
var _mana_orbs: Array[Sprite2D] = []
var _holy_stars: Array[Sprite2D] = []     # Priest falling starbursts
var _overhead_halo: Sprite2D              # Priest soft halo ring
var _particles: GPUParticles2D            # Shared GPU motes (direction/color configured per class)
var _particles_mat: ParticleProcessMaterial

var _active_tween: Tween = null
var _is_playing: bool = false


func _ready() -> void:
	visible = false
	_build_layers()


func _make_add_mat() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func _build_layers() -> void:
	var add_mat: CanvasItemMaterial = _make_add_mat()

	# Soft fake-glow backing
	_glow = Sprite2D.new()
	_glow.texture = VfxTextures.get_soft_glow()
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_glow_mat.set_shader_parameter("glow_tex", VfxTextures.get_soft_glow())
	_glow.material = _glow_mat
	_glow.z_index = 1
	add_child(_glow)

	# Warrior / Priest rings (using shockwave_ring.gdshader)
	_ring_a = Sprite2D.new()
	_ring_a.texture = VfxTextures.get_soft_glow()
	_ring_a_mat = ShaderMaterial.new()
	_ring_a_mat.shader = SHOCKWAVE_SHADER
	_ring_a.material = _ring_a_mat
	_ring_a.z_index = 2
	add_child(_ring_a)

	_ring_b = Sprite2D.new()
	_ring_b.texture = VfxTextures.get_soft_glow()
	_ring_b_mat = ShaderMaterial.new()
	_ring_b_mat.shader = SHOCKWAVE_SHADER
	_ring_b.material = _ring_b_mat
	_ring_b.z_index = 2
	add_child(_ring_b)

	# Shared directional particle emitter (Warrior upward embers / Priest falling motes)
	_particles = GPUParticles2D.new()
	_particles.one_shot = true
	_particles.emitting = false
	_particles.explosiveness = 0.45
	_particles.amount = 14
	_particles.lifetime = 0.44
	_particles.material = add_mat
	_particles.z_index = 5
	_particles_mat = ParticleProcessMaterial.new()
	_particles_mat.particle_flag_disable_z = true
	_particles_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_particles_mat.scale_min = 0.25
	_particles_mat.scale_max = 0.65
	var pc := Curve.new()
	pc.add_point(Vector2(0.0, 0.2))
	pc.add_point(Vector2(0.22, 1.15))
	pc.add_point(Vector2(1.0, 0.0))
	var pct := CurveTexture.new()
	pct.curve = pc
	_particles_mat.scale_curve = pct
	_particles.process_material = _particles_mat
	add_child(_particles)

	# Assassin: 2 crisp X-cross lines
	for _i in range(2):
		var ln := Line2D.new()
		ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ln.end_cap_mode = Line2D.LINE_CAP_ROUND
		ln.material = add_mat
		ln.z_index = 6
		ln.visible = false
		add_child(ln)
		_cross_lines.append(ln)

	# Assassin: 6 inward-contracting razor needles
	for _i in range(6):
		var nd := Line2D.new()
		nd.begin_cap_mode = Line2D.LINE_CAP_ROUND
		nd.end_cap_mode = Line2D.LINE_CAP_NONE
		var wc := Curve.new()
		wc.add_point(Vector2(0.0, 0.1))
		wc.add_point(Vector2(0.75, 1.0))
		wc.add_point(Vector2(1.0, 0.35))
		nd.width_curve = wc
		nd.material = add_mat
		nd.z_index = 6
		nd.visible = false
		add_child(nd)
		_needle_lines.append(nd)

	# Archer: 2 orbiting emerald wind ribbons + 1 upward aiming arrow line
	_wind_root = Node2D.new()
	_wind_root.z_index = 4
	_wind_root.visible = false
	add_child(_wind_root)
	for i in range(2):
		var arc := Line2D.new()
		arc.width = 5.5
		arc.begin_cap_mode = Line2D.LINE_CAP_ROUND
		arc.end_cap_mode = Line2D.LINE_CAP_ROUND
		var aw := Curve.new()
		aw.add_point(Vector2(0.0, 0.0))
		aw.add_point(Vector2(0.55, 1.0))
		aw.add_point(Vector2(1.0, 0.15))
		arc.width_curve = aw
		var pts := PackedVector2Array()
		var base_ang: float = float(i) * PI
		for step in range(13):
			var a: float = base_ang + (float(step) / 12.0) * 1.95
			pts.append(Vector2(cos(a), sin(a) * 0.62) * 56.0)
		arc.points = pts
		arc.material = add_mat
		_wind_root.add_child(arc)
		_wind_arcs.append(arc)

	_arrow_streak = Line2D.new()
	_arrow_streak.width = 6.0
	_arrow_streak.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_arrow_streak.end_cap_mode = Line2D.LINE_CAP_ROUND
	var arw := Curve.new()
	arw.add_point(Vector2(0.0, 0.05))
	arw.add_point(Vector2(0.8, 1.0))
	arw.add_point(Vector2(1.0, 0.15))
	_arrow_streak.width_curve = arw
	_arrow_streak.material = add_mat
	_arrow_streak.z_index = 5
	_arrow_streak.visible = false
	add_child(_arrow_streak)

	# Mage: Rotating flat-perspective arcane hexagram sigil + 4 spiraling mana orbs
	_sigil_root = Node2D.new()
	_sigil_root.position = Vector2(0.0, 26.0)
	_sigil_root.scale = Vector2(1.0, 0.44) # perspective squash onto hex floor
	_sigil_root.z_index = 2
	_sigil_root.visible = false
	add_child(_sigil_root)

	_sigil_spin = Node2D.new()
	_sigil_root.add_child(_sigil_spin)

	# Outer circle + inner circle
	_sigil_spin.add_child(_make_circle_line(64.0, 3.8, 32, add_mat))
	_sigil_spin.add_child(_make_circle_line(48.0, 2.2, 24, add_mat))
	# Two opposing equilateral triangles forming a crisp hexagram
	_sigil_spin.add_child(_make_polygon_line(60.0, 3, 0.0, 3.2, add_mat))
	_sigil_spin.add_child(_make_polygon_line(60.0, 3, PI, 3.2, add_mat))

	for _i in range(4):
		var orb := Sprite2D.new()
		orb.texture = VfxTextures.get_starburst()
		orb.material = add_mat
		orb.z_index = 6
		orb.visible = false
		add_child(orb)
		_mana_orbs.append(orb)

	# Priest: soft overhead halo + 4 falling 4-point holy starbursts
	_overhead_halo = Sprite2D.new()
	_overhead_halo.texture = VfxTextures.get_soft_glow()
	_overhead_halo.material = add_mat
	_overhead_halo.position = Vector2(0.0, -56.0)
	_overhead_halo.scale = Vector2(1.15, 0.34)
	_overhead_halo.z_index = 3
	_overhead_halo.visible = false
	add_child(_overhead_halo)

	for _i in range(4):
		var hs := Sprite2D.new()
		hs.texture = VfxTextures.get_starburst()
		hs.material = add_mat
		hs.z_index = 6
		hs.visible = false
		add_child(hs)
		_holy_stars.append(hs)

	# Peak center flash starburst
	_flash_star = Sprite2D.new()
	_flash_star.texture = VfxTextures.get_starburst()
	_flash_star.material = add_mat
	_flash_star.z_index = 7
	_flash_star.visible = false
	add_child(_flash_star)


func _make_circle_line(radius: float, w: float, segs: int, mat: Material) -> Line2D:
	var ln := Line2D.new()
	ln.width = w
	ln.closed = true
	ln.material = mat
	var pts := PackedVector2Array()
	for i in range(segs):
		var a: float = (float(i) / float(segs)) * TAU
		pts.append(Vector2(cos(a), sin(a)) * radius)
	ln.points = pts
	return ln


func _make_polygon_line(radius: float, sides: int, angle_off: float, w: float, mat: Material) -> Line2D:
	var ln := Line2D.new()
	ln.width = w
	ln.closed = true
	ln.material = mat
	var pts := PackedVector2Array()
	for i in range(sides):
		var a: float = angle_off + (float(i) / float(sides)) * TAU - PI * 0.5
		pts.append(Vector2(cos(a), sin(a)) * radius)
	ln.points = pts
	return ln


func _hide_all() -> void:
	_glow.visible = false
	_flash_star.visible = false
	_ring_a.visible = false
	_ring_b.visible = false
	_particles.emitting = false
	_particles.visible = false
	for ln: Line2D in _cross_lines:
		ln.visible = false
	for nd: Line2D in _needle_lines:
		nd.visible = false
	_wind_root.visible = false
	_arrow_streak.visible = false
	_sigil_root.visible = false
	for orb: Sprite2D in _mana_orbs:
		orb.visible = false
	_overhead_halo.visible = false
	for hs: Sprite2D in _holy_stars:
		hs.visible = false


func play(cls_type: GameConstants.ClassType, screen_pos: Vector2, scale_mult: float = 1.0) -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_hide_all()
	_is_playing = true
	visible = true
	global_position = screen_pos

	var s: float = maxf(0.45, scale_mult)
	_active_tween = create_tween()
	_active_tween.set_ignore_time_scale(true)

	match cls_type:
		GameConstants.ClassType.WARRIOR:
			_play_warrior(s)
		GameConstants.ClassType.ASSASSIN:
			_play_assassin(s)
		GameConstants.ClassType.ARCHER:
			_play_archer(s)
		GameConstants.ClassType.MAGE:
			_play_mage(s)
		GameConstants.ClassType.PRIEST:
			_play_priest(s)
		_:
			_play_warrior(s)


func _set_glow(col: Color, offset: Vector2, start_scale: Vector2, end_scale: Vector2, start_op: float, dur: float) -> void:
	_glow.visible = true
	_glow.position = offset
	_glow.scale = start_scale
	_glow_mat.set_shader_parameter("glow_color", col)
	_glow_mat.set_shader_parameter("brightness", 1.28)
	_glow_mat.set_shader_parameter("opacity", start_op)
	_active_tween.parallel().tween_property(_glow, "scale", end_scale, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_method(func(val: float) -> void:
		_glow_mat.set_shader_parameter("opacity", val)
	, start_op, 0.0, dur)


func _set_flash(col: Color, offset: Vector2, peak_scale: float, delay: float, dur: float) -> void:
	_flash_star.visible = true
	_flash_star.position = offset
	_flash_star.rotation = randf_range(-0.2, 0.2)
	_flash_star.scale = Vector2.ONE * (0.25 * peak_scale)
	_flash_star.modulate = Color(col.r, col.g, col.b, 0.0)
	_active_tween.parallel().tween_property(_flash_star, "modulate:a", 0.95, 0.035).set_delay(delay)
	_active_tween.parallel().tween_property(_flash_star, "scale", Vector2.ONE * peak_scale, dur * 0.55).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_flash_star, "modulate:a", 0.0, dur * 0.55).set_delay(delay + 0.04)


func _play_warrior(s: float) -> void:
	# Amber Gold-Orange: heavy ground double shockwave ring + straight upward magma embers (0.42s)
	var main_c := Color(1.0, 0.58, 0.16, 1.0)
	var core_c := Color(1.0, 0.96, 0.80, 1.0)
	var dur: float = 0.42

	_set_glow(main_c, Vector2(0.0, 22.0), Vector2(0.85 * s, 0.38 * s), Vector2(1.75 * s, 0.72 * s), 0.72, dur)

	_ring_a.visible = true
	_ring_a.position = Vector2(0.0, 26.0)
	_ring_a.scale = Vector2(1.85 * s, 0.68 * s)
	_ring_a_mat.set_shader_parameter("ring_color", main_c)
	_ring_a_mat.set_shader_parameter("core_color", core_c)
	_ring_a_mat.set_shader_parameter("thickness", 0.16)
	_ring_a_mat.set_shader_parameter("progress", 0.0)
	_active_tween.parallel().tween_method(func(val: float) -> void:
		_ring_a_mat.set_shader_parameter("progress", val)
	, 0.0, 1.0, dur * 0.85).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_ring_b.visible = true
	_ring_b.position = Vector2(0.0, 26.0)
	_ring_b.scale = Vector2(1.30 * s, 0.48 * s)
	_ring_b_mat.set_shader_parameter("ring_color", Color(1.0, 0.36, 0.08, 1.0))
	_ring_b_mat.set_shader_parameter("core_color", core_c)
	_ring_b_mat.set_shader_parameter("thickness", 0.14)
	_ring_b_mat.set_shader_parameter("progress", 0.0)
	_active_tween.parallel().tween_method(func(val: float) -> void:
		_ring_b_mat.set_shader_parameter("progress", val)
	, 0.0, 1.0, dur * 0.72).set_delay(0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Straight upward blasting ember streaks
	_particles.visible = true
	_particles.position = Vector2(0.0, 24.0)
	_particles.texture = VfxTextures.get_spark()
	_particles.amount = 14
	_particles.lifetime = 0.38
	_particles_mat.emission_box_extents = Vector3(36.0 * s, 6.0, 1.0)
	_particles_mat.direction = Vector3(0.0, -1.0, 0.0)
	_particles_mat.spread = 18.0
	_particles_mat.initial_velocity_min = 180.0
	_particles_mat.initial_velocity_max = 310.0
	_particles_mat.damping_min = 240.0
	_particles_mat.damping_max = 360.0
	_particles_mat.gravity = Vector3(0.0, -20.0, 0.0)
	_particles_mat.color_ramp = _make_ramp(core_c, main_c, Color(0.9, 0.2, 0.05, 0.0))
	_particles.restart()
	_particles.emitting = true

	_set_flash(core_c, Vector2(0.0, 6.0), 1.35 * s, 0.14, 0.16)
	_schedule_finish(dur + 0.10)


func _play_assassin(s: float) -> void:
	# Shadow Violet-Magenta: ultra-fast inward X-cross & razor needle convergence (0.28s)
	var main_c := Color(0.78, 0.24, 1.0, 1.0)
	var core_c := Color(1.0, 0.90, 1.0, 1.0)
	var dur: float = 0.28

	_set_glow(main_c, Vector2.ZERO, Vector2(1.25 * s, 1.25 * s), Vector2(0.28 * s, 0.28 * s), 0.60, dur)

	# 2 razor-thin X-cross lines snapping tight across chest
	var angles: Array[float] = [-0.72, 0.72]
	for i in range(2):
		var ln: Line2D = _cross_lines[i]
		ln.visible = true
		ln.clear_points()
		var dir: Vector2 = Vector2.from_angle(angles[i])
		var half_len: float = 54.0 * s
		ln.add_point(-dir * half_len)
		ln.add_point(Vector2.ZERO)
		ln.add_point(dir * half_len)
		ln.width = 9.0 * s
		ln.gradient = _make_line_grad(Color(main_c.r, main_c.g, main_c.b, 0.0), core_c, Color(main_c.r, main_c.g, main_c.b, 0.0))
		ln.modulate.a = 0.0
		ln.scale = Vector2.ONE * 1.45
		var d: float = float(i) * 0.035
		_active_tween.parallel().tween_property(ln, "modulate:a", 1.0, 0.04).set_delay(d)
		_active_tween.parallel().tween_property(ln, "scale", Vector2.ONE * 0.42, 0.16).set_delay(d).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_active_tween.parallel().tween_property(ln, "width", 1.2, 0.18).set_delay(d + 0.03)
		_active_tween.parallel().tween_property(ln, "modulate:a", 0.0, 0.09).set_delay(d + 0.12)

	# 6 razor needles converging INWARD toward center
	for i in range(_needle_lines.size()):
		var nd: Line2D = _needle_lines[i]
		nd.visible = true
		nd.clear_points()
		var ang: float = (float(i) / float(_needle_lines.size())) * TAU + 0.25
		var dvec: Vector2 = Vector2.from_angle(ang)
		nd.add_point(dvec * (82.0 * s))
		nd.add_point(dvec * (44.0 * s))
		nd.width = 4.2 * s
		nd.gradient = _make_line_grad(Color(main_c.r, main_c.g, main_c.b, 0.0), main_c, core_c)
		nd.position = Vector2.ZERO
		nd.modulate.a = 1.0
		var shift: Vector2 = -dvec * (48.0 * s)
		_active_tween.parallel().tween_property(nd, "position", shift, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		_active_tween.parallel().tween_property(nd, "modulate:a", 0.0, 0.08).set_delay(0.14)

	_set_flash(core_c, Vector2.ZERO, 1.05 * s, 0.13, 0.13)
	_schedule_finish(dur + 0.06)


func _play_archer(s: float) -> void:
	# Emerald Wind Green: spinning wind ribbons converging + vertical upward aiming arrow streak (0.38s)
	var main_c := Color(0.24, 0.96, 0.55, 1.0)
	var core_c := Color(0.94, 1.0, 0.92, 1.0)
	var dur: float = 0.38

	_set_glow(main_c, Vector2(0.0, -4.0), Vector2(0.95 * s, 0.85 * s), Vector2(0.45 * s, 0.45 * s), 0.55, dur)

	_wind_root.visible = true
	_wind_root.position = Vector2(0.0, 2.0)
	_wind_root.rotation = 0.0
	_wind_root.scale = Vector2.ONE * (1.28 * s)
	_wind_root.modulate.a = 0.0
	for arc: Line2D in _wind_arcs:
		arc.gradient = _make_line_grad(Color(main_c.r, main_c.g, main_c.b, 0.0), main_c, core_c)
	_active_tween.parallel().tween_property(_wind_root, "modulate:a", 0.95, 0.06)
	_active_tween.parallel().tween_property(_wind_root, "rotation", 3.1, dur * 0.92).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_wind_root, "scale", Vector2.ONE * (0.40 * s), dur * 0.88).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_active_tween.parallel().tween_property(_wind_root, "modulate:a", 0.0, 0.12).set_delay(dur * 0.68)

	# Upward aiming emerald arrow streak shooting straight above the bow
	_arrow_streak.visible = true
	_arrow_streak.clear_points()
	_arrow_streak.add_point(Vector2(0.0, 18.0 * s))
	_arrow_streak.add_point(Vector2(0.0, -76.0 * s))
	_arrow_streak.gradient = _make_line_grad(Color(main_c.r, main_c.g, main_c.b, 0.0), main_c, core_c)
	_arrow_streak.position = Vector2(0.0, 24.0 * s)
	_arrow_streak.scale = Vector2(1.0, 0.35)
	_arrow_streak.modulate.a = 0.0
	_active_tween.parallel().tween_property(_arrow_streak, "modulate:a", 1.0, 0.05).set_delay(0.08)
	_active_tween.parallel().tween_property(_arrow_streak, "scale:y", 1.18, 0.20).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_arrow_streak, "position:y", -34.0 * s, 0.26).set_delay(0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_arrow_streak, "modulate:a", 0.0, 0.12).set_delay(0.24)

	_set_flash(core_c, Vector2(0.0, -48.0 * s), 0.95 * s, 0.18, 0.15)
	_schedule_finish(dur + 0.06)


func _play_mage(s: float) -> void:
	# Arcane Azure-Blue: rotating flat-perspective hexagram sigil + 4 spiraling mana orbs (0.48s)
	var main_c := Color(0.22, 0.78, 1.0, 1.0)
	var core_c := Color(0.90, 0.98, 1.0, 1.0)
	var dur: float = 0.48

	_set_glow(main_c, Vector2(0.0, 24.0), Vector2(0.75 * s, 0.36 * s), Vector2(1.55 * s, 0.70 * s), 0.68, dur)

	_sigil_root.visible = true
	_sigil_root.position = Vector2(0.0, 26.0)
	_sigil_root.scale = Vector2(0.28 * s, 0.12 * s)
	_sigil_spin.rotation = 0.0
	_sigil_root.modulate = Color(main_c.r, main_c.g, main_c.b, 0.0).lerp(core_c, 0.35)
	_sigil_root.modulate.a = 0.0
	_active_tween.parallel().tween_property(_sigil_root, "modulate:a", 0.96, 0.08)
	_active_tween.parallel().tween_property(_sigil_root, "scale", Vector2(1.18 * s, 0.52 * s), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_sigil_spin, "rotation", PI * 0.85, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_sigil_root, "modulate:a", 0.0, 0.16).set_delay(dur * 0.65)

	# 4 spiraling mana orbs orbiting inward above the hexagram
	for i in range(_mana_orbs.size()):
		var orb: Sprite2D = _mana_orbs[i]
		orb.visible = true
		var start_ang: float = (float(i) / float(_mana_orbs.size())) * TAU
		orb.modulate = core_c
		orb.scale = Vector2.ONE * (0.42 * s)
		orb.position = Vector2(cos(start_ang) * 56.0 * s, sin(start_ang) * 24.0 * s)
		_active_tween.parallel().tween_method(func(t: float) -> void:
			var ang: float = start_ang + t * 3.4
			var rad: float = lerpf(56.0, 8.0, t) * s
			orb.position = Vector2(cos(ang) * rad, sin(ang) * rad * 0.44 + lerpf(8.0, -28.0, t) * s)
			orb.rotation = t * 4.5
		, 0.0, 1.0, dur * 0.84).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_active_tween.parallel().tween_property(orb, "modulate:a", 0.0, 0.10).set_delay(dur * 0.72)

	_set_flash(core_c, Vector2(0.0, -10.0 * s), 1.12 * s, 0.26, 0.16)
	_schedule_finish(dur + 0.06)


func _play_priest(s: float) -> void:
	# Holy White-Gold: overhead halo + gentle downward-falling 4-point starbursts (0.50s)
	var main_c := Color(1.0, 0.91, 0.46, 1.0)
	var core_c := Color(1.0, 1.0, 0.94, 1.0)
	var dur: float = 0.50

	_set_glow(main_c, Vector2(0.0, -24.0), Vector2(0.85 * s, 0.85 * s), Vector2(1.45 * s, 1.35 * s), 0.50, dur)

	_overhead_halo.visible = true
	_overhead_halo.position = Vector2(0.0, -56.0 * s)
	_overhead_halo.scale = Vector2(0.55 * s, 0.18 * s)
	_overhead_halo.modulate = Color(core_c.r, core_c.g, core_c.b, 0.0)
	_active_tween.parallel().tween_property(_overhead_halo, "modulate:a", 0.88, 0.10)
	_active_tween.parallel().tween_property(_overhead_halo, "scale", Vector2(1.45 * s, 0.36 * s), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_active_tween.parallel().tween_property(_overhead_halo, "modulate:a", 0.0, 0.22).set_delay(0.24)

	# 4 staggered gentle falling holy starbursts from above head
	var x_offs: Array[float] = [-28.0, 26.0, -10.0, 14.0]
	for i in range(_holy_stars.size()):
		var hs: Sprite2D = _holy_stars[i]
		hs.visible = true
		var delay: float = float(i) * 0.065
		var x0: float = x_offs[i] * s
		hs.position = Vector2(x0, -102.0 * s)
		hs.scale = Vector2.ONE * (0.36 * s)
		hs.rotation = 0.0
		hs.modulate = Color(core_c.r, core_c.g, core_c.b, 0.0)
		_active_tween.parallel().tween_property(hs, "modulate:a", 0.96, 0.08).set_delay(delay)
		_active_tween.parallel().tween_property(hs, "position:y", 18.0 * s, 0.34).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_active_tween.parallel().tween_property(hs, "rotation", 1.2, 0.34).set_delay(delay)
		_active_tween.parallel().tween_property(hs, "modulate:a", 0.0, 0.14).set_delay(delay + 0.20)

	# Soft descending golden motes
	_particles.visible = true
	_particles.position = Vector2(0.0, -76.0 * s)
	_particles.texture = VfxTextures.get_starburst()
	_particles.amount = 10
	_particles.lifetime = 0.46
	_particles_mat.emission_box_extents = Vector3(34.0 * s, 8.0, 1.0)
	_particles_mat.direction = Vector3(0.0, 1.0, 0.0)
	_particles_mat.spread = 20.0
	_particles_mat.initial_velocity_min = 65.0
	_particles_mat.initial_velocity_max = 125.0
	_particles_mat.damping_min = 60.0
	_particles_mat.damping_max = 110.0
	_particles_mat.gravity = Vector3(0.0, 28.0, 0.0)
	_particles_mat.color_ramp = _make_ramp(core_c, main_c, Color(1.0, 0.92, 0.50, 0.0))
	_particles.restart()
	_particles.emitting = true

	_schedule_finish(dur + 0.12)


func _make_ramp(c0: Color, c1: Color, c2: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.add_point(0.42, c1)
	g.set_color(g.get_point_count() - 1, c2)
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt


func _make_line_grad(c0: Color, c1: Color, c2: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.add_point(0.5, c1)
	g.set_color(g.get_point_count() - 1, c2)
	return g


func _schedule_finish(_delay_sec: float) -> void:
	_active_tween.chain().tween_callback(_finish_and_recycle).set_delay(0.06)


func _finish_and_recycle() -> void:
	if not _is_playing:
		return
	_is_playing = false
	visible = false
	_particles.emitting = false
	finished.emit(self)


func force_stop() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_is_playing = false
	visible = false
	_particles.emitting = false

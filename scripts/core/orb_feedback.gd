class_name OrbFeedback
extends RefCounted

## Native Godot CC0 WAV audio feedback (Kenney Interface Sounds, CC0 Public Domain)
## with a pre-warmed AudioStreamPlayer pool for minimal Web/mobile latency.

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8
const COMBO_PITCHES: Array[float] = [1.0, 1.122, 1.260, 1.498, 1.682, 2.0, 2.245, 2.520]

static var _pool: Array[AudioStreamPlayer] = []
static var _pool_idx: int = 0
static var _pickup_stream: AudioStream = null
static var _swap_stream: AudioStream = null
static var _combo_stream: AudioStream = null
static var _heal_stream: AudioStream = null
static var _start_stream: AudioStream = null
static var _skill_stream: AudioStream = null
static var _level_up_stream: AudioStream = null
static var _hit_soft_stream: AudioStream = null
static var _hit_heavy_stream: AudioStream = null
static var _sword_stream: AudioStream = null
static var _dagger_stream: AudioStream = null
static var _arrow_stream: AudioStream = null
static var _fireball_stream: AudioStream = null
static var _enemy_hit_stream: AudioStream = null
static var _tick_stream: AudioStream = null


static func _load_sfx(path: String, fallback_f0: float = 520.0, fallback_f1: float = 680.0) -> AudioStream:
	if ResourceLoader.exists(path):
		var s := load(path) as AudioStream
		if s != null:
			return s
	return _make_tone_wav(fallback_f0, fallback_f1, 0.06, 0.32, true)


static func setup(host: Node) -> void:
	if _pickup_stream == null:
		_pickup_stream = _load_sfx("res://assets/audio/orb_pickup.ogg", 420.0, 560.0)
	if _swap_stream == null:
		_swap_stream = _load_sfx("res://assets/audio/orb_swap.ogg", 520.0, 680.0)
	if _combo_stream == null:
		_combo_stream = _load_sfx("res://assets/audio/orb_combo.ogg", 660.0, 880.0)
	if _heal_stream == null:
		_heal_stream = _load_sfx("res://assets/audio/heal_chime.ogg", 580.0, 920.0)
	if _start_stream == null:
		_start_stream = _load_sfx("res://assets/audio/start_battle.ogg", 380.0, 620.0)
	if _skill_stream == null:
		_skill_stream = _load_sfx("res://assets/audio/skill_cast.ogg", 520.0, 980.0)
	if _level_up_stream == null:
		_level_up_stream = _load_sfx("res://assets/audio/level_up.ogg", 640.0, 1080.0)
	if _hit_soft_stream == null:
		_hit_soft_stream = _load_sfx("res://assets/audio/hit_soft.ogg", 240.0, 120.0)
	if _hit_heavy_stream == null:
		_hit_heavy_stream = _load_sfx("res://assets/audio/hit_heavy.ogg", 180.0, 75.0)
	if _sword_stream == null:
		_sword_stream = _load_sfx("res://assets/audio/dagger_slash.ogg", 920.0, 210.0)
	if _dagger_stream == null:
		_dagger_stream = _load_sfx("res://assets/audio/sword_slash.ogg", 1950.0, 620.0)
	if _arrow_stream == null:
		_arrow_stream = _load_sfx("res://assets/audio/arrow_shot.ogg", 420.0, 180.0)
	if _fireball_stream == null:
		_fireball_stream = _load_sfx("res://assets/audio/fireball_cast.ogg", 160.0, 58.0)
	if _enemy_hit_stream == null:
		_enemy_hit_stream = _load_sfx("res://assets/audio/enemy_hit.ogg", 320.0, 95.0)
	if _tick_stream == null:
		_tick_stream = _make_tone_wav(880.0, 620.0, 0.035, 0.22, false)

	_pool.clear()
	_pool_idx = 0
	for i: int in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -2.0
		host.add_child(p)
		_pool.append(p)


static func _make_tone_wav(f0: float, f1: float, dur: float, amp: float, triangle: bool) -> AudioStreamWAV:
	var num_samples: int = int(float(SAMPLE_RATE) * dur)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var phase: float = 0.0
	for i: int in range(num_samples):
		var t: float = float(i) / float(maxi(1, num_samples - 1))
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = (1.0 - t) * (1.0 - t)
		var s: float = sin(phase)
		if triangle:
			s = (2.0 / PI) * asin(s)
		var val: int = clampi(int(s * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _play_stream(stream: AudioStream, pitch: float = 1.0, vol_db: float = -2.0) -> void:
	if _pool.is_empty() or stream == null:
		return
	var p: AudioStreamPlayer = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	if not is_instance_valid(p):
		return
	p.stop()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = vol_db
	p.play()


static func play_pickup() -> void:
	_play_stream(_pickup_stream, randf_range(0.96, 1.04), -3.0)


static func play_swap() -> void:
	_play_stream(_swap_stream, randf_range(0.92, 1.08), -2.5)


static func play_combo(combo_count: int) -> void:
	var idx: int = clampi(combo_count - 1, 0, COMBO_PITCHES.size() - 1)
	_play_stream(_combo_stream, COMBO_PITCHES[idx], -1.0)


static func play_start_battle() -> void:
	_play_stream(_start_stream, 1.0, -0.5)


static func play_skill_cast() -> void:
	_play_stream(_skill_stream, randf_range(0.95, 1.08), -1.5)


static func play_level_up() -> void:
	_play_stream(_level_up_stream, 1.05, 0.0)


static func play_heal() -> void:
	_play_stream(_heal_stream, randf_range(0.96, 1.06), -4.0)


static func _make_whoosh_wav(dur: float, f0: float, f1: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var num_samples: int = int(float(SAMPLE_RATE) * dur)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(num_samples):
		var t: float = float(i) / float(maxi(1, num_samples - 1))
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = sin(t * PI) * (1.0 - t * 0.35)
		var n: float = randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.32)
		var tone: float = sin(phase)
		var s: float = tone * (1.0 - noise_mix) + lp * noise_mix
		var val: int = clampi(int(s * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _make_arrow_wav(dur: float, amp: float) -> AudioStreamWAV:
	var num_samples: int = int(float(SAMPLE_RATE) * dur)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var twang_phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(num_samples):
		var t: float = float(i) / float(maxi(1, num_samples - 1))
		var freq: float = lerpf(420.0, 180.0, t)
		twang_phase += TAU * freq / float(SAMPLE_RATE)
		# Crisp bow twang at the start + airy shaft whistle
		var twang_env: float = pow(1.0 - t, 3.2) * 0.45
		var air_env: float = sin(t * PI) * 0.65
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.22)
		var s: float = sin(twang_phase) * twang_env + lp * air_env
		var val: int = clampi(int(s * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


static func _make_fireball_wav(dur: float, amp: float) -> AudioStreamWAV:
	var num_samples: int = int(float(SAMPLE_RATE) * dur)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in range(num_samples):
		var t: float = float(i) / float(maxi(1, num_samples - 1))
		var freq: float = lerpf(160.0, 58.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.45) * minf(1.0, t * 14.0)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.14)
		var s: float = sin(phase) * 0.48 + lp * 0.52
		var val: int = clampi(int(s * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


static func play_hit(heavy: bool = false) -> void:
	if heavy:
		_play_stream(_hit_heavy_stream, randf_range(0.90, 1.06), -3.5)
	else:
		_play_stream(_hit_soft_stream, randf_range(0.92, 1.12), -6.5)


static func play_class_action(class_type: GameConstants.ClassType) -> void:
	match class_type:
		GameConstants.ClassType.WARRIOR:
			_play_stream(_sword_stream, randf_range(0.92, 1.06), -1.5)
		GameConstants.ClassType.ASSASSIN:
			_play_stream(_dagger_stream, randf_range(1.22, 1.42), -2.5)
		GameConstants.ClassType.ARCHER:
			_play_stream(_arrow_stream, randf_range(0.96, 1.12), -1.5)
		GameConstants.ClassType.MAGE:
			_play_stream(_fireball_stream, randf_range(0.92, 1.08), -2.0)
		GameConstants.ClassType.PRIEST:
			play_heal()


static func play_enemy_action(unit_id: String) -> void:
	if unit_id == "goblin_archer":
		_play_stream(_arrow_stream, randf_range(0.84, 0.96), -4.5)
	else:
		_play_stream(_enemy_hit_stream, randf_range(0.86, 1.08), -5.0)


static func play_timer_tick(urgency: float) -> void:
	var u: float = clampf(urgency, 0.0, 1.0)
	var pitch: float = lerpf(0.95, 1.65, u)
	var vol_db: float = lerpf(-11.0, -4.5, u)
	_play_stream(_tick_stream, pitch, vol_db)

class_name AudioSfx
extends RefCounted
## Pure procedural 16-bit mono PCM synthesizer for tactical combat cues.
## Every builder returns a self-contained AudioStreamWAV at 22.05 kHz with no
## external asset dependencies, safe for desktop, web, and headless servers.

const SAMPLE_RATE: int = 22050
const SHOT_SECONDS: float = 0.42
const LOW_AMMO_TICK_DELAY_SECONDS: float = 0.06
const RELOAD_SECONDS: float = 0.32
const RELOAD_SECOND_CLICK_SECONDS: float = 0.145
const HIT_BODY_SECONDS: float = 0.16
const HIT_CRIT_SECONDS: float = 0.26
const KILL_CONFIRM_SECONDS: float = 0.4
const OUTPUT_GAIN: float = 0.95


static func build_magnum_shot(low_ammo: bool = false) -> AudioStreamWAV:
	## Punchy hand-cannon crack and low-end thump; low ammo adds a metallic tick.
	var samples: PackedFloat32Array = _alloc_samples(SHOT_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(1201)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var crack: float = rng.randf_range(-1.0, 1.0) * exp(-t * 58.0)
		var snap: float = sin(TAU * 1750.0 * t) * exp(-t * 85.0)
		var thump_phase: float = TAU * (92.0 * t - 32.0 * t * t)
		var thump: float = sin(thump_phase) * exp(-t * 10.5)
		var value: float = crack * 0.72 + snap * 0.22 + thump * 0.85
		if low_ammo:
			var tick_time: float = t - LOW_AMMO_TICK_DELAY_SECONDS
			if tick_time >= 0.0:
				var tick_envelope: float = exp(-tick_time * 78.0)
				var tick: float = (
					sin(TAU * 3150.0 * tick_time) + 0.45 * sin(TAU * 4725.0 * tick_time)
				)
				value += tick * tick_envelope * 0.32
		samples[i] = value
	return _to_wav(samples)


static func build_reload_cue() -> AudioStreamWAV:
	## Crisp two-stage mechanical mag-out / slide-seat click.
	var samples: PackedFloat32Array = _alloc_samples(RELOAD_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(2203)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var mag_click: float = _mechanical_click(t, rng, 1850.0, 95.0)
		var second_time: float = t - RELOAD_SECOND_CLICK_SECONDS
		var slide_click: float = _mechanical_click(second_time, rng, 980.0, 70.0)
		var seat_thump: float = 0.0
		if second_time >= 0.0:
			seat_thump = sin(TAU * 160.0 * second_time) * exp(-second_time * 50.0) * 0.4
		samples[i] = mag_click * 0.8 + slide_click * 0.9 + seat_thump
	return _to_wav(samples)


static func build_hit_body() -> AudioStreamWAV:
	## Short, tight, muted impact thud.
	var samples: PackedFloat32Array = _alloc_samples(HIT_BODY_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(3307)
	var filtered_noise: float = 0.0
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		filtered_noise += 0.18 * (noise - filtered_noise)
		var thud_phase: float = TAU * (135.0 * t - 40.0 * t * t)
		var thud: float = sin(thud_phase) * exp(-t * 38.0)
		samples[i] = filtered_noise * exp(-t * 48.0) * 1.1 + thud * 0.75
	return _to_wav(samples)


static func build_hit_crit() -> AudioStreamWAV:
	## Crisp high-harmonic headshot chime/pop.
	var samples: PackedFloat32Array = _alloc_samples(HIT_CRIT_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(4409)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var pop: float = rng.randf_range(-1.0, 1.0) * exp(-t * 140.0)
		var chime_phase: float = TAU * (2250.0 * t + 180.0 * t * t)
		var chime: float = (
			sin(chime_phase) * exp(-t * 24.0)
			+ 0.45 * sin(TAU * 3380.0 * t) * exp(-t * 30.0)
			+ 0.22 * sin(TAU * 4520.0 * t) * exp(-t * 38.0)
		)
		samples[i] = pop * 0.55 + chime * 0.5
	return _to_wav(samples)


static func build_kill_confirm() -> AudioStreamWAV:
	## Clean two-note ascending confirmation ping.
	var samples: PackedFloat32Array = _alloc_samples(KILL_CONFIRM_SECONDS)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		samples[i] = _confirmation_note(t, 880.0) + _confirmation_note(t - 0.115, 1318.51)
	return _to_wav(samples)


static func _alloc_samples(duration_seconds: float) -> PackedFloat32Array:
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(int(duration_seconds * float(SAMPLE_RATE)))
	return samples


static func _make_rng(seed_value: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


static func _mechanical_click(
	local_time: float, rng: RandomNumberGenerator, tone_hz: float, decay: float
) -> float:
	if local_time < 0.0:
		return 0.0
	var noise: float = rng.randf_range(-1.0, 1.0) * exp(-local_time * decay * 1.7)
	var tone: float = sin(TAU * tone_hz * local_time) * exp(-local_time * decay)
	return noise * 0.55 + tone * 0.45


static func _confirmation_note(local_time: float, frequency_hz: float) -> float:
	if local_time < 0.0:
		return 0.0
	var attack: float = minf(local_time / 0.004, 1.0)
	var envelope: float = attack * exp(-local_time * 10.5)
	var fundamental: float = sin(TAU * frequency_hz * local_time)
	var second_harmonic: float = 0.28 * sin(TAU * frequency_hz * 2.0 * local_time)
	var third_harmonic: float = 0.12 * sin(TAU * frequency_hz * 3.0 * local_time)
	return (fundamental + second_harmonic + third_harmonic) * envelope * 0.42


static func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var shaped: float = tanh(samples[i] * 1.15) * OUTPUT_GAIN
		var pcm: int = int(round(clampf(shaped, -1.0, 1.0) * 32767.0))
		data.encode_s16(i * 2, pcm)

	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream

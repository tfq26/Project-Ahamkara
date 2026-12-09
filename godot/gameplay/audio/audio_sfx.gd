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
const AUTO_RIFLE_SHOT_SECONDS: float = 0.24
const DOPPLER_AR_SHOT_SECONDS: float = 0.32
const ELEMENT_TOGGLE_SECONDS: float = 0.22
const SHIELD_BREAK_SECONDS: float = 0.28
const AOC_PULSE_SECONDS: float = 0.48
const GRENADE_THROW_SECONDS: float = 0.18
const GRENADE_BOUNCE_SECONDS: float = 0.11
const GRENADE_EXPLOSION_SECONDS: float = 0.55
const BARRIER_DEPLOY_SECONDS: float = 0.38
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


static func build_auto_rifle_shot(low_ammo: bool = false) -> AudioStreamWAV:
	## Tighter, sharper carbine crack with higher transient snap and leaner
	## low-end punch vs the Magnum's heavy thump. Low-ammo layers a metallic tick.
	var samples: PackedFloat32Array = _alloc_samples(AUTO_RIFLE_SHOT_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(5217)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var crack: float = rng.randf_range(-1.0, 1.0) * exp(-t * 68.0)
		var snap: float = sin(TAU * 2400.0 * t) * exp(-t * 110.0)
		var lean_thump: float = sin(TAU * (105.0 * t - 40.0 * t * t)) * exp(-t * 14.5)
		var value: float = crack * 0.58 + snap * 0.32 + lean_thump * 0.55
		if low_ammo:
			var tick_time: float = t - 0.04
			if tick_time >= 0.0:
				var tick: float = (
					sin(TAU * 3800.0 * tick_time) + 0.4 * sin(TAU * 5700.0 * tick_time)
				)
				value += tick * exp(-tick_time * 95.0) * 0.26
		samples[i] = value
	return _to_wav(samples)


static func build_doppler_ar_shot(low_ammo: bool = false) -> AudioStreamWAV:
	## Heavier, louder sub-bass thump + resonant acoustic wave ring.
	## Distinct from the crisp Photon carbine build_auto_rifle_shot.
	var samples: PackedFloat32Array = _alloc_samples(DOPPLER_AR_SHOT_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(7713)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var crack: float = rng.randf_range(-1.0, 1.0) * exp(-t * 52.0)
		var ring: float = sin(TAU * 380.0 * t) * exp(-t * 11.0)
		var sub_thump: float = sin(TAU * (60.0 * t - 22.0 * t * t)) * exp(-t * 7.5)
		var mid_resonance: float = sin(TAU * 720.0 * t) * exp(-t * 18.0)
		var value: float = crack * 0.48 + ring * 0.35 + sub_thump * 0.9 + mid_resonance * 0.25
		if low_ammo:
			var tick_time: float = t - 0.04
			if tick_time >= 0.0:
				var tick: float = (
					sin(TAU * 3200.0 * tick_time) + 0.35 * sin(TAU * 4800.0 * tick_time)
				)
				value += tick * exp(-tick_time * 88.0) * 0.28
		samples[i] = value
	return _to_wav(samples)


static func build_element_toggle(to_doppler: bool = false) -> AudioStreamWAV:
	## Upward bright capacitor chirp (Photon) or downward resonant bass sweep
	## (Doppler) when switching element modes.
	var samples: PackedFloat32Array = _alloc_samples(ELEMENT_TOGGLE_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(8801)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		if to_doppler:
			var sweep_freq: float = lerpf(950.0, 95.0, t / ELEMENT_TOGGLE_SECONDS)
			var bass: float = sin(TAU * sweep_freq * t) * exp(-t * 14.0)
			var rumble: float = sin(TAU * 48.0 * t) * exp(-t * 8.0)
			samples[i] = bass * 0.7 + rumble * 0.45
		else:
			var sweep_freq: float = lerpf(420.0, 2600.0, t / ELEMENT_TOGGLE_SECONDS)
			var chirp: float = sin(TAU * sweep_freq * t) * exp(-t * 18.0)
			var sparkle: float = rng.randf_range(-0.6, 0.6) * exp(-t * 40.0)
			samples[i] = chirp * 0.55 + sparkle * 0.2
	return _to_wav(samples)


static func build_shield_break() -> AudioStreamWAV:
	## Crisp crystalline/electric energy shatter.
	var samples: PackedFloat32Array = _alloc_samples(SHIELD_BREAK_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(9907)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var glass_crack: float = rng.randf_range(-1.0, 1.0) * exp(-t * 65.0)
		var shatter_tone: float = (
			sin(TAU * 1850.0 * t) * exp(-t * 32.0)
			+ 0.55 * sin(TAU * 3100.0 * t) * exp(-t * 40.0)
			+ 0.3 * sin(TAU * 5200.0 * t) * exp(-t * 55.0)
		)
		var electric_buzz: float = rng.randf_range(-0.5, 0.5) * exp(-t * 22.0)
		samples[i] = glass_crack * 0.55 + shatter_tone * 0.5 + electric_buzz * 0.35
	return _to_wav(samples)


static func build_aoc_pulse() -> AudioStreamWAV:
	## Deep Area-of-Consequence shockwave boom.
	var samples: PackedFloat32Array = _alloc_samples(AOC_PULSE_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(11003)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var deep_boom: float = sin(TAU * (38.0 * t - 18.0 * t * t)) * exp(-t * 5.5)
		var sub_rumble: float = sin(TAU * 22.0 * t) * exp(-t * 3.8)
		var mid_pulse: float = sin(TAU * 160.0 * t) * exp(-t * 12.0)
		var crackle: float = rng.randf_range(-0.6, 0.6) * exp(-t * 20.0)
		samples[i] = deep_boom * 0.95 + sub_rumble * 0.45 + mid_pulse * 0.3 + crackle * 0.25
	return _to_wav(samples)


static func build_grenade_throw() -> AudioStreamWAV:
	## Crisp mechanical pin/whoosh cue — short burst of broadband noise with a
	## faint rising tone.
	var samples: PackedFloat32Array = _alloc_samples(GRENADE_THROW_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(8311)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0) * exp(-t * 55.0)
		var whoosh: float = sin(TAU * (600.0 + 2200.0 * t) * t) * exp(-t * 38.0)
		samples[i] = noise * 0.6 + whoosh * 0.35
	return _to_wav(samples)


static func build_grenade_bounce() -> AudioStreamWAV:
	## Short metallic clink — two quick partials that ring then die.
	var samples: PackedFloat32Array = _alloc_samples(GRENADE_BOUNCE_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(9371)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 72.0)
		var ring1: float = sin(TAU * 3100.0 * t) * exp(-t * 65.0)
		var ring2: float = sin(TAU * 5200.0 * t) * exp(-t * 90.0)
		samples[i] = click * 0.5 + ring1 * 0.28 + ring2 * 0.18
	return _to_wav(samples)


static func build_grenade_explosion() -> AudioStreamWAV:
	## Punchy low-end concussion boom plus crisp debris crackle.
	var samples: PackedFloat32Array = _alloc_samples(GRENADE_EXPLOSION_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(10453)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var boom: float = sin(TAU * (55.0 * t - 28.0 * t * t)) * exp(-t * 9.5)
		var sub_pulse: float = sin(TAU * 35.0 * t) * exp(-t * 6.0)
		var crackle: float = rng.randf_range(-1.0, 1.0) * exp(-t * 28.0)
		var mid_rumble: float = sin(TAU * 140.0 * t) * exp(-t * 16.0)
		samples[i] = boom * 0.9 + sub_pulse * 0.35 + crackle * 0.45 + mid_rumble * 0.3
	return _to_wav(samples)


static func build_barrier_deploy() -> AudioStreamWAV:
	## Rising hard-light brace: mechanical thunk followed by a short energy ramp.
	var samples: PackedFloat32Array = _alloc_samples(BARRIER_DEPLOY_SECONDS)
	var rng: RandomNumberGenerator = _make_rng(12211)
	for i: int in range(samples.size()):
		var t: float = float(i) / float(SAMPLE_RATE)
		var thunk: float = sin(TAU * 95.0 * t) * exp(-t * 24.0)
		var brace_noise: float = rng.randf_range(-0.7, 0.7) * exp(-t * 34.0)
		var rise: float = (
			sin(TAU * lerpf(280.0, 920.0, t / BARRIER_DEPLOY_SECONDS) * t) * exp(-t * 8.0)
		)
		samples[i] = thunk * 0.75 + brace_noise * 0.35 + rise * 0.4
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

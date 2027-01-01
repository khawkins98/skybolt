extends Node

const PROMPT_MANIFEST := "res://assets/questions/manifest.json"
const NARRATION_DIR := "res://narration/"
const POOL3D_SIZE := 16
## Voices to read clues with, best first.
const READERS := ["Samantha", "Daniel", "Karen", "Sonia", "Hazel", "Zira"]

var settings: Dictionary
var music := AudioStreamPlayer.new()
var speaker := AudioStreamPlayer.new()
var mixer: Array[AudioStreamPlayer] = []
var slot := 0
var _pool3d: Array[AudioStreamPlayer3D] = []
var _slot3d := 0
var _stage_audio: Node3D = null
var _last_hover_ms := -100
var effects := {}
var clips := {}
var reader := ""
var _checked_reader := false
var narration: Dictionary = {}
## Last requested line, whether recorded or spoken by the system.
var reading := ""
var prompt_texts: Dictionary = {}
var prompt_clip: AudioStream
var blend_clip: AudioStream
var following_word: String:
	get:
		if _queue.is_empty():
			return ""
		var front: Dictionary = _queue[0]
		return str(front.get("key", "")) if front.get("kind", "") == "word" else ""
var _queue: Array[Dictionary] = []
var _praise_idx := 0

func setup(profile: Dictionary):
	settings = profile
	for key in ["music","welcome","flag","run","halls","halls_exit","classroom","speed","shield","jump","checkpoint","grab","score","victory","retry","good_job","awesome","try_again","iron_armor","gold_armor","diamond_armor","netherite_armor","sword","pickaxe"]:
		clips[key] = load("res://assets/audio/"+key+".mp3")
	add_child(music)
	add_child(speaker)
	speaker.finished.connect(_after_clip)
	prompt_texts = _manifest(PROMPT_MANIFEST)
	narration = _manifest(NARRATION_DIR + "index.json")
	music.stream = clips.music
	music.stream.loop = true
	speaker.volume_db = -0.5
	for i in 12:
		var s := AudioStreamPlayer.new()
		s.volume_db = -4.5
		add_child(s)
		mixer.append(s)
	var specs = {"star":[920,1700,0.14],"tag":[300,980,0.24],"dash":[1300,95,0.24],"jumpFX":[250,640,0.17],"splash":[220,95,0.32],"bolt":[1420,380,0.13],"shock":[240,58,0.36],"slash":[2100,360,0.18],"smash":[340,58,0.26],"hit":[380,75,0.24]}
	for k in specs:
		var args = specs[k]
		effects[k] = sweep(args, 22000.0 if k in ["slash", "smash", "hit", "shock"] else 15000.0)
	_build_tactile_ui_fx()
	_build_footstep_fx()
	effects["cloak"] = chime([[440.0, 0.0, 0.14], [659.25, 0.05, 0.18], [987.77, 0.10, 0.22]])
	effects["armor_clad"] = chime([
		[415.0, 0.0, 0.07], [830.0, 0.0, 0.06],
		[523.25, 0.08, 0.08], [1046.5, 0.08, 0.07],
		[659.25, 0.16, 0.09], [1318.5, 0.16, 0.08],
		[587.33, 0.24, 0.24], [880.0, 0.24, 0.26], [1174.66, 0.24, 0.30], [1760.0, 0.24, 0.36],
	])
	effects["forge"] = effects["armor_clad"]
	effects["sword_get"] = chime([[740.0, 0.0, 0.12], [1108.73, 0.04, 0.16], [1479.98, 0.08, 0.22], [2217.46, 0.12, 0.28]])
	effects["pickaxe_get"] = chime([[330.0, 0.0, 0.12], [659.25, 0.06, 0.16], [987.77, 0.11, 0.22]])
	effects["armor_block"] = chime([[880.0, 0.0, 0.12], [1318.5, 0.03, 0.18], [587.33, 0.05, 0.16]])
	effects["shield_bump"] = chime([[380.0, 0.0, 0.09], [760.0, 0.04, 0.14], [1140.0, 0.08, 0.16]])
	effects["zap"] = chime([[1320.0, 0.0, 0.06], [960.0, 0.04, 0.06], [1220.0, 0.08, 0.07], [640.0, 0.13, 0.14], [420.0, 0.19, 0.18]])
	effects["ko"] = chime([[520.0, 0.0, 0.10], [390.0, 0.08, 0.12], [260.0, 0.16, 0.22]])
	effects["reward"] = chime([[523.25, 0.0, 0.16], [659.25, 0.07, 0.18], [783.99, 0.14, 0.22], [1046.5, 0.21, 0.28]])
	effects["retry"] = chime([[392.0, 0.0, 0.14], [329.63, 0.09, 0.20]])
	effects["creeper_hiss"] = noise_sweep(0.55, 0.20, 0.85, 0.0, 0.0)
	effects["creeper_boom"] = noise_sweep(0.42, 0.95, 0.05, 180.0, 38.0)
	effects["fireball"] = noise_sweep(0.34, 0.85, 0.10, 330.0, 95.0)
	effects["blink"] = chime([[1480.0, 0.0, 0.07], [988.0, 0.05, 0.10], [1318.5, 0.10, 0.16]])
	effects["eat"] = eat_fx()
	effects["roar"] = roar_fx()
	effects["stage_shift"] = chime([[293.66, 0.0, 0.16], [440.0, 0.06, 0.20], [587.33, 0.12, 0.28], [880.0, 0.18, 0.34]])
	effects["bow"] = bow_fx()
	effects["chest_open"] = chime([
		[523.25, 0.0, 0.16], [1046.5, 0.0, 0.10],
		[659.25, 0.07, 0.18], [1318.5, 0.07, 0.12],
		[783.99, 0.14, 0.22], [1567.98, 0.14, 0.14],
		[1046.5, 0.22, 0.34], [1318.5, 0.22, 0.30], [1567.98, 0.22, 0.28], [2093.0, 0.22, 0.24],
	])
	effects["anvil_buy"] = anvil_buy_fx()
	effects["slow_grab"] = slow_grab_fx()
	effects["villager"] = chime([
		[392.0, 0.0, 0.15], [783.99, 0.0, 0.09],
		[523.25, 0.11, 0.24], [1046.5, 0.11, 0.14],
	])
	sync(false)
	say("welcome")

## A plucked string with a short rush of air as the arrow leaves.
func bow_fx() -> AudioStreamWAV:
	var rate := 22050
	var count := int(0.30 * float(rate))
	var mix := PackedFloat32Array()
	mix.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	var air := 0.0
	var turn := 0.0
	for i in count:
		var t := float(i) / float(rate)
		turn += TAU * lerpf(330.0, 196.0, minf(1.0, t * 9.0)) / float(rate)
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.34)
		mix[i] = (sin(turn) + 0.45 * sin(turn * 2.0) + 0.2 * sin(turn * 3.0)) * exp(-t * 17.0) * minf(1.0, t * 900.0) * 0.40
		mix[i] += air * exp(-t * 12.0) * minf(1.0, t * 60.0) * 0.42
	return _make_wav(rate, mix)

func anvil_buy_fx() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.38
	var count := int(dur * float(rate))
	var mix := PackedFloat32Array()
	mix.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var partials := [
		[1180.0, 0.28, 12.0],
		[2410.0, 0.22, 16.0],
		[3690.0, 0.16, 22.0],
		[4920.0, 0.11, 28.0],
	]
	for i in count:
		var t := float(i) / float(rate)
		var sig := 0.0
		if t < 0.016:
			sig += rng.randf_range(-1.0, 1.0) * pow(1.0 - t / 0.016, 2.0) * 0.42
		for p in partials:
			var freq: float = p[0]
			var gain: float = p[1]
			var decay: float = p[2]
			sig += sin(TAU * freq * t) * gain * exp(-t * decay)
		if t >= 0.085:
			var ct := t - 0.085
			var cenv := minf(1.0, ct * 110.0) * exp(-ct * 10.5)
			var c_sig := sin(TAU * 880.0 * ct) * 0.36 + sin(TAU * 1318.5 * ct) * 0.26 + sin(TAU * 1760.0 * ct) * 0.18
			sig += c_sig * cenv
		mix[i] = sig
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(mix[i], -0.95, 0.95) * 28000.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

func slow_grab_fx() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.28
	var count := int(dur * float(rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3141
	var lp := 0.0
	var thud_phase := 0.0
	var tone_phase := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var u := t / dur
		thud_phase += lerpf(195.0, 68.0, minf(1.0, u * 1.4)) * TAU / float(rate)
		var thud := sin(thud_phase) * exp(-t * 15.0) * 0.62
		tone_phase += lerpf(290.0, 145.0, u) * TAU / float(rate)
		var tone := sin(tone_phase) * minf(1.0, t * 45.0) * pow(1.0 - u, 1.35) * 0.28
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.11)
		var squelch := lp * minf(1.0, t * 30.0) * pow(1.0 - u, 1.1) * 0.45
		var sig := thud + tone + squelch
		bytes.encode_s16(i * 2, int(clampf(sig, -0.95, 0.95) * 28000.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

## Three quick bites.
func eat_fx() -> AudioStreamWAV:
	var rate := 22050
	var mix := PackedFloat32Array()
	mix.resize(int(0.42 * rate))
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	for i in mix.size():
		var t := float(i) / rate
		var bite := fmod(t, 0.14)
		var env := minf(1.0, bite * 260.0) * exp(-bite * 42.0)
		mix[i] = (rng.randf_range(-1.0, 1.0) * 0.55 + sin(TAU * (300.0 - 900.0 * bite) * bite) * 0.5) * env
	return _make_wav(rate, mix)

## A deep growl that swells, wobbles and dies away.
func roar_fx() -> AudioStreamWAV:
	var rate := 22050
	var length := 1.5
	var mix := PackedFloat32Array()
	mix.resize(int(length * rate))
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var phase := 0.0
	var breath := 0.0
	for i in mix.size():
		var t := float(i) / rate
		var env := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.7, length, t))
		phase += (lerpf(118.0, 58.0, t / length) + 9.0 * sin(TAU * 23.0 * t)) / rate
		var saw := fposmod(phase, 1.0) * 2.0 - 1.0
		breath = lerpf(breath, rng.randf_range(-1.0, 1.0), 0.22)
		mix[i] = clampf((saw * 0.55 + sin(TAU * phase * 0.5) * 0.5 + breath * 0.8) * env * (0.78 + 0.22 * sin(TAU * 31.0 * t)), -1.0, 1.0) * 0.85
	return _make_wav(rate, mix)

func noise_sweep(dur: float, start_gain: float, end_gain: float, boom_start := 0.0, boom_end := 0.0) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur * float(rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42069
	var phase := 0.0
	for i in count:
		var t := float(i) / maxf(1.0, float(count))
		var env := lerpf(start_gain, end_gain, t) * minf(1.0, t * 25.0) * pow(1.0 - t, 0.85)
		var sig := rng.randf_range(-1.0, 1.0) * env * 0.65
		if boom_start > 0.0:
			phase += lerpf(boom_start, boom_end, t) * TAU / float(rate)
			sig += sin(phase) * pow(1.0 - t, 1.45) * 0.85
		bytes.encode_s16(i * 2, int(clampf(sig, -0.95, 0.95) * 26000.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

func sweep(args: Array, amp: float = 15000.0):
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	var count := int(args[2]*22050)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var phase := 0.0
	for i in count:
		var t := float(i)/count
		phase += lerpf(args[0],args[1],t)*TAU/22050
		bytes.encode_s16(i*2, int(amp*sin(phase)*min(1.0,t*20.0)*pow(1.0-t,1.35)))
	clip.data = bytes
	return clip

func chime(notes: Array) -> AudioStreamWAV:
	var rate := 22050
	var total_dur := 0.0
	for n in notes:
		total_dur = maxf(total_dur, float(n[1]) + float(n[2]))
	var count := int(ceilf(total_dur * float(rate)))
	var mix := PackedFloat32Array()
	mix.resize(count)
	for n in notes:
		var freq: float = n[0]
		var start_s: float = n[1]
		var dur: float = n[2]
		var i0 := int(start_s * float(rate))
		var len_i := int(dur * float(rate))
		for k in len_i:
			var idx := i0 + k
			if idx >= count:
				break
			var t := float(k) / float(rate)
			var env := minf(1.0, t * 90.0) * exp(-t * 7.5 / maxf(dur, 0.08))
			var sig := sin(TAU * freq * t) + 0.28 * sin(TAU * freq * 2.0 * t)
			mix[idx] += sig * env * 0.42
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(mix[i], -0.95, 0.95) * 28000.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

func sync(dim: bool):
	music.volume_db = -20 if dim else -11
	if settings.muted or not settings.music:
		music.stop()
	elif not music.playing:
		music.play()
	if settings.muted or not settings.voice:
		stop()

func stop():
	_queue.clear()
	reading = ""
	speaker.stop()
	if reader != "" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()

# Keep just the active puzzle's two optional recordings in memory.
# A changed prompt must never play the old wording, even with a stable ID.
func prepare_question(question: Dictionary) -> void:
	stop()
	_checked_reader = false
	prompt_clip = null
	blend_clip = null
	if prompt_texts.get(question.id) == question.prompt:
		prompt_clip = _recording("questions",question.id)
	if question.has("tiles"):
		blend_clip = _recording("blends",question.target)

func _manifest(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var entries: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if entries is Dictionary:
			return entries
	return {}

func _recording(folder: String, id: String) -> AudioStream:
	var path := "res://assets/%s/%s.mp3" % [folder,id]
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return null

func _play(clip: AudioStream, next_queue: Array[Dictionary] = []) -> void:
	if not clip or settings.muted or not settings.voice:
		return
	stop()
	_queue = next_queue
	speaker.stream = clip
	speaker.play()

func _load_word(word: String) -> AudioStream:
	if word.is_empty():
		return null
	if not clips.has(word):
		var path := "res://assets/words/" + word + ".wav"
		if not ResourceLoader.exists(path):
			push_warning("Missing word recording: " + path)
			return null
		clips[word] = load(path)
	return clips.get(word)

func _advance_queue() -> void:
	if settings.muted or not settings.voice:
		_queue.clear()
		return
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		var kind: String = item.get("kind", "clip")
		var key: String = item.get("key", "")
		if kind == "speech":
			read(key)
			return
		var stream: AudioStream = _load_word(key) if kind == "word" else clips.get(key)
		if stream:
			speaker.stream = stream
			speaker.play()
			return

func _after_clip() -> void:
	_advance_queue()

func praise_key() -> String:
	var key := "good_job" if _praise_idx % 2 == 0 else "awesome"
	_praise_idx += 1
	return key

func cheer(word := "", then_clip := "") -> void:
	if settings.muted or not settings.voice:
		return
	stop()
	if not word.is_empty():
		_queue.append({"kind": "word", "key": word})
	_queue.append({"kind": "clip", "key": praise_key()})
	if not then_clip.is_empty():
		_queue.append({"kind": "clip", "key": then_clip})
	_advance_queue()

func encourage(word := "", second_miss := false, clue := "") -> void:
	if settings.muted or not settings.voice:
		return
	stop()
	if not word.is_empty():
		_queue.append({"kind": "word", "key": word})
	_queue.append({"kind": "clip", "key": "try_again" if second_miss else "retry"})
	if not clue.is_empty():
		_queue.append({"kind": "speech", "key": clue})
	_advance_queue()

func hear_question(target: String) -> void:
	if prompt_clip:
		var next: Array[Dictionary] = []
		if not target.is_empty():
			next.append({"kind": "word", "key": target})
		_play(prompt_clip, next)
	else:
		pronounce(target)

func sound_out() -> void:
	_play(blend_clip)

func say(key: String):
	_play(clips.get(key))

func pronounce(word: String) -> void:
	if word.is_empty() or settings.muted or not settings.voice:
		return
	_play(_load_word(word))

## Look up the exact spoken wording so a changed price or clue never plays a stale line.
func _narration_path(text: String) -> String:
	if not narration.has(text):
		return ""
	var path: String = NARRATION_DIR + narration[text]
	return path if ResourceLoader.exists(path) else ""

func can_read(text: String) -> bool:
	if _narration_path(text) != "":
		return true
	if not _checked_reader:
		_checked_reader = true
		_find_reader()
	return reader != ""

func read(text: String, word := "", clue := "") -> bool:
	if settings.muted or not settings.voice:
		return false
	var path := _narration_path(text)
	if path != "":
		var clip := load(path) as AudioStream
		if clip:
			_play(clip)
			if not word.is_empty():
				_queue.append({"kind": "word", "key": word})
			if not clue.is_empty():
				_queue.append({"kind": "speech", "key": clue})
			reading = text
			return true
	# Leave existing narration alone if neither source is available.
	_find_reader()
	if reader == "":
		return false
	stop()
	reading = text
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	DisplayServer.tts_speak(text,reader,96,1.0,0.91)
	return true

func narration_busy() -> bool:
	return speaker.playing or not _queue.is_empty() or (
		reader != "" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)
		and DisplayServer.tts_is_speaking())

func _find_reader() -> void:
	if reader == "" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		reader = pick_voice(DisplayServer.tts_get_voices())

## The clearest English voice installed. Macs list joke voices such as Bubbles
## and Zarvox alongside the real ones, so never settle for the first.
static func pick_voice(voices: Array) -> String:
	var best := ""
	var best_score := -1
	for voice in voices:
		var id := str(voice.id)
		if not str(voice.language).begins_with("en") or id.contains("speech.synthesis.voice"):
			continue
		var score := 0 if id.contains("eloquence") else 1
		var rank := READERS.find(str(voice.name).trim_prefix("Microsoft ").get_slice(" ", 0))
		if rank >= 0:
			score = 10 - rank
		if id.contains("premium") or id.contains("enhanced"):
			score += 10
		if score > best_score:
			best = id
			best_score = score
	return best

func _make_wav(rate: int, mix: PackedFloat32Array) -> AudioStreamWAV:
	var count := mix.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(mix[i], -0.95, 0.95) * 28000.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

func _randomized(clips_arr: Array, pitch_var := 1.05, vol_db_var := 0.9) -> AudioStreamRandomizer:
	var rand_stream := AudioStreamRandomizer.new()
	rand_stream.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	rand_stream.random_pitch = pitch_var
	rand_stream.random_volume_offset_db = vol_db_var
	for clip in clips_arr:
		rand_stream.add_stream(-1, clip)
	return rand_stream

func _build_tactile_ui_fx() -> void:
	var rate := 22050
	var hover_vars: Array[AudioStreamWAV] = []
	var click_vars: Array[AudioStreamWAV] = []
	var toggle_vars: Array[AudioStreamWAV] = []
	var back_vars: Array[AudioStreamWAV] = []
	for v in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1200 + v * 97
		# Hover: ultra-subtle ~24 ms wooden/glassy micro-tick.
		var h_count := int(0.024 * float(rate))
		var h_mix := PackedFloat32Array()
		h_mix.resize(h_count)
		var h_lp := 0.0
		var h_freq := 1340.0 + float(v) * 60.0
		for i in h_count:
			var t := float(i) / float(rate)
			var tap := 0.0
			if t < 0.0035:
				h_lp = lerpf(h_lp, rng.randf_range(-1.0, 1.0), 0.35)
				tap = h_lp * (1.0 - t / 0.0035) * 0.28
			var tone := sin(TAU * h_freq * t) * minf(1.0, t * 700.0) * exp(-t * 175.0) * 0.42
			h_mix[i] = tap + tone
		hover_vars.append(_make_wav(rate, h_mix))

		# Click: crisp physical button pop (~46 ms).
		var c_count := int(0.046 * float(rate))
		var c_mix := PackedFloat32Array()
		c_mix.resize(c_count)
		var c_lp := 0.0
		var c_phase := 0.0
		var c_hi := 0.0
		var c_shift := float(v - 1) * 18.0
		for i in c_count:
			var t := float(i) / float(rate)
			var u := t / 0.046
			var trans := 0.0
			if t < 0.003:
				c_lp = lerpf(c_lp, rng.randf_range(-1.0, 1.0), 0.45)
				trans = c_lp * (1.0 - t / 0.003) * 0.45
			var f_body := lerpf(460.0 + c_shift, 720.0 + c_shift, minf(1.0, u * 1.4))
			c_phase += f_body * TAU / float(rate)
			c_hi += (1440.0 + c_shift * 2.0) * TAU / float(rate)
			var body := sin(c_phase) * minf(1.0, t * 480.0) * exp(-t * 72.0) * 0.52
			var sheen := sin(c_hi) * minf(1.0, t * 600.0) * exp(-t * 125.0) * 0.16
			c_mix[i] = trans + body + sheen
		click_vars.append(_make_wav(rate, c_mix))

		# Toggle: crisp tactile detent switch (~42 ms).
		var t_count := int(0.042 * float(rate))
		var t_mix := PackedFloat32Array()
		t_mix.resize(t_count)
		var t_lp := 0.0
		var t_phase := 0.0
		var t_shift := float(v - 1) * 24.0
		for i in t_count:
			var t := float(i) / float(rate)
			var u := t / 0.042
			var snap := 0.0
			if t < 0.0028:
				t_lp = lerpf(t_lp, rng.randf_range(-1.0, 1.0), 0.5)
				snap = t_lp * (1.0 - t / 0.0028) * 0.36
			t_phase += lerpf(640.0 + t_shift, 960.0 + t_shift, u) * TAU / float(rate)
			var tone := sin(t_phase) * minf(1.0, t * 520.0) * exp(-t * 78.0) * 0.48
			t_mix[i] = snap + tone
		toggle_vars.append(_make_wav(rate, t_mix))

		# Back: gentle warm downward tap (~48 ms).
		var b_count := int(0.048 * float(rate))
		var b_mix := PackedFloat32Array()
		b_mix.resize(b_count)
		var b_phase := 0.0
		var b_shift := float(v - 1) * 14.0
		for i in b_count:
			var t := float(i) / float(rate)
			var u := t / 0.048
			b_phase += lerpf(560.0 + b_shift, 370.0 + b_shift, u) * TAU / float(rate)
			var tone := sin(b_phase) * minf(1.0, t * 380.0) * exp(-t * 68.0) * 0.46
			b_mix[i] = tone
		back_vars.append(_make_wav(rate, b_mix))

	effects["hover"] = _randomized(hover_vars, 1.04, 0.7)
	effects["click"] = _randomized(click_vars, 1.04, 0.7)
	effects["toggle"] = _randomized(toggle_vars, 1.04, 0.7)
	effects["back"] = _randomized(back_vars, 1.04, 0.7)

func _build_footstep_fx() -> void:
	var specs := [
		["step_grass", 0.080],
		["step_stone", 0.068],
		["step_wood", 0.085],
		["step_sand", 0.090],
		["step_snow", 0.095],
		["step_crystal", 0.095],
		["step_nether", 0.088],
		["step_end", 0.092],
		["step_oil", 0.085],
		["step_bush", 0.095],
		["step_land", 0.110],
		["step_giant", 0.190],
		["wing_flap", 0.340],
	]
	for spec in specs:
		var key: String = spec[0]
		var dur: float = spec[1]
		var vars: Array[AudioStreamWAV] = []
		for v in 3:
			vars.append(_synth_step(key, dur, 4100 + key.hash() % 900 + v * 131))
		var pvar := 1.04 if key in ["step_giant", "wing_flap"] else 1.07
		var vvar := 0.8 if key in ["step_giant", "wing_flap"] else 1.1
		effects[key] = _randomized(vars, pvar, vvar)

func _synth_step(kind: String, dur: float, seed_val: int) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur * float(rate))
	var mix := PackedFloat32Array()
	mix.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp := 0.0
	var hp_prev := 0.0
	var phase := 0.0
	var phase2 := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var u := t / dur
		var n := rng.randf_range(-1.0, 1.0)
		var sig := 0.0
		match kind:
			"step_grass":
				lp = lerpf(lp, n, 0.22)
				var rustle := (lp - hp_prev)
				hp_prev = lerpf(hp_prev, lp, 0.10)
				phase += lerpf(115.0, 68.0, minf(1.0, u * 1.6)) * TAU / float(rate)
				sig = sin(phase) * minf(1.0, t * 220.0) * exp(-t * 48.0) * 0.42
				sig += rustle * minf(1.0, t * 140.0) * pow(1.0 - u, 1.6) * 0.34
			"step_stone":
				lp = lerpf(lp, n, 0.42)
				phase += lerpf(240.0, 130.0, minf(1.0, u * 2.0)) * TAU / float(rate)
				phase2 += 1850.0 * TAU / float(rate)
				sig = sin(phase) * minf(1.0, t * 480.0) * exp(-t * 68.0) * 0.44
				sig += sin(phase2) * minf(1.0, t * 650.0) * exp(-t * 170.0) * 0.16
				sig += lp * exp(-t * 95.0) * 0.26
			"step_wood":
				lp = lerpf(lp, n, 0.18)
				phase += lerpf(185.0, 132.0, minf(1.0, u * 1.5)) * TAU / float(rate)
				phase2 += 395.0 * TAU / float(rate)
				sig = sin(phase) * minf(1.0, t * 380.0) * exp(-t * 46.0) * 0.48
				sig += sin(phase2) * minf(1.0, t * 340.0) * exp(-t * 58.0) * 0.22
				sig += lp * exp(-t * 65.0) * 0.14
			"step_sand":
				lp = lerpf(lp, n, 0.34)
				var grit := lp - hp_prev
				hp_prev = lerpf(hp_prev, lp, 0.16)
				phase += lerpf(105.0, 62.0, u) * TAU / float(rate)
				var s_env := minf(1.0, t / 0.012) * pow(1.0 - u, 1.45)
				sig = grit * s_env * 0.56 + sin(phase) * s_env * 0.22
			"step_snow":
				lp = lerpf(lp, n, 0.46)
				var crisp := lp - hp_prev
				hp_prev = lerpf(hp_prev, lp, 0.20)
				var c1 := exp(-pow((u - 0.18) / 0.16, 2.0))
				var c2 := exp(-pow((u - 0.52) / 0.22, 2.0)) * 0.72
				phase += lerpf(95.0, 56.0, u) * TAU / float(rate)
				sig = crisp * (c1 + c2) * 0.55 + sin(phase) * minf(1.0, t * 200.0) * exp(-t * 42.0) * 0.24
			"step_crystal":
				lp = lerpf(lp, n, 0.36)
				phase += lerpf(410.0, 290.0, minf(1.0, u * 1.8)) * TAU / float(rate)
				var ping := (sin(TAU * 2480.0 * t) + 0.65 * sin(TAU * 3310.0 * t)) * exp(-t * 40.0) * 0.09
				sig = sin(phase) * minf(1.0, t * 420.0) * exp(-t * 52.0) * 0.36 + ping + lp * exp(-t * 110.0) * 0.18
			"step_nether":
				lp = lerpf(lp, n, 0.28)
				phase += lerpf(150.0, 72.0, minf(1.0, u * 1.7)) * TAU / float(rate)
				var crackle := lp * (0.65 + 0.35 * signf(sin(t * 920.0 + n))) * exp(-t * 44.0)
				sig = sin(phase) * minf(1.0, t * 300.0) * exp(-t * 45.0) * 0.46 + crackle * 0.34
			"step_end":
				lp = lerpf(lp, n, 0.24)
				phase += lerpf(210.0, 155.0, minf(1.0, u * 1.5)) * TAU / float(rate)
				phase2 += 315.0 * TAU / float(rate)
				sig = sin(phase) * minf(1.0, t * 380.0) * exp(-t * 42.0) * 0.40
				sig += sin(phase2) * exp(-t * 36.0) * 0.20
				sig += sin(TAU * 1620.0 * t) * exp(-t * 140.0) * 0.13 + lp * exp(-t * 85.0) * 0.16
			"step_oil":
				lp = lerpf(lp, n, 0.14)
				phase += lerpf(260.0, 540.0, minf(1.0, u * 1.3)) * TAU / float(rate)
				var env_o := minf(1.0, t * 180.0) * pow(1.0 - u, 1.35)
				sig = sin(phase) * env_o * 0.28 + lp * env_o * 0.56
			"step_bush":
				lp = lerpf(lp, n, 0.50)
				var leaf := lp - hp_prev
				hp_prev = lerpf(hp_prev, lp, 0.22)
				phase += lerpf(108.0, 64.0, u) * TAU / float(rate)
				var env_b := sin(clampf(u, 0.0, 1.0) * PI) * pow(1.0 - u, 0.45)
				sig = leaf * env_b * 0.58 + sin(phase) * minf(1.0, t * 180.0) * exp(-t * 46.0) * 0.20
			"step_land":
				lp = lerpf(lp, n, 0.18)
				phase += lerpf(135.0, 58.0, minf(1.0, u * 1.7)) * TAU / float(rate)
				sig = sin(phase) * minf(1.0, t * 280.0) * exp(-t * 30.0) * 0.62 + lp * exp(-t * 44.0) * 0.28
			"step_giant":
				lp = lerpf(lp, n, 0.12)
				phase += lerpf(88.0, 34.0, minf(1.0, u * 1.4)) * TAU / float(rate)
				sig = sin(phase) * minf(1.0, t * 180.0) * exp(-t * 15.0) * 0.80 + lp * exp(-t * 18.0) * 0.42
			"wing_flap":
				lp = lerpf(lp, n, lerpf(0.08, 0.22, sin(clampf(u, 0.0, 1.0) * PI)))
				var swell := exp(-pow((u - 0.47) / 0.28, 2.0))
				phase += lerpf(72.0, 52.0, u) * TAU / float(rate)
				sig = lp * swell * 0.68 + sin(phase) * swell * 0.28
		mix[i] = sig
	return _make_wav(rate, mix)

func fx(key: String, db_override := -4.5, pitch := 1.0):
	if settings.muted or not effects.has(key):
		return
	var s: AudioStreamPlayer = mixer[slot]
	slot = (slot + 1) % mixer.size()
	s.stream = effects[key]
	s.volume_db = db_override
	s.pitch_scale = pitch
	s.play()

func play_ui(key: String) -> void:
	if settings == null or settings.muted or not effects.has(key):
		return
	if key == "hover":
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_hover_ms < 45:
			return
		_last_hover_ms = now_ms
	var db_map := {"hover": -15.5, "click": -6.5, "toggle": -8.0, "back": -8.5}
	fx(key, float(db_map.get(key, -6.5)), 1.0)

func bind_stage(stage_node: Node3D) -> void:
	unbind_stage()
	if stage_node == null:
		return
	_stage_audio = Node3D.new()
	_stage_audio.name = "SpatialAudioPool"
	stage_node.add_child(_stage_audio)
	for i in POOL3D_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 5.5
		p.max_distance = 36.0
		p.max_db = -2.0
		p.attenuation_filter_cutoff_hz = 4600.0
		p.attenuation_filter_db = -18.0
		p.panning_strength = 1.2
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		_stage_audio.add_child(p)
		_pool3d.append(p)

func unbind_stage() -> void:
	_pool3d.clear()
	_slot3d = 0
	if _stage_audio != null and is_instance_valid(_stage_audio):
		_stage_audio.queue_free()
	_stage_audio = null

func play_3d(key: String, world_pos: Vector3, db_offset := 0.0, pitch := 1.0, max_dist := 36.0, unit_sz := 5.5) -> void:
	if settings == null or settings.muted or _pool3d.is_empty() or not effects.has(key):
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and cam.global_position.distance_squared_to(world_pos) > max_dist * max_dist:
		return
	var chosen: AudioStreamPlayer3D = null
	for p in _pool3d:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = _pool3d[_slot3d]
		_slot3d = (_slot3d + 1) % _pool3d.size()
	if not chosen.is_inside_tree():
		return
	chosen.global_position = world_pos
	chosen.stream = effects[key]
	chosen.volume_db = -4.5 + db_offset
	chosen.pitch_scale = pitch
	chosen.max_distance = max_dist
	chosen.unit_size = unit_sz
	chosen.play()

func surface_at(sim, actor) -> String:
	if sim == null or actor == null or sim.track == null:
		return "stone"
	var track = sim.track
	var pos: Vector3 = actor.pos
	var flat_pos := Vector2(pos.x, pos.z)
	for puddle in track.oil_puddles:
		var py := float(puddle.get("y", 0.0))
		if absf(pos.y - py) <= 2.2:
			var pr := float(puddle.get("r", 3.5))
			if flat_pos.distance_squared_to(Vector2(float(puddle.get("x", 0.0)), float(puddle.get("z", 0.0)))) <= pr * pr:
				return "oil"
	if actor.hidden:
		return "bush"
	if track.mode == "flag" and absf(pos.z) > 60.0 and absf(pos.z) < 110.0:
		return "wood"
	var zkind: String = track.zone_kind(pos.z)
	if track.mode == "run" and absf(pos.x) > 14.0:
		for sb in track.sky_blocks_near(pos.z):
			if absf(pos.x - float(sb.x)) <= float(sb.w) * 0.5 and absf(pos.z - float(sb.z)) <= float(sb.d) * 0.5:
				return "crystal" if zkind in ["crystal", "end"] else "stone"
	match zkind:
		"snow":
			return "snow"
		"canyon":
			return "sand"
		"cave", "crystal":
			return "crystal"
		"nether":
			return "nether"
		"end":
			return "end"
	match track.mode:
		"flag":
			var z_center: float = float(track.zones[track.zone_index(pos.z)].z)
			var on_lane: bool = absf(pos.x) <= 5.5 or absf(absf(pos.x) - track.SIDE_LANE) <= 4.2 or absf(pos.z - z_center) <= 5.0 or (absf(pos.z) >= 225.0 and absf(pos.x) <= 18.0)
			return "stone" if on_lane else "grass"
		"run":
			return "stone" if absf(pos.x) <= 13.5 else "grass"
		"adventure":
			return "stone" if (track.is_safe_camp(pos.z) or absf(pos.x) <= 13.5) else "grass"
	return "stone"

func play_step(sim, actor, is_player: bool) -> void:
	if settings == null or settings.muted or sim == null or actor == null:
		return
	if actor.giant:
		if sim.giant_era() == 2:
			return
		play_3d("step_giant", actor.pos, 1.5, 0.94 if sim.giant_era() == 0 else 1.06, 52.0, 9.0)
		return
	var key := "step_" + surface_at(sim, actor)
	var pitch := 1.0 - 0.02 * float(clampi(int(actor.armor_tier), 0, 4))
	if is_player:
		fx(key, -18.5 if actor.crouch else -12.5, pitch)
	elif actor.zombie:
		play_3d(key, actor.pos, -9.5, 0.85 + float(actor.id % 3) * 0.03, 26.0, 4.8)
	else:
		var db := -13.5 if actor.crouch else -7.5
		play_3d(key, actor.pos, db, (0.98 + float(actor.id % 4) * 0.035) * pitch, 32.0, 5.2)

func play_land(sim, actor, is_player: bool) -> void:
	if settings == null or settings.muted or sim == null or actor == null:
		return
	if is_player:
		fx("step_land", -11.0, 1.0)
	elif not actor.zombie:
		play_3d("step_land", actor.pos, -8.0, 0.98 + float(actor.id % 4) * 0.03, 28.0, 5.0)

func play_wing(actor) -> void:
	if settings == null or settings.muted or actor == null:
		return
	play_3d("wing_flap", actor.pos + Vector3.UP * 2.5, 1.0, 1.0, 58.0, 10.5)

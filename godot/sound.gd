extends Node

const PROMPT_MANIFEST := "res://assets/questions/manifest.json"

var settings: Dictionary
var music := AudioStreamPlayer.new()
var speaker := AudioStreamPlayer.new()
var mixer: Array = []
var slot := 0
var effects := {}
var clips := {}
var reader := ""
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
	for key in ["music","welcome","flag","run","classroom","speed","shield","jump","checkpoint","grab","score","victory","retry","good_job","awesome","try_again","iron_armor","gold_armor","diamond_armor","netherite_armor","sword","pickaxe"]:
		clips[key] = load("res://assets/audio/"+key+".mp3")
	add_child(music)
	add_child(speaker)
	speaker.finished.connect(_after_clip)
	if FileAccess.file_exists(PROMPT_MANIFEST):
		var texts: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROMPT_MANIFEST))
		if texts is Dictionary:
			prompt_texts = texts
	music.stream = clips.music
	music.stream.loop = true
	speaker.volume_db = -0.5
	for i in 8:
		var s := AudioStreamPlayer.new()
		s.volume_db = -4.5
		add_child(s)
		mixer.append(s)
	var specs = {"click":[490,770,0.07],"star":[920,1700,0.14],"tag":[300,980,0.24],"dash":[1300,95,0.24],"jumpFX":[250,640,0.17],"splash":[220,95,0.32],"bolt":[1420,380,0.13],"shock":[240,58,0.36],"slash":[2100,360,0.18],"smash":[340,58,0.26],"hit":[380,75,0.24]}
	for k in specs:
		var args = specs[k]
		effects[k] = sweep(args, 22000.0 if k in ["slash", "smash", "hit", "shock"] else 15000.0)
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
	effects["stage_shift"] = chime([[293.66, 0.0, 0.16], [440.0, 0.06, 0.20], [587.33, 0.12, 0.28], [880.0, 0.18, 0.34]])
	effects["oil_splash"] = oil_splash_fx()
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

func oil_splash_fx() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.34
	var count := int(dur * float(rate))
	var mix := PackedFloat32Array()
	mix.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	var lp := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var u := t / dur
		var env := minf(1.0, t * 40.0) * pow(1.0 - u, 1.4)
		var alpha := lerpf(0.08, 0.28, minf(1.0, u * 1.8))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), alpha)
		mix[i] += lp * env * 0.65
	var bubbles := [
		[0.01, 0.075, 260.0, 620.0],
		[0.065, 0.08, 340.0, 790.0],
		[0.135, 0.085, 430.0, 940.0],
		[0.21, 0.09, 520.0, 1120.0],
	]
	for b in bubbles:
		var start_s: float = b[0]
		var b_dur: float = b[1]
		var f0: float = b[2]
		var f1: float = b[3]
		var i0 := int(start_s * float(rate))
		var len_i := int(b_dur * float(rate))
		var phase := 0.0
		var mod_phase := 0.0
		for k in len_i:
			var idx := i0 + k
			if idx >= count:
				break
			var bt := float(k) / float(rate)
			var bu := bt / maxf(b_dur, 0.01)
			var freq := lerpf(f0, f1, bu * bu)
			mod_phase += freq * 0.35 * TAU / float(rate)
			phase += (freq + sin(mod_phase) * 45.0) * TAU / float(rate)
			var benv := sin(bu * PI) * 0.34
			mix[idx] += sin(phase) * benv
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		bytes.encode_s16(i * 2, int(clampf(mix[i], -0.95, 0.95) * 28000.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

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
	speaker.stop()
	if reader != "":
		DisplayServer.tts_stop()

# Keep just the active puzzle's two optional recordings in memory.
# A changed prompt must never play the old wording, even with a stable ID.
func prepare_question(question: Dictionary) -> void:
	stop()
	prompt_clip = null
	blend_clip = null
	if prompt_texts.get(question.id) == question.prompt:
		prompt_clip = _recording("questions",question.id)
	if question.has("tiles"):
		blend_clip = _recording("blends",question.target)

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

func encourage(word := "", second_miss := false) -> void:
	if settings.muted or not settings.voice:
		return
	stop()
	if not word.is_empty():
		_queue.append({"kind": "word", "key": word})
	_queue.append({"kind": "clip", "key": "try_again" if second_miss else "retry"})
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

func read(text: String):
	if settings.muted or not settings.voice:
		return false
	stop()
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	var voices = DisplayServer.tts_get_voices_for_language("en")
	if voices.is_empty():
		return false
	reader = voices[0]
	DisplayServer.tts_speak(text,reader,96,1.0,0.91)
	return true

func fx(key: String):
	if settings.muted or not effects.has(key):
		return
	var s = mixer[slot]
	slot = (slot+1)%mixer.size()
	s.stream = effects[key]
	s.play()

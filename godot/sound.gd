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
var quiet := false
var prompt_texts: Dictionary = {}
var prompt_clip: AudioStream
var blend_clip: AudioStream
var following_word := ""

func setup(profile: Dictionary):
	settings = profile
	for key in ["music","welcome","flag","run","classroom","speed","shield","jump","checkpoint","grab","score","victory","retry"]:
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
		s.volume_db = -16
		add_child(s)
		mixer.append(s)
	var specs = {"click":[490,770,0.07],"star":[920,1700,0.14],"tag":[300,980,0.24],"dash":[1300,95,0.24],"jumpFX":[250,640,0.17],"splash":[220,95,0.32],"reward":[670,1440,0.3],"retry":[425,310,0.16]}
	for k in specs:
		var args = specs[k]
		effects[k] = sweep(args)
	sync(false)
	say("welcome")

func sweep(args: Array):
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
		bytes.encode_s16(i*2, int(25000*sin(phase)*min(1.0,t*20.0)*pow(1.0-t,1.35)))
	clip.data = bytes
	return clip

func sync(dim: bool):
	quiet = dim
	music.volume_db = -20 if dim else -11
	if settings.muted or not settings.music:
		music.stop()
	elif not music.playing:
		music.play()
	if settings.muted or not settings.voice:
		stop()

func stop():
	following_word = ""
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

func _play(clip: AudioStream, then_word := "") -> void:
	if not clip or settings.muted or not settings.voice:
		return
	stop()
	following_word = then_word
	speaker.stream = clip
	speaker.play()

func _after_clip() -> void:
	# A preview, menu change or mute clears the pending target in stop().
	var word := following_word
	following_word = ""
	if not word.is_empty():
		pronounce(word)

func hear_question(target: String) -> void:
	if prompt_clip:
		_play(prompt_clip,target)
	else:
		pronounce(target)

func sound_out() -> void:
	_play(blend_clip)

func say(key: String):
	_play(clips.get(key))

func pronounce(word: String) -> void:
	if word.is_empty() or settings.muted or not settings.voice:
		return
	if not clips.has(word):
		var path := "res://assets/words/" + word + ".wav"
		if not ResourceLoader.exists(path):
			push_warning("Missing word recording: " + path)
			return
		clips[word] = load(path)
	say(word)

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

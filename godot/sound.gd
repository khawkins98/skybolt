extends Node

var settings: Dictionary
var music := AudioStreamPlayer.new()
var speaker := AudioStreamPlayer.new()
var mixer: Array = []
var slot := 0
var effects := {}
var clips := {}
var reader := ""
var quiet := false

func setup(profile: Dictionary):
	settings = profile
	for key in ["music","welcome","flag","run","classroom","speed","shield","jump","checkpoint","grab","score","victory","retry"]:
		clips[key] = load("res://assets/audio/"+key+".mp3")
	add_child(music)
	add_child(speaker)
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
	speaker.stop()
	if reader != "":
		DisplayServer.tts_stop()

func say(key: String):
	if settings.muted or not settings.voice or not clips.has(key):
		return
	stop()
	speaker.stream = clips[key]
	speaker.play()

func pronounce(word: String) -> void:
	if word.is_empty() or settings.muted or not settings.voice:
		return
	if not clips.has(word):
		clips[word] = load("res://assets/words/"+word+".wav")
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

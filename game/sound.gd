extends Node

# Original procedural audio, no external recordings or licensed melodies.
var music: AudioStreamPlayer
var effects: AudioStreamPlayer
var ambience: AudioStreamPlayer
var volume_music = 45.0
var volume_effects = 55.0
var volume_ambience = 35.0
var sounds = {}
const RATE = 22050

func _ready():
	music = AudioStreamPlayer.new()
	effects = AudioStreamPlayer.new()
	ambience = AudioStreamPlayer.new()
	for player in [music,effects,ambience]:
		add_child(player)
	music.stream = _music()
	ambience.stream = _wind()
	sounds["build"] = _effect(180.0,0.16,true)
	sounds["finish"] = _effect(392.0,0.25,false)
	sounds["trade"] = _effect(660.0,0.22,false)
	sounds["victory"] = _effect(523.25,0.65,false)
	sounds["craft"] = _effect(110.0,0.11,true)
	var config = ConfigFile.new()
	if config.load("user://audio.cfg") == OK:
		volume_music = clampf(float(config.get_value("audio","music",45.0)),0,100)
		volume_effects = clampf(float(config.get_value("audio","effects",55.0)),0,100)
		volume_ambience = clampf(float(config.get_value("audio","ambience",35.0)),0,100)
	_apply()
	music.play()
	ambience.play()

func _wav(data: PackedByteArray, looped: bool) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = data.size()/2
	return stream

func _sample(data: PackedByteArray,index: int,value: float):
	data.encode_s16(index*2,int(clampf(value,-1,1)*32760))

func _music() -> AudioStreamWAV:
	var notes = [261.63,329.63,392.0,440.0,392.0,329.63,293.66,261.63,220.0,261.63,329.63,293.66,261.63,293.66,196.0,261.63]
	var beat = 0.6
	var length = int(notes.size()*beat*RATE)
	var data = PackedByteArray()
	data.resize(length*2)
	for i in range(length):
		var time = float(i)/RATE
		var n = mini(notes.size()-1,int(time/beat))
		var t = fposmod(time,beat)
		var env = minf(t*75.0,1.0)*exp(-t*5.0)*minf((beat-t)*25.0,1.0)
		var freq: float = notes[n]
		var melody = (sin(TAU*freq*t)+0.26*sin(TAU*freq*2.0*t))*env*0.27
		var drone = sin(TAU*130.815*time)*0.035*minf(1.0,minf(time,notes.size()*beat-time)*5)
		_sample(data,i,melody+drone)
	return _wav(data,true)

func _wind() -> AudioStreamWAV:
	var length = RATE*8
	var data = PackedByteArray()
	data.resize(length*2)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1529
	var low = 0.0
	for i in range(length):
		var t = float(i)/RATE
		low = lerpf(low,rng.randf_range(-1,1),0.025)
		var fade = minf(1.0,minf(t,8.0-t)*3)
		var bird = 0.0
		for start in [1.2,3.8,6.1]:
			var dt: float = t-start
			if dt >= 0 and dt < 0.18:
				bird += sin(TAU*(1100*dt+1800*dt*dt))*sin(PI*dt/0.18)*0.045
		_sample(data,i,(low*0.32+bird)*fade)
	return _wav(data,true)

func _effect(freq: float,duration: float,noisy: bool) -> AudioStreamWAV:
	var length = int(RATE*duration)
	var data = PackedByteArray()
	data.resize(length*2)
	var rng = RandomNumberGenerator.new()
	rng.seed = int(freq)
	for i in range(length):
		var t = float(i)/RATE
		var env = minf(t*150,1)*exp(-t*7/duration)
		var tone = sin(TAU*freq*t)+0.35*sin(TAU*freq*1.5*t)
		if noisy:
			tone += rng.randf_range(-0.6,0.6)
		_sample(data,i,tone*env*0.4)
	return _wav(data,false)

func play_effect(name: String):
	if sounds.has(name) and volume_effects > 0:
		effects.stream = sounds[name]
		effects.play()

func _apply():
	music.volume_db = linear_to_db(maxf(volume_music/100,0.0001))
	effects.volume_db = linear_to_db(maxf(volume_effects/100,0.0001))
	ambience.volume_db = linear_to_db(maxf(volume_ambience/100,0.0001))
	music.stream_paused = volume_music <= 0
	ambience.stream_paused = volume_ambience <= 0

func set_volume(value: float,channel: String):
	match channel:
		"music": volume_music = value
		"effects": volume_effects = value
		"ambience": volume_ambience = value
	_apply()
	var config = ConfigFile.new()
	config.set_value("audio","music",volume_music)
	config.set_value("audio","effects",volume_effects)
	config.set_value("audio","ambience",volume_ambience)
	config.save("user://audio.cfg")

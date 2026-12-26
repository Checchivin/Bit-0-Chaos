class_name GameAudio
extends Node

# Local players/mix: no global audio bus changes and no gameplay RNG draws.
const CUES: Dictionary={
	"shot":[10,0.045,0.38,3], "impact":[15,0.065,0.3,2],
	"destroy":[25,0.06,0.55,3], "ui":[30,0.06,0.4,1],
	"upgrade":[40,0.08,0.65,1], "clear":[45,0.15,0.65,1],
	"hit":[80,0.1,0.85,1], "pulse":[70,0.12,0.8,1],
	"pulse_ready":[65,0.15,0.65,1], "boss_warning":[90,0.08,0.85,2],
	"boss_fire":[60,0.09,0.65,2], "boss_open":[75,0.12,0.7,1],
	"phase":[95,0.15,0.85,1], "boss_down":[85,0.15,0.8,1],
	"break":[70,0.08,0.65,2], "shift":[80,0.15,0.75,1],
	"death":[100,0.2,0.85,1]
}
const VOICES: int=12
const ORDINARY_VOICES: int=8
const FADE_SECONDS: float=0.65
const MUSIC_GAIN := 0.72
const FINISHING: Array[String]=["ui","clear","upgrade","boss_down","death","shift"]
var volume: float=0.3 # Legacy volume remains the master control.
var effects_volume: float=0.8
var music_volume: float=0.35
var era: int=0
var loaded_era: int=-1
var context: String="menu"
var combat_paused: bool=false
var voices: Array[Dictionary]=[]
var music_players: Array[AudioStreamPlayer]=[]
var music_weights: Array[float]=[0.0,0.0]
var music_targets: Array[float]=[0.0,0.0]
var music_key: String=""
var active_music: int=0
var cooldowns: Dictionary={}
var cache: Dictionary={}
var duck_left: float=0
var duck_gain: float=1
var output_latency := 0.0
var heartbeat_speed := 1.0
var preview_elapsed := -1.0
var serial: int=0
var peak_voices: int=0
var played: Dictionary={}
var mix_guard: float=1

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	for i: int in range(VOICES):
		var voice := AudioStreamPlayer.new(); add_child(voice)
		voices.append({"player":voice,"cue":"","left":0.0,"priority":0,"gain":0.0,"serial":0,"preview":false})
	for i: int in range(2):
		var music := AudioStreamPlayer.new(); add_child(music); music_players.append(music)

func configure(settings: Dictionary) -> void:
	volume=clampf(float(settings.get("volume",0.3)),0,1)
	effects_volume=clampf(float(settings.get("effects_volume",0.8)),0,1)
	music_volume=clampf(float(settings.get("music_volume",0.35)),0,1)
	if volume*effects_volume<=0:
		stop_preview()
		for voice: Dictionary in voices: stop_voice(voice)
	sync_music(); update_mix()

func clip(name_value: String, music: bool=false) -> AudioStreamWAV:
	var key: String="%d/%s"%[era,name_value]
	if not cache.has(key):
		var stream: AudioStreamWAV=load("res://assets/audio/era_%02d/%s.wav"%[era,name_value])
		if music or name_value.begins_with("music_"):
			stream=stream.duplicate(); stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			# The last silent sample also guards Godot's inclusive WAV decode limit.
			stream.loop_begin=0; stream.loop_end=roundi(stream.get_length()*stream.mix_rate)-1
		cache[key]=stream
	return cache[key]

func set_context(era_value: int, mode: String, paused: bool=false, progress: float=0.0) -> void:
	era_value=Visuals.era(era_value)
	mode=mode if mode in ["menu","combat","boss","shift","silent","unlock"] else "menu"
	if context in ["combat","boss","shift"] and mode not in ["combat","boss","shift"]:
		for voice: Dictionary in voices:
			if not voice.cue in FINISHING: stop_voice(voice)
		cooldowns.clear(); duck_left=0
	if mode=="unlock" and context!="unlock":
		# The fanfare takes the place of the ordinary clear and purchase jingles.
		for voice: Dictionary in voices: stop_voice(voice)
		duck_gain=1.0; duck_left=0.0
	if loaded_era!=era_value:
		era=era_value
		loaded_era=era_value
		# Load once on a style change, rather than on a first combat impact.
		for cue_name: String in CUES: clip(cue_name)
	# Only the two-note vector clock changes playback speed. Keep scored tracks in key.
	heartbeat_speed=1.0
	if era==0 and mode in ["combat","boss"]:
		heartbeat_speed+=clampf(progress,0,1)*0.46
	context=mode; combat_paused=paused
	for voice: Dictionary in voices: voice.player.stream_paused=paused and not voice.preview and voice.cue!="ui"
	for music: AudioStreamPlayer in music_players: music.stream_paused=paused
	sync_music(); update_mix()

func play_cue(name_value: String, preview: bool=false) -> bool:
	if not CUES.has(name_value) or voices.is_empty() or volume*effects_volume<=0: return false
	if combat_paused and name_value!="ui" and not preview: return false
	var cooldown_key: String=("preview_" if preview else "")+name_value
	if float(cooldowns.get(cooldown_key,0))>0: return false
	var rule: Array=CUES[name_value]; var priority: int=int(rule[0]); var critical: bool=priority>=60 and not preview
	var first: int=ORDINARY_VOICES if critical else 0
	var last: int=VOICES if critical else ORDINARY_VOICES
	var selected: int=-1; var same: int=0
	for i: int in range(first,last):
		var voice: Dictionary=voices[i]
		if voice.left<=0:
			if selected<0: selected=i
		elif voice.cue==name_value: same+=1
	if same>=int(rule[3]) or (preview and selected<0): return false
	if selected<0:
		for i: int in range(first,last):
			if int(voices[i].priority)>priority: continue
			if selected<0 or int(voices[i].priority)<int(voices[selected].priority) or (voices[i].priority==voices[selected].priority and int(voices[i].serial)<int(voices[selected].serial)): selected=i
	if selected<0: return false
	var chosen: Dictionary=voices[selected]; stop_voice(chosen)
	serial+=1; chosen.cue=name_value; chosen.priority=priority; chosen.gain=float(rule[2]); chosen.serial=serial; chosen.preview=preview
	chosen.player.stream=clip(name_value); chosen.left=chosen.player.stream.get_length()
	chosen.player.stream_paused=false
	cooldowns[cooldown_key]=float(rule[1]); played[name_value]=int(played.get(name_value,0))+1
	if critical: duck_left=maxf(duck_left,minf(1.0,float(chosen.left)))
	# Set gain before play; even the first audio buffer uses the current settings.
	update_mix(); chosen.player.play()
	peak_voices=maxi(peak_voices,active_voices())
	return true

func active_voices() -> int:
	var count: int=0
	for voice: Dictionary in voices:
		if voice.left>0: count+=1
	return count

func preview_effects() -> void:
	stop_preview()
	if play_cue("shot",true): preview_elapsed=0.0

func stop_preview() -> void:
	if preview_elapsed<0: return
	preview_elapsed=-1.0
	for voice: Dictionary in voices:
		if voice.preview: stop_voice(voice)
	for key: String in cooldowns:
		if key.begins_with("preview_"): cooldowns[key]=0.0

func stop_voice(voice: Dictionary) -> void:
	voice.player.stream_paused=false; voice.player.stop(); voice.player.stream=null
	voice.left=0.0; voice.cue=""; voice.gain=0.0; voice.preview=false

func stop_music(music: AudioStreamPlayer) -> void:
	music.stream_paused=false; music.stop(); music.stream=null; music.pitch_scale=1.0

func reset() -> void:
	preview_elapsed=-1.0; heartbeat_speed=1.0
	for voice: Dictionary in voices: stop_voice(voice)
	for music: AudioStreamPlayer in music_players: stop_music(music)
	music_weights=[0.0,0.0]; music_targets=[0.0,0.0]; music_key=""; context="silent"; combat_paused=false
	cooldowns.clear(); duck_left=0; duck_gain=1; played.clear(); peak_voices=0

func _exit_tree() -> void:
	reset(); cache.clear()

# The art follows the audible beat when the sound driver has a clock.
# Silent play and fixed-step tests advance on the same timeline using delta.
func unlock_position() -> float:
	if context!="unlock" or music_key.is_empty() or AudioServer.get_driver_name()=="Dummy": return -1.0
	var player := music_players[active_music]
	if not player.playing: return -1.0
	return player.get_playback_position()+AudioServer.get_time_since_last_mix()-output_latency

func sync_music() -> void:
	if music_players.is_empty(): return
	if context=="silent" or volume*music_volume<=0:
		for music: AudioStreamPlayer in music_players: stop_music(music)
		music_key=""; music_weights=[0.0,0.0]; music_targets=[0.0,0.0]; return
	var track: String="music_boss" if context=="boss" else "music_combat" if context in ["combat","shift"] else "music_menu"
	if context=="unlock": track="unlock"
	var key: String="%d/%s"%[era,track]
	if key==music_key:
		var current: AudioStreamPlayer=music_players[active_music]
		if context!="unlock" and not combat_paused and current.stream!=null and not current.playing: current.play()
		return
	if context=="unlock": output_latency=AudioServer.get_output_latency()
	var next: int=1-active_music; var music: AudioStreamPlayer=music_players[next]
	stop_music(music); music.stream=clip(track,track!="unlock"); music.volume_db=-80
	music_weights[next]=0; music_targets[next]=1; music_targets[active_music]=0
	active_music=next; music_key=key
	if not combat_paused: music.play()
	music.stream_paused=combat_paused

func update_mix() -> void:
	# Files peak at .6 (FX) / .35 (music). Bound the summed linear peaks even at
	# maximum settings; important cues also duck ordinary FX and the soundtrack.
	var estimate: float=0
	for voice: Dictionary in voices:
		if voice.left>0: estimate+=float(voice.gain)*effects_volume*(0.45 if duck_left>0 and int(voice.priority)<60 else 1.0)*0.6
	for weight: float in music_weights: estimate+=weight*music_volume*MUSIC_GAIN*duck_gain*0.35
	mix_guard=minf(1,0.9/maxf(0.001,estimate))
	for voice: Dictionary in voices:
		var gain: float=volume*effects_volume*float(voice.gain)*mix_guard*(0.45 if duck_left>0 and int(voice.priority)<60 else 1.0)
		voice.player.volume_db=linear_to_db(maxf(0.0001,gain))
	for i: int in range(music_players.size()):
		var gain: float=volume*music_volume*MUSIC_GAIN*music_weights[i]*duck_gain*mix_guard
		music_players[i].volume_db=linear_to_db(maxf(0.0001,gain))

func _process(delta: float) -> void:
	for voice: Dictionary in voices:
		if combat_paused and not voice.preview and voice.cue!="ui": continue
		voice.left=maxf(0,float(voice.left)-delta)
		if voice.left<=0 and not str(voice.cue).is_empty(): stop_voice(voice)
	for key: String in cooldowns:
		if not combat_paused or key=="ui" or key.begins_with("preview_"): cooldowns[key]=maxf(0,float(cooldowns[key])-delta)
	# Stagger the settings audition so each cue can be heard, even while paused.
	if preview_elapsed>=0:
		var previous := preview_elapsed
		preview_elapsed+=delta
		if previous<0.22 and preview_elapsed>=0.22: play_cue("destroy",true)
		if previous<0.69 and preview_elapsed>=0.69: play_cue("pulse",true)
		if previous<1.60 and preview_elapsed>=1.60: play_cue("pulse_ready",true)
		if preview_elapsed>=2.4: stop_preview()
	if not combat_paused:
		var current := music_players[active_music]
		if not music_key.is_empty() and not is_equal_approx(current.pitch_scale,heartbeat_speed):
			current.pitch_scale=move_toward(current.pitch_scale,heartbeat_speed,delta*0.55)
		duck_left=maxf(0,duck_left-delta)
		duck_gain=move_toward(duck_gain,0.35 if duck_left>0 else 1.0,delta*(6 if duck_left>0 else 1.5))
		var fade := 0.10 if context=="unlock" else FADE_SECONDS
		for i: int in range(music_players.size()):
			music_weights[i]=move_toward(music_weights[i],music_targets[i],delta/fade)
			if music_targets[i]==0 and music_weights[i]==0: stop_music(music_players[i])
	sync_music(); update_mix()

extends RefCounted
## Rail-local movement on the same simulation clock as the rush timer.
## One little-endian word per sample: position in eighths of a pixel and two cues.
const RATE := 60
const MAX_FRAMES := 32768
const POSITION := 0x0fff
const SHOT := 0x1000
const PULSE := 0x2000
var seed_value: int
var levels: Array[int]=[]
var frames := PackedByteArray()
var stride := 1
var cues := 0
# A split is rounded to hundredths. Recover its original 60 Hz tick before
# converting to the recording's sample stride, including compacted replays.
var start_tick := 0
# At 60 Hz the hundredth-of-a-second rounding pattern repeats every three
# ticks. A standalone leg retains that phase but plays from its own frame zero.
var clock_phase := 0

func same_recording(other: RefCounted) -> bool:
	return other!=null and seed_value==other.seed_value and levels==other.levels \
		and stride==other.stride and clock_phase==other.clock_phase and frames==other.frames

func seek_split(centiseconds: int) -> void:
	start_tick=roundi(centiseconds*0.01*RATE)
	clock_phase=start_tick%3

func begin(seed_id: int, ship: Array, start_x: float = 192) -> void:
	seed_value=seed_id
	levels.assign(ship)
	append_frame(start_x)

func append_frame(x: float) -> void:
	var word := roundi(x*8) | cues
	frames.append(word & 255)
	frames.append(word >> 8)
	cues=0

func capture(seconds: float, x: float) -> void:
	# Normally one frame per physics tick. Resample longer simulation steps.
	var tick := roundi(seconds*RATE)
	while tick>=frames.size()/2*stride:
		if frames.size()==MAX_FRAMES*2: compact()
		var pending := tick/stride-frames.size()/2+1
		if pending>1:
			var previous := (frames.decode_u16(frames.size()-2) & POSITION)/8.0
			var events := cues
			cues=0
			append_frame(lerpf(previous,x,1.0/pending))
			cues=events
		else:
			append_frame(x)

func compact() -> void:
	# Bound memory even if a player leaves a fight running indefinitely.
	for offset in range(0,frames.size(),4):
		var pair := frames.decode_u16(offset) | (frames.decode_u16(offset+2) & (SHOT | PULSE))
		frames.encode_u16(offset/2,pair)
	frames.resize(frames.size()/2)
	stride*=2

func frame_at(seconds: float) -> int:
	return clampi(floori((start_tick+seconds*RATE)/stride+0.00001),0,frames.size()/2-1)

func position_at(seconds: float) -> float:
	var index := frame_at(seconds)
	var a := frames.decode_u16(index*2) & POSITION
	var b := frames.decode_u16(mini(index*2+2,frames.size()-2)) & POSITION
	return lerpf(a,b,clampf((start_tick+seconds*RATE)/stride-index,0,1))/8.0

func recent_cues(seconds: float) -> int:
	var found := 0
	var first := frame_at(seconds-0.08)
	if start_tick>0: first=maxi(first,frame_at(0)+1)
	for index in range(first,frame_at(seconds)+1):
		found |= frames.decode_u16(index*2)
	return found & (SHOT | PULSE)

func encode(finish: int) -> Dictionary:
	if not matches_duration(finish): return {}
	return {"seed":seed_value,"levels":levels,"stride":stride,"path":Marshalls.raw_to_base64(frames)}

func encode_practice(finish: int) -> Dictionary:
	var data := encode(finish)
	if not data.is_empty(): data.phase=clock_phase
	return data

func decode_practice(data: Variant, finish: int) -> bool:
	if not data is Dictionary or not whole(data.get("phase"),0,2): return false
	if not decode(data,finish): return false
	clock_phase=int(data.phase)
	return true

func matches_duration(finish: int) -> bool:
	return frames.size()>=4 and absf((frames.size()/2-1)*stride-finish*0.01*RATE)<stride+0.31

static func whole(value: Variant, low: int, high: int) -> bool:
	return (value is float or value is int) and value>=low and value<=high and int(value)==value

func decode(data: Variant, finish: int) -> bool:
	if not data is Dictionary or not whole(data.get("seed"),1,100000000): return false
	if not data.get("levels") is Array or data.levels.size()!=3: return false
	for level: Variant in data.levels:
		if not whole(level,0,100000): return false
	if not whole(data.get("stride"),1,65536): return false
	if not data.get("path") is String or data.path.is_empty() or data.path.length()>87384: return false
	stride=int(data.stride)
	if stride & (stride-1): return false
	if data.path.length()%4!=0 or not RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}\\z").search(data.path): return false
	frames=Marshalls.base64_to_raw(data.path)
	if frames.size()%2!=0 or frames.size()>MAX_FRAMES*2 or not matches_duration(finish): return false
	for offset in range(0,frames.size(),2):
		var word := frames.decode_u16(offset)
		var x := word & POSITION
		if x<160 or x>2912 or word>0x3fff: return false
	seed_value=int(data.seed)
	levels.assign(data.levels)
	return true

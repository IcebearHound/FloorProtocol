extends RefCounted
## Mono PCM, 24 kHz. A switchboard reads the *current* bill or parcel
## digits; the story never borrows the numbers from a recorded playthrough.
const Tape=preload("res://scripts/campaign/night_line.gd")
const DIR="res://assets/fieldwork/exchange/"
const RATE=24000
const DIGIT_TAKES=["digit","digit_hold","digit","digit_end"]
const DIGIT_GAPS=[10,105,10,144]
const CHANNEL="应急广播第一频道"

static func splice(parts: Array) -> AudioStreamWAV:
	var bytes=PackedByteArray()
	for cue in parts:
		if cue is int:
			var pause=PackedByteArray()
			pause.resize(int(RATE*cue/1000.0)*2)
			pause.fill(0)
			bytes.append_array(pause)
		else:
			var clip=load(DIR+cue+".wav") as AudioStreamWAV
			if not clip or clip.stereo or clip.mix_rate!=RATE or clip.format!=AudioStreamWAV.FORMAT_16_BITS:
				push_error("Bad night-line take: "+str(cue))
				return null
			bytes.append_array(clip.data)
	var stream=AudioStreamWAV.new()
	stream.mix_rate=RATE
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.data=bytes
	return stream

# Leave the digit last in each filename: extension_cues reveals that
# digit when its own PCM starts, including in a repeated pair like 1111.
static func number(intro: String,value: String) -> Array:
	var out=[intro,70]
	if value.length()!=DIGIT_TAKES.size(): return []
	for i in value.length():
		if value[i] not in "0123456789": return []
		out.append(DIGIT_TAKES[i]+value[i])
		out.append(DIGIT_GAPS[i])
	out.append(intro+"_tail")
	return out

static func sample(f: Dictionary,key: String,track: String,answer=false) -> AudioStreamWAV:
	var actual=Tape.channel(f,key)==track
	if answer: return splice([key+("_reach" if actual else "_loop")])
	var cue=key+("_hot" if actual else "_cold")
	if key=="waybill": return splice(number(cue,str(f.codes.order)))
	# Older fixtures predate the recorded station. Never speak the wrong
	# channel over a valid legacy transcript.
	if key=="carrier" and f.codes.frequency!=CHANNEL: return null
	return splice([cue])

static func bleed_parts(f: Dictionary,n: int) -> Array:
	if n==0: return number("operator",str(f.codes.parcel).right(4))
	if n==1: return ["other_steps" if f.branches.get("visitors","")=="open" else "other_order"]
	return ["below"]

static func extension_cues(f: Dictionary,route: String) -> Array:
	if route=="exchange_101":
		return [[0.,"送到一〇一。"],[1.26,"麻烦您再说一遍。"],[3.15,"跟刚才一模一样。"]]
	var words="尾号 "
	var cues=[[0.,words+"····"]]
	var at=0.
	# Use the same per-campaign take list as the call audio. A digit
	# must not appear in the subtitles while the operator draws breath.
	for part in number("operator",str(f.codes.parcel).right(4)):
		if part is int: at+=part*.001; continue
		if part.begins_with("digit"):
			words+=part.right(1)
			cues.append([at,words+"·".repeat(7-words.length())])
		elif part=="operator_tail":
			cues.append([at,words+" 的包裹，"])
			cues.append([at+.79,"收件人一直没挂电话。"])
		at+=load(DIR+part+".wav").get_length()
	return cues

static func has_fact(f: Dictionary,key: String) -> bool:
	return key in ["switchboard_leak","exchange_carbon","exchange_101"] or key.begins_with("line_") and f.get("night_line",{}).has(key.trim_prefix("line_"))

static func replay(f: Dictionary,key: String) -> AudioStreamWAV:
	if key=="exchange_carbon": return splice(number("operator",str(f.codes.parcel).right(4)))
	if key=="exchange_101": return splice(["other_order"])
	if key=="switchboard_leak":
		return splice(bleed_parts(f,0)+[440]+bleed_parts(f,1)+[590]+bleed_parts(f,2))
	var id=key.trim_prefix("line_")
	return sample(f,id,f.night_line[id],true)

static func envelope(audio: AudioStreamWAV,columns=146) -> PackedFloat32Array:
	var peaks=PackedFloat32Array()
	if not audio: return peaks
	var data=audio.data
	var frames=data.size()/2
	peaks.resize(columns)
	for i in columns:
		var amp=0.
		for j in range(i*frames/columns,(i+1)*frames/columns,12):
			amp=maxf(amp,absf(data.decode_s16(j*2)/32768.))
		peaks[i]=clampf(sqrt(amp),.03,1.)
	return peaks

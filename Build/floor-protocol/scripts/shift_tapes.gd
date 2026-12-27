extends RefCounted
## The handwriting, team archive, speech and seek markers use a single reel ID.
## A physical tape can change owners. Reviewing it never changes its slot.
const LABELS=["签到簿","红框门","储物间","三秒钟","隔着门"]
const KEYS=["tape_0","tape_1","tape_2","tape_3","tape_4"]
const SOURCES=[
	"res://assets/night_round/watch_01.wav",
	"res://assets/night_round/watch_02.wav",
	"res://assets/night_round/watch_03.wav",
	"res://assets/night_round/watch_04.wav",
	"res://assets/night_round/watch_05.wav",
]
const CUES=[
	[[0.,"昨晚签到簿上，就八个名字。"],[3.94,"我数了三遍。"],[5.92,"每次数到八，"],[7.47,"身后就有人，替我数了个九。"]],
	[[0.,"到红框门前，把终端收起来。"],[3.27,"先看灯。"],[4.79,"黄灯一亮，就关手电。"],[7.51,"蹲着过门，别光顾着看屏幕。"]],
	[[0.,"我把柜门关上了。"],[2.39,"我憋着气，"],[3.95,"听见外头，有人在喘。"],[7.93,"等会儿。"],[10.34,"是在柜子里面。"]],
	[[0.,"那台诱饵录音机，"],[1.8,"按下去得等三秒才响。"],[4.26,"按完就走，别站那儿等。"],[7.39,"静默的时候，千万别开。"]],
	[[0.,"躲柜子的时候，别让它看见。"],[3.8,"它记得你在哪儿。"],[5.72,"刚才，隔着柜门，"],[8.39,"它又数了个九。"]],
]

static func descriptions() -> Array:
	var entries=[]
	for i in KEYS.size():
		var line="录音 %02d · %s：" % [i+1,LABELS[i]]
		for pair in CUES[i]: line+=pair[1]
		entries.append(line)
	return entries

static func cue(id: int,pos: float) -> int:
	for index in range(CUES[id].size()-1,0,-1):
		if pos>=CUES[id][index][0]: return index
	return 0

static func available(originals: Array) -> Array[int]:
	var ids: Array[int]=[]
	for key in originals:
		var i=KEYS.find(key)
		if i>=0 and i not in ids: ids.append(i)
	return ids

# Decode with the engine: imported reels use QOA, not raw PCM. Use a
# detached transport so opening the deck cannot move the live playhead.
static var meter={}
static func envelope(voice: AudioStream, bars: int) -> PackedFloat32Array:
	var key=voice.resource_path+":"+str(bars)
	if meter.has(key): return meter[key]
	var preview=voice.instantiate_playback()
	var values=PackedFloat32Array()
	var frames=roundi(voice.get_length()*AudioServer.get_mix_rate()/4./bars)
	preview.start()
	for i in bars:
		var band=preview.mix_audio(4.,frames)
		var level=0.
		for j in range(0,band.size(),5): level=maxf(level,absf(band[j].x))
		values.append(minf(1.,sqrt(level*1.65)))
	preview.stop()
	meter[key]=values
	return values

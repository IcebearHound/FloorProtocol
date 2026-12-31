extends RefCounted
## The desk handset echoes the dining room without loading its actors.
const STROKES=[.095,.39,.69]

# Short pairs of pitched ceramic modes with a dry wooden onset.
static func clink(hz: float) -> AudioStreamWAV:
	var data=PackedByteArray(); var rate=22050
	data.resize(int(.46*rate)*2)
	var phase=TAU*hz
	for i in data.size()/2:
		var t=float(i)/rate
		var knock=.21*exp(-100*t)*sin(phase*t*.41+sin(t*9081))
		var ring=.35*sin(phase*t)*exp(-14.*t)+.19*sin(phase*t*2.592)*exp(-22.*t)+.13*sin(phase*t*4.37)*exp(-35.*t)
		data.encode_s16(i*2,int((ring+knock)*minf(1.,t*1800.)*32767))
	var stream=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS; stream.mix_rate=rate; stream.data=data
	return stream

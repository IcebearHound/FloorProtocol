extends RefCounted
## Short mechanical effects. One casting of each per landing, never an
## ambient loop. Keep the transients in the source so 3D falloff, SFX
## volume and the optional directional hearing ring agree.
const RATE=22050

static func room(dry: PackedFloat32Array) -> AudioStreamWAV:
	# Hard early returns from tile and a much softer, damped stairwell.
	var data=PackedByteArray()
	data.resize(dry.size()*2)
	var tail=0.
	for i in dry.size():
		var pulse=dry[i]
		if i>403: pulse-=dry[i-403]*.23
		if i>827: pulse+=dry[i-827]*.165
		if i>1817: tail=lerpf(tail,dry[i-1817],.32)
		dry[i]=pulse+.32*tail
		var edge=minf(1.,(dry.size()-i)/882.)
		data.encode_s16(2*i,roundi(tanh(dry[i])*edge*30760.))
	var take=AudioStreamWAV.new()
	take.format=AudioStreamWAV.FORMAT_16_BITS; take.mix_rate=RATE; take.data=data
	return take

static func contact(open: bool) -> AudioStreamWAV:
	# Insulator arc and contactor chatter over the winding running down.
	# Re-engagement has a harder double latch, no arc, and a rising fan.
	var noise=RandomNumberGenerator.new(); noise.seed=70 if open else 73
	var samples=PackedFloat32Array()
	samples.resize(roundi(RATE*(1.38 if open else 1.11)))
	var phase=0.
	var low=0.
	for i in samples.size():
		var t=float(i)/RATE
		var grain=noise.randf_range(-1.,1.)
		low=lerpf(low,grain,.22)
		var u=t-(.136 if open else .068)
		var latch=exp(-t*16.)+(.64*exp(-u*27.) if u>0. else 0.)
		var metal=sin(TAU*(126.-45.*minf(t,.1))*t)+.24*sin(TAU*411.*t)
		var x=(low*2.23+metal*.97)*latch
		var speed=smoothstep(0.,1.1,t)
		phase+=TAU*lerpf(43.,108.,1.-speed if open else speed)/RATE
		x+=(sin(phase)+.22*sin(2.*phase)+low*.53)*.35*(1.-smoothstep(.13,.92,t))
		if open:
			var arc=maxf(0.,cos(100.*PI*t))
			x+=(grain-low)*arc*exp(-t*13.)*1.25
		samples[i]=x*minf(1.,t*780.)
	return room(samples)

static func bleed() -> AudioStreamWAV:
	# High-pass compressed-air spit, then a lower, decaying rush. The
	# solenoid closes before the opposing relay pulls in at 840 ms.
	var noise=RandomNumberGenerator.new()
	noise.seed=7124
	var samples=PackedFloat32Array()
	samples.resize(roundi(RATE*.87))
	var smooth=0.
	var filter=0.
	for i in samples.size():
		var t=float(i)/RATE
		var x=noise.randf_range(-1.,1.)
		smooth=lerpf(smooth,x,.73-.42*t)
		filter=lerpf(filter,smooth,.11)
		var rush=smoothstep(0.,.046,t)*(1.-smoothstep(.35,.8,t))
		var catch=exp(-t*79.)+.64*exp(-absf(t-.747)*106.)
		samples[i]=(smooth-filter)*rush*.67+(x*.32+sin(586.*t)*.43)*catch
	return room(samples)

static func horn() -> AudioStreamWAV:
	# A single interrupted pressure sweep; the second call comes from a
	# different wall. Avoid a bell attack (reserved for the stillness rule).
	var samples=PackedFloat32Array()
	samples.resize(roundi(RATE*1.88))
	var phase=0.
	for i in samples.size():
		var t=float(i)/RATE
		var u=t if t<.83 else t-.83
		var pressure=smoothstep(0.,.16,u)*(1.-smoothstep(.46,.77,u))
		phase+=TAU*(466.+265.*pressure+4.*sin(51.*t))/RATE
		var voice=sin(phase)+.37*sin(phase*2.013)+.21*sin(phase*3.002)
		samples[i]=voice*.63*pressure*(.94+.06*cos(104.*t))
	return room(samples)

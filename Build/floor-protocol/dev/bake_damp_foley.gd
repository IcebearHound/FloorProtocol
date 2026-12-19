extends SceneTree
## Original, mono field effects. Store PCM resources for positional playback;
## no generation, extra processing thread or sound library during a game.
const RATE=32000
var dice=RandomNumberGenerator.new()
var bed=0.
var mid=0.
var grain=0.

func _initialize():
	call_deferred("bake")

func bake():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): quit(2); return
	dice.seed=410907
	for key in ["step_wet","bed_drip","bed_ring"]:
		var length={"step_wet":.54,"bed_drip":1.13,"bed_ring":1.37}[key]
		var pcm=PackedFloat32Array()
		var peak=.0001
		bed=0.; mid=0.; grain=0.
		for i in int(RATE*length):
			var t=i/float(RATE)
			var noise=dice.randf_range(-1.,1.)
			grain+=.46*(noise-grain)
			mid+=.13*(grain-mid)
			bed+=.038*(mid-bed)
			var s=0.
			match key:
				"step_wet":
					s=step(t)
				"bed_drip":
					s=drop(t-.043,1020.,.94)+drop(t-.076,2653.,.24)+drop(t-.11,1783.,.126)
					s+=drop(t-.696,837.,.89)+drop(t-.727,1278.,.23)+drop(t-.806,3012.,.09)
					s+=.68*(mid-bed)*(tail(t-.042,.063)+tail(t-.687,.079))
				"bed_ring":
					s=buzz(t-.096,.32)+.89*buzz(t-.566,.39)
			s*=smoothstep(0.,.003,t)*smoothstep(0.,.081,length-t)
			pcm.append(s)
			peak=maxf(peak,absf(s))
		var bytes=PackedByteArray()
		bytes.resize(pcm.size()*2)
		var energy=0.
		for i in pcm.size():
			var delayed=pcm[i]
			# Two irregular early returns off plaster and wood.
			if i>716: delayed+=.176*pcm[i-716]
			if i>1317: delayed-=.083*pcm[i-1317]
			if key=="bed_drip":
				if i>1981: delayed+=.11*pcm[i-1981]
				if i>3711: delayed+=.047*pcm[i-3711]
			delayed=tanh(delayed/peak*1.39)*.84
			energy+=delayed*delayed
			bytes.encode_s16(i*2,roundi(delayed*32767.))
		var stream=AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=RATE
		stream.data=bytes
		var target=folder.path_join("landing-"+key+".res")
		if ResourceSaver.save(stream,target,ResourceSaver.FLAG_COMPRESS)!=OK: quit(1); return
		var copy=ResourceLoader.load(target,"",ResourceLoader.CACHE_MODE_IGNORE)
		if not copy is AudioStreamWAV or copy.data!=stream.data: quit(1); return
		if stream.save_to_wav(folder.path_join(key+".wav"))!=OK: quit(1); return
		print("LANDING ",key," seconds=",copy.get_length()," dBFS=",linear_to_db(sqrt(energy/pcm.size())))
	quit(0)

func tail(t: float,length: float) -> float:
	return 0. if t<0. else smoothstep(0.,.003,t)*exp(-t/length)

func drop(t: float,start: float,gain: float) -> float:
	if t<0. or t>.26: return 0.
	var phase=TAU*start*(t-.0068*(1.-exp(-65.*t)))
	var splash=tail(t,.012)*(1.12*grain+.19*sin(phase*1.64))
	var bubble=tail(t-.002,.011)*(.28*sin(phase)+.61*sin(phase*.591))
	return gain*(splash+bubble+.24*sin(TAU*177.*t)*tail(t,.049))

func step(t: float) -> float:
	var heel=tail(t-.025,.076)
	var toe=tail(t-.141,.056)
	var sole=sin(TAU*(67.*t+.973*(1.-exp(-33.*t))))
	var creak=sin(TAU*(156.*t+.82*(1.-exp(-26.*t))))
	var wet=(grain-mid)*(.2*heel+.38*toe+.22*tail(t-.2,.057))
	return (.74*heel+.49*toe)*(.48*sole+.16*creak+2.1*bed+.41*mid)+wet+drop(t-.133,1614.,.18)+drop(t-.208,1115.,.27)+drop(t-.262,2331.,.12)

func buzz(t: float,length: float) -> float:
	if t<0. or t>length+.24: return 0.
	var attack=smoothstep(0.,.055,t)
	var stop=maxf(0.,t-length)
	var phase=TAU*(155.*t-.94*(1.-exp(-42.*t))-73.*stop*stop)+.24*sin(35.*t)
	var case_rattle=sin(phase)+.331*sin(phase*2.+.3)+.087*sin(phase*4.01)
	var cloth=mid*.35+bed*1.16
	return (.41*case_rattle+cloth)*attack*exp(-20.*stop)*(.87+.13*cos(61.*t))+.25*tail(t,.04)*(mid+sin(t*552.))

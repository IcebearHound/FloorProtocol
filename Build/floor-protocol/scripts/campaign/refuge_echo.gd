extends RefCounted
## The first visitor at the front door borrows the player's timing from
## the laundry, not a voice recording. The imitation never damages a door.
const Rhythm=preload("res://scripts/campaign/drum_rhythm.gd")
const PAUSE=.94

static func replies(f: Dictionary) -> Array:
	return Rhythm.reply(f.world.get("laundry",{}))

static func calling(door: Dictionary,f: Dictionary,now: float) -> bool:
	if door.hit_at>=0: return false
	if not door.has("reply_at"): door.reply_at=now
	return door.reply_at>=0. and now-float(door.reply_at)<float(replies(f).back())+PAUSE

static func interval(door: Dictionary,garage: bool) -> float:
	# A pair of blows, then the weight comes off the panel. Each group
	# still takes six seconds. Spent catches already encode the phase.
	var blows=roundi((100.-door.strength-door.charge)*.5)+15*int(door.uses)
	if door.has("washer"): blows+=3-int(door.washer)
	return ([2.4,2.16,1.44] if garage else [2.08,1.04,2.88])[posmod(blows,3)]

# Different resonances for a fingertip, solid door and loose steel slats.
static func impact(tap: bool,garage: bool) -> AudioStreamWAV:
	var clip=AudioStreamWAV.new()
	clip.mix_rate=24000; clip.format=AudioStreamWAV.FORMAT_16_BITS
	var rng=RandomNumberGenerator.new(); rng.seed=409
	var data=PackedByteArray()
	var frames=6000 if tap else 14400
	data.resize(2*frames)
	var pitch=181. if tap else 63. if garage else 79.
	var grain=0.
	for i in frames:
		var t=float(i)/clip.mix_rate
		var angle=TAU*pitch*t
		var tone=.42*sin(angle+1.2*(1.-exp(-t*66.)))+.18*sin(2.71*angle)+.12*sin(4.47*angle)
		var sample_value=tone*exp(-t*(34. if tap else 14.))
		var noise=rng.randf_range(-1.,1.)
		grain=lerpf(grain,noise,.31)
		sample_value+=(.69*grain+.17*noise)*exp(-t*(176. if tap else 73.))
		# The shoe catches a moment after the panel flexes. Loose steel
		# slats then settle independently rather than ringing like a bell.
		if not tap and t>.037:
			var delay=t-.037
			var edge=.17*sin(8.71*angle)+.1*sin(21.1*angle)+.39*noise
			sample_value+=edge*exp(-delay*72.)
			if garage:
				var phase=fmod(delay*(1.+delay*2.),.073)
				sample_value+=exp(-delay*6.)*exp(-phase*41.)*(.16*sin(11.92*angle)+.64*grain+.19*noise)
		data.encode_s16(2*i,roundi(clampf(sample_value,-1.,1.)*30900.))
	clip.data=data
	return clip

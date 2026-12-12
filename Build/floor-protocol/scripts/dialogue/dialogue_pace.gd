extends RefCounted
## One tempo contract for voice playback, caption lifetime and repair scheduling.
const SPEECH_RATE=1.20
const TEXT_RATE=60.0
const READING_RATE=8.0
const MIN_TEXT_CAPTION=2400
const MAX_TEXT_CAPTION=12000
const MIN_CAPTION=1600
const CAPTION_TAIL=150
const BUS="DialogueTempo"

static func voice_bus() -> String:
	if AudioServer.get_bus_index(BUS)<0:
		AudioServer.add_bus()
		var index=AudioServer.bus_count-1
		AudioServer.set_bus_name(index,BUS)
		AudioServer.set_bus_send(index,"Voice")
		# Playback changes tempo; compensate the pitch so character voices stay familiar.
		var effect=AudioEffectPitchShift.new(); effect.pitch_scale=1.0/SPEECH_RATE
		AudioServer.add_bus_effect(index,effect)
	return BUS

static func caption_ms(characters: int,seconds: float=0.0) -> int:
	# Reveal can be fast without making an unvoiced instruction disappear.
	return maxi(MIN_CAPTION,int(seconds/SPEECH_RATE*1000)+CAPTION_TAIL) if seconds>0 else clampi(int(float(characters)/READING_RATE*1000)+650,MIN_TEXT_CAPTION,MAX_TEXT_CAPTION)

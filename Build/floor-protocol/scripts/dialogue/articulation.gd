extends RefCounted
## One live voice per transcript. The playback head, not elapsed caption
## time, controls the original skinned lips of the authored speaker.
const Curves=preload("res://scripts/dialogue/speech_curves.gd")
var current: MeshInstance3D
var track=PackedByteArray()
var pieces: Array[PackedByteArray]=[]

func clear():
	if is_instance_valid(current):
		current.set_instance_shader_parameter(&"speech",Vector2.ZERO)
	current=null
	track=PackedByteArray()
	pieces.clear()

func begin(clip: Dictionary,avatar):
	clear()
	if not is_instance_valid(avatar) or not is_instance_valid(avatar.get("detailed_face")): return
	# Both the spoken registration number and the four digits on the
	# repair slip are playlists. Never slide the suffix over a missing digit.
	for file in clip.get("files",[clip.get("file","")]):
		var encoded=Curves.CLIPS.get(file,"")
		if encoded.is_empty():
			pieces.clear()
			return
		pieces.append(Marshalls.base64_to_raw(encoded))
	if pieces.is_empty(): return
	track=pieces[0]
	current=avatar.detailed_face

func frame(i: int) -> Vector2:
	var packed=track[i]
	return Vector2(packed>>4,packed&15)/15.

func follow(voice,avatar):
	if track.is_empty(): return
	if not is_instance_valid(avatar) or not is_instance_valid(current) or avatar.get("detailed_face")!=current or not voice.active:
		clear()
		return
	# Asynchronous loads and audio-device pauses do not advance a mouth.
	if not voice.player.playing: return
	var seconds=float(voice.player.get_playback_position())
	if pieces.size()>1:
		# Playback position is cumulative. Use actual stream durations, not
		# the padded final FFT frame of each digit or the subtitle clock.
		if voice.sequence_streams.size()!=pieces.size():
			clear()
			return
		var part=0
		while part+1<pieces.size():
			var duration=float(voice.sequence_streams[part].get_length())
			if seconds<duration: break
			seconds-=duration
			part+=1
		track=pieces[part]
	var at=maxf(0.,seconds)*Curves.HZ
	var i=clampi(floori(at),0,track.size()-1)
	var shape=frame(i).lerp(frame(mini(i+1,track.size()-1)),smoothstep(i,i+1.,at))
	current.set_instance_shader_parameter(&"speech",shape)
	if shape.x>.36:
		var pose=avatar.get("conversation_pose")
		if is_instance_valid(pose): pose.voiced()

extends RefCounted
## One live voice per transcript. The playback head, not elapsed caption
## time, controls the original skinned lips of the authored speaker.
const Curves=preload("res://scripts/dialogue/speech_curves.gd")
var current: MeshInstance3D
var track=PackedByteArray()

func clear():
	if is_instance_valid(current):
		current.set_instance_shader_parameter(&"speech",Vector2.ZERO)
	current=null
	track.clear()

func begin(clip: Dictionary,avatar):
	clear()
	if not is_instance_valid(avatar) or not is_instance_valid(avatar.get("detailed_face")): return
	var encoded=Curves.CLIPS.get(clip.get("file",""),"")
	if encoded.is_empty(): return
	track=Marshalls.base64_to_raw(encoded)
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
	var at=float(voice.player.get_playback_position())*Curves.HZ
	var i=clampi(floori(at),0,track.size()-1)
	var shape=frame(i).lerp(frame(mini(i+1,track.size()-1)),smoothstep(i,i+1.,at))
	current.set_instance_shader_parameter(&"speech",shape)

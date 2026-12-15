extends Node3D
## Both the window and the door return a mirrored phrase. The room clock
## owns every beat; changing surfaces or leaving the room cancels it.
signal struck(uv: Vector2, answering: bool, extra: bool)

const SILENCE=.82
const EXTRA_DELAY=.68
const MAX_TAPS=7
var taps: Array[Vector3]=[]
var answer=-1
var next_beat=0.
var last_hit=Vector3(.5,.5,-10.)
var last_reply=-10.
var reply_age=10.
var response=false

func cancel():
	taps.clear()
	answer=-1
	last_hit.z=-10.; last_reply=-10.; reply_age=10.
	response=false

func knock(at: float,uv: Vector2):
	if at-last_hit.z<.105 and answer<0: return
	if answer>=0 or taps.size()>=MAX_TAPS or reply_age<5.4: cancel()
	last_hit=Vector3(uv.x,uv.y,at)
	taps.append(last_hit)
	next_beat=at+SILENCE
	struck.emit(uv,false,false)

func advance_phrase(at: float):
	reply_age=at-last_reply
	if taps.is_empty() or at<next_beat: return
	answer+=1
	var extra=answer==taps.size()
	var note=taps[mini(answer,taps.size()-1)]
	var point=Vector2(1.-note.x,note.y)
	if extra:
		# One more knock than the player made. Three taps wake a visitor.
		response=taps.size()==3
		last_reply=at; reply_age=0.
		point=_extra_point(point)
		taps.clear(); answer=-1
	else:
		next_beat+=taps[answer+1].z-note.z if answer+1<taps.size() else EXTRA_DELAY
	last_hit=Vector3(point.x,point.y,at)
	struck.emit(point,true,extra)

func _extra_point(mirrored: Vector2) -> Vector2:
	return mirrored

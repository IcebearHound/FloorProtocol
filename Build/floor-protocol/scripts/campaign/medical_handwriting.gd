extends "res://scripts/campaign/paper_writing.gd"
const DIGITS=[
	[[6,0, 3,1, 1,5, 0,11, 1,15, 4,16, 7,14, 9,9, 10,4, 9,1, 6,0]],
	[[1,4, 7,0, 5,16]],
	[[0,4, 3,1, 7,0, 10,2, 9,6, 0,16, 10,15]],
	[[1,2, 6,0, 10,2, 9,5, 5,8, 8,8, 10,11, 8,15, 3,16, 0,14]],
	[[7,0, 0,11, 11,10],[9,3, 7,16]],
	[[10,0, 2,1, 1,8, 5,6, 9,7, 10,11, 7,15, 3,16, 0,14]],
	[[9,0, 5,2, 1,8, 0,13, 2,16, 6,16, 9,13, 9,9, 6,7, 1,9]],
	[[0,1, 10,0, 6,7, 3,16]],
	[[6,7, 2,5, 2,2, 6,0, 10,1, 10,4, 6,7, 1,11, 0,14, 3,16, 7,16, 10,13, 9,10, 5,7]],
	[[9,6, 6,9, 2,9, 0,6, 2,2, 6,0, 9,1, 10,5, 7,12, 3,16]]
]
var minute=-1

func mount(layer: int):
	mount_tools()
	caption("受伤",-99,51,26)
	caption("部位",20,51,26)
	caption("已用",-99,76,26)
	caption("",60,51,45).name="Part"
	caption("",4,76,169).name="Used"
	set_layers(layer)

func prepare(injury: Dictionary):
	var used="、".join(injury.get("used",[]))
	var part=str(injury.get("part",""))
	if minute==int(injury.time) and $Used.text==used and $Part.text==part: return
	minute=int(injury.time)
	$Part.text=part; $Used.text=used
	$Used.pixel_size=minf(12.,169./maxi(1,used.length()))/48000.
	strokes.clear(); progress=-1.
	var clock="%02d%02d"%[minute/60,minute%60]
	for i in 4:
		var forms=DIGITS[int(clock[i])]
		var x=[-76,-61,-38,-23][i]
		var t=[.075,.198,.412,.535][i]
		for j in forms.size():
			stroke(forms[j],x,43.,t+.108*j/forms.size(),t+.108*(j+.94)/forms.size())
		if i==1:
			stroke([0,0,-.5,1.3],-44,48,.326,.347)
			stroke([0,0,-.5,1.3],-45,55,.37,.391)
	# Check the actual wound and supplies, not a fixed example record.
	stroke([0,6,5,12,18,-2],92,45,.728,.808)
	stroke([0,5,6,12,19,-3],91,70,.86,.942)

func sync(chapter,peer: int,delta: float,close_up: bool) -> bool:
	var card=get_parent().get_meta("medical_document_provider")
	var f=chapter.public.get("five_day",{})
	var hold=f.get("holds",{}).get("record",{})
	visible=f.get("event","")=="D5-07" and f.done.has("dress") and not f.done.has("record")
	card.record_label.visible=not visible
	if not visible:
		rise=0.
		return false
	if not is_instance_valid(pen): mount(card.face.layers)
	prepare(f.injury)
	var w=chapter.five_day
	var seconds=float(w.Rules.find_task(chapter.public,"record").seconds)
	var target=clampf(float(hold.get("progress",0))/seconds,0.,1.)
	var active=int(hold.get("actor",0))==peer and not hold.get("released",false)
	if close_up:
		active=active and w.local_hold=="record" and w.hold_event=="D5-07" and w.holding_task() and w.hold_attempt.get("state","")=="accepted"
	# Smooth sparse incoming samples without predicting a single mark.
	var t=target
	if active and progress>=0. and target-progress<.15:
		t=move_toward(progress,target,1.18*delta/seconds)
	return pose_pen(t,active,delta,close_up)

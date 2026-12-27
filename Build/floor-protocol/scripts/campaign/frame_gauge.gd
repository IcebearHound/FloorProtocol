extends RefCounted
## Four pieces of hardware, drawn in a fixed order. A padlock is a seated
## keeper, not just a bag debit: the door must close and the pin must travel.
const Flow=preload("res://scripts/campaign/five_day_workflow.gd")
const LEGEND=["前门","后门","卷帘","内门"]
enum { FIND, READY, FIRST, FITTED, SEATED, RELEASED }
const DARK=Color("111a1bdd")
const DULL=Color("c0c5bd")
const LIVE=Color("ffc179")
const FINISH=Color("8ee5c3")

static func states(data: Dictionary) -> PackedByteArray:
	var bits=PackedByteArray()
	var f=data.get("five_day",{})
	if f.get("event","")!="D3-05" or not f.done.has("materials"): return bits
	var points=f.get("world",{}).get("reinforcement",{}).get("doors",{})
	for key in Flow.DOOR_KEYS:
		var work=points.get(key,{}).get("work",{})
		var mode=FIND
		if f.done.has(key): mode=SEATED if points.get(key,{}).get("locked",true) else RELEASED
		elif f.done.has(key+"_fit"): mode=FITTED
		elif int(work.get("stage",0))>0: mode=FIRST
		elif f.done.has(key+"_check"): mode=READY
		bits.append(mode)
	if bits.count(SEATED)+bits.count(RELEASED)==4: bits.clear()
	return bits

static func reading(progress: PackedByteArray) -> String:
	var words=[]
	for i in progress.size():
		words.append(LEGEND[i]+["待检查","可安装","第一处已装","待落锁","已固定","已固定，门开着"][progress[i]])
	return "，".join(words)

static func draw(canvas: Control,face: Font,states_now: PackedByteArray):
	var span=canvas.size.x/4.
	for i in states_now.size():
		var x=roundf(span*i)
		var mode=int(states_now[i])
		var ink=FINISH if mode>=SEATED else DULL if mode==FIND else LIVE
		var width=roundf(span*(i+1))-x-3.
		canvas.draw_rect(Rect2(x,1,width,30),DARK)
		var at=Vector2(roundf(x+width*.5)-17,15)
		if mode>=FITTED:
			var open=mode!=SEATED
			var pivot=at+Vector2(3 if open else 0,-3)
			canvas.draw_arc(pivot,4.8,PI,TAU,18,ink,2.,true)
			canvas.draw_line(pivot-Vector2(4.8,.5),pivot+Vector2(-4.8,3),ink,1.8)
			if not open: canvas.draw_line(pivot+Vector2(4.8,-.5),pivot+Vector2(4.8,3),ink,1.8)
			canvas.draw_rect(Rect2(at-Vector2(7,1),Vector2(14,10)),ink)
			canvas.draw_circle(at+Vector2(0,3),1.65,DARK)
			canvas.draw_line(at+Vector2(0,3),at+Vector2(0,6),DARK,1.5)
		elif mode==FIND:
			canvas.draw_polyline(PackedVector2Array([at+Vector2(-6,8),at+Vector2(-6,-7),at+Vector2(6,-7),at+Vector2(6,8)]),ink,1.75,true)
			canvas.draw_circle(at+Vector2(2,1),1.4,ink)
		else:
			var corners=PackedVector2Array()
			for j in 6: corners.append(at+Vector2(0,7.5).rotated(j*PI/3.))
			canvas.draw_colored_polygon(corners,ink)
			canvas.draw_circle(at,3.8,DARK)
			canvas.draw_line(at-Vector2(2,-2),at+Vector2(2,-2),ink,1.5,true)
		canvas.draw_string(face,at+Vector2(10,6),LEGEND[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)
		# The rear has a single plate, the other three have two receivers.
		var n=1 if Flow.DOOR_KEYS[i]=="back" else 2
		for j in n:
			var filled=mode>=FITTED or (mode==FIRST and j==0)
			var w=(width-3.*(n-1))/n
			canvas.draw_rect(Rect2(x+j*(w+3.),30,w,3),ink if filled else Color("585d59"))

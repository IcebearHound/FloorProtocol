extends SceneTree
const Cadence=preload("res://scripts/campaign/optical_cadence.gd")
var checks=0
var failures=0

func check(ok: bool, title: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",title)

func simulate(count: int, ticks: Array):
	var slots=Cadence.new()
	var keys=[]
	var samples={}
	var sizes={}
	for i in count:
		keys.append(str(i))
		sizes[str(i)]=0
	var earliest=INF
	var latest=0.
	var spacing=INF
	var previous=-INF
	var one_per_frame=true
	var now=32.
	for frame in 3600:
		if now>=92.: break
		var key=slots.next(keys,samples,now,frame)
		if key!="":
			var gap=now-samples.get(key,-INF)
			earliest=minf(earliest,gap)
			if samples.has(key):latest=maxf(latest,gap)
			spacing=minf(spacing,now-previous)
			samples[key]=now
			sizes[key]+=1
			previous=now
			if slots.next(keys,samples,now,frame)!="": one_per_frame=false
		now+=ticks[frame%ticks.size()]/60.
	var title="%s lenses / %s ticks: "%[count,ticks]
	print(title,"frames ",sizes.values().min(),"-",sizes.values().max()," interval ",earliest,"-",latest," nearest pair ",spacing)
	check(earliest>=1. and latest<1.25, title+"each optical stream keeps a one-second minimum without starving a lens")
	check(sizes.values().min()>=54 and sizes.values().max()<=60, title+"all streams fill a minute of history")
	check(one_per_frame and spacing>=.45/count, title+"no consecutive burst after a slow frame")

func _initialize():
	simulate(1,[1])
	simulate(4,[1])
	simulate(4,[2,4,1,2,2,5,2,3])
	simulate(12,[1,2,1,1,2])
	var clock=Cadence.new()
	var channels=["gate","yard","garage"]
	var samples={"gate":3.1,"garage":3.95,"yard":2.8}
	check(clock.next(channels,samples,4.3,1)=="yard","oldest pending channel wins")
	check(clock.next([],samples,4.4,2)=="","no recorder while disconnected")
	check(clock.next(["garage"],samples,4.46,3)=="","a new background lens cannot immediately repeat its live frame")
	samples.erase("garage")
	check(clock.next(["garage"],samples,4.48,4)=="garage","an uninstalled and refitted lens starts a fresh record")
	var served=[]
	for i in 4:
		var key=clock.next(channels,samples,23.,5+i)
		if not key.is_empty():
			served.append(key)
			samples[key]=23.
		check(clock.next(channels,samples,23.,5+i)=="","no duplicate frame on a monitor change")
	check(served.size()==3 and samples.values().all(func(n):return n==23.),"large time jump drains all overdue channels with current images only")
	print("OPTICAL_CADENCE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)

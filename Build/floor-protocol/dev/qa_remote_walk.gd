extends "res://dev/qa_stair_constraints.gd"
## Feed the receiver actual 60 Hz trail points. The second packet arrives
## immediately after a late one, with a missing update in between.
func run():
	await setup()
	var chapter=preload("res://scripts/campaign/chapter_director.gd").new()
	var path=PackedVector3Array([p.position])
	for i in 18: path.append(path[-1]+Vector3.RIGHT*(5./60.))
	check(chapter.accept_pose_path(p,path[3],path.slice(0,4),.15,5.6,1.),"late first sprint packet")
	p.position=path[3]
	check(chapter.accept_pose_path(p,path[9],path.slice(0,10),0.,5.6,1.),"two sprint intervals fit the unused host time")
	p.position=path[9]
	check(not chapter.accept_pose_path(p,path[18],path,0.,5.6,1.),"a burst cannot reuse spent time")
	check(not chapter.accept_pose_path(p,p.position+Vector3.RIGHT*8.,PackedVector3Array(),.5,5.6,1.5),"no teleport through an empty history")
	chapter.free()
	var walk=p.remote_walk
	var peak=0.
	var stalled=0
	var previous=0.
	for frame in 100:
		if frame%3==0 and frame not in [21,48,51]:
			var at=Vector3.RIGHT*minf(frame,75)*5./60.
			walk.push(1000+frame,at,0)
		walk.advance(1./60.)
		var stride=walk.shown.x-previous
		if frame>10 and frame<74 and stride<.001: stalled+=1
		peak=maxf(peak,stride)
		previous=walk.shown.x
	check(stalled<=4 and peak<.13,"dropped samples and catch-up stay bounded")
	check(absf(previous-6.25)<.001 and walk.speed==0.,"stop at the last actual sample")
	walk.push(1020,Vector3.ZERO,0)
	check(walk.latest().x==6.25,"old position cannot rewind the rig")
	walk.push(1100,Vector3.LEFT,1)
	check(walk.shown==Vector3.LEFT and walk.samples.size()==1,"new revision discards the old route")
	walk.advance(.5)
	check(walk.samples.is_empty(),"a silent peer cannot keep walking")
	var lag=0.
	for frame in range(0,121,6):
		var at=Vector3.RIGHT*frame*5./60.
		walk.push(frame,at,2)
		walk.advance(.10)
		lag=maxf(lag,at.distance_to(walk.shown))
	check(lag<1.1,"ten rendered frames per second cannot accumulate seconds of backlog")
	fixtures.free()
	print("REMOTE_WALK checks=",checks.size()," failures=",failures.size()," peak=",peak," stalled=",stalled)
	quit(0 if failures.is_empty() else 1)

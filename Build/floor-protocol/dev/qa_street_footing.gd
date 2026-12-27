extends SceneTree
## Headless window-shot test. Use the production visuals loop and physics
## query, with a flat street, a kerb and an excluded interior zone.
const Siege=preload("res://scripts/campaign/five_day_siege.gd")
class Chapter extends Node:
	const ORIGIN=Vector3(3000,0,0)
	const RESIDENT_SKINS=["neighbour"]
	var map=Node3D.new()
	var targets={}
	var game={}
	var public={"five_day":{"event":"D5-01","world":{"actors":{},"siege":{"deployed":true}}},"total_time":0.}
	var paused=false
	var failure=false
	var residential_space
	var samples=0
	func inside_home(_chapter,at):
		samples+=1
		return at.x<ORIGIN.x-1.5
class Viewer extends Node3D:
	var downed=false
	var hidden=false
	var traversing=false
class Crowd extends RefCounted:
	var actors={}
	var tv={"cinema":{"active":true,"finder":{"street":false}}}
class Resident extends CharacterBody3D:
	var avatar
	var moving=false
	var hopping=false
class Rig extends Node3D:
	var appearance="listener"

var c=Chapter.new()
var crowd=Crowd.new()
var siege=Siege.new()
var failures=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	if not ok: failures+=1; push_error(label)

func slab(at,size):
	var body=StaticBody3D.new(); body.position=at; c.map.add_child(body)
	var box=CollisionShape3D.new(); box.shape=BoxShape3D.new(); box.shape.size=size; body.add_child(box)

func resident(key: String,x: float,y=.035):
	var body=Resident.new(); body.position=Vector3(x,y,0); c.map.add_child(body)
	body.avatar=Rig.new(); body.add_child(body.avatar); body.avatar.rotation.y=.51
	var child=Node3D.new(); child.name="AuthoredSilentMouth"; body.avatar.add_child(child)
	crowd.actors[key]=body
	c.public.five_day.world.actors[key]={"home":[x,y,0],"phase":"siege_wait","moving":false,"chasing":false}
	return body

func run():
	root.add_child(c); c.add_child(c.map); c.map.position=c.ORIGIN; c.residential_space=c
	var p=Viewer.new(); c.map.add_child(p); p.position=Vector3(-8.75,.57,-17.6); c.game.local_player=p
	var lens=Camera3D.new(); c.map.add_child(lens); lens.position=Vector3(0,1,5); lens.current=true
	var tv=crowd.tv.cinema; tv.camera=lens
	siege.c=c; siege._world=weakref(crowd)
	slab(Vector3(0,-.1,0),Vector3(10,.2,8))
	slab(Vector3(1.24,.08,0),Vector3(.12,.16,1))
	var body=resident("siege_0",0.)
	var rig=body.avatar
	var pose=body.global_transform
	var kerb=resident("siege_2",1.)
	var indoor=resident("siege_3",-2.)
	var high=resident("siege_4",-1.,.14)
	var other=resident("well_watcher",.5)
	var row=c.public.five_day.world.actors.siege_0
	var before=c.public.duplicate(true)
	await physics_frame; await physics_frame
	siege.visuals()
	check(c.samples==0 and rig.position.y==0.,"screen-only lens does not touch residents")
	tv.finder.street=true; siege.visuals()
	check(absf(rig.global_position.y-.003)<.0001,"visual sole sits 3 mm above the street")
	check(body.global_transform==pose and is_equal_approx(rig.rotation.y,.51) and c.public==before,"physics, turn and public state are preserved")
	check(kerb.avatar.position.y==0. and indoor.avatar.position.y==0. and high.avatar.position.y==0. and other.avatar.position.y==0.,"kerb, interior, altitude and non-crowd exclusions")
	var samples=c.samples
	for i in 60: siege.visuals()
	check(samples==4 and c.samples==samples,"no more ground queries for static actors")
	body.position.x=.02; row.chasing=true
	siege.footing.step=.24/60.
	siege.footing.seat(c,body,row)
	check(is_equal_approx(rig.position.y,-.028),"first pursuit step eases the correction without a pop")
	for i in 9: siege.footing.seat(c,body,row)
	check(is_zero_approx(rig.position.y),"free motion regains the unmodified rig")
	body.position.x=0.; row.chasing=false; tv.finder.street=false; siege.visuals()
	tv.finder.street=true; siege.visuals()
	body.moving=true; body.position.y=.003; siege.visuals()
	check(rig.position.y==0. and is_equal_approx(rig.global_position.y,.003),"a physical floor snap cancels the offset immediately")
	body.moving=false; body.position.y=.035; tv.finder.street=false; siege.visuals()
	tv.finder.street=true; row.hopping=true; siege.visuals()
	check(rig.position.y==0.,"remote vault is not an idle stance")
	row.hopping=false; row["tell"]={"phase":"windup"}; siege.visuals()
	check(rig.position.y==0.,"stationary attack windup is not an idle stance")
	row.erase("tell"); siege.visuals()
	p.hidden=true; siege.visuals()
	check(rig.position.y==0. and siege.footing.sites.is_empty(),"ineligible observer releases the whole shot")
	p.hidden=false
	var other_lens=Camera3D.new(); c.map.add_child(other_lens); other_lens.current=true; siege.visuals()
	check(rig.position.y==0.,"inactive camera cannot own the correction")
	lens.current=true; tv.active=false; siege.peek=lens; siege.next_pulse=INF; siege.visuals()
	check(is_equal_approx(rig.position.y,-.032),"manual aperture uses the same support rule")
	c.public.five_day.event="D5-04"; siege.visuals()
	check(rig.position.y==0.,"refuge-pressure chapter restores the authored rig")
	c.public.five_day.event="D5-01"; siege.visuals(); lens.free()
	check(rig.position.y==0. and siege.footing.sites.is_empty(),"camera removal releases the pose without another tick")
	c.free()
	if failures==0: print("PASS street_footing")
	quit(int(failures!=0))

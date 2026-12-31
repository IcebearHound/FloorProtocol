extends SceneTree
## Bounded readiness/rules fixture; no map movement or full-story claim.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Hatch=preload("res://scripts/campaign/five_day_hatch_struggle.gd")
class FixtureGame extends RefCounted:
	var authority=true
	var practice=false
	var players={}
class FixtureContext extends RefCounted:
	var game=FixtureGame.new()
	var model=State.new()
	var public={}
	var ready_peers={}
	var member_tokens={}
	var targets={}
class FixtureWorld extends RefCounted:
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var c
var checks=[]
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label}); print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func run():
	var c=FixtureContext.new(); c.model.begin_five_day(412); Rules.enter(c.model,"D5-06")
	var nodes=[]
	for id in range(1,5):
		var node=Node3D.new(); root.add_child(node); nodes.append(node); c.game.players[id]=node
	var w=FixtureWorld.new(); w.c=c
	var h=Hatch.new(); h.c=c; h._world=weakref(w); h.escape.setup(h)
	var f=c.model.data.five_day
	f.world={}
	f.world.hatch_struggle={"stop":false,"bar":"stock","holder":0,"token":"","grabbed":false,"released":false,"latched":false,"pin_spent":false,"grab_started":0.0,"release_seconds":0.0}
	c.ready_peers={2:true,3:true}; h.peers=h.participants()
	h.begin_attempt()
	check(h.awaiting_crew() and h.waiting==[4],"only unready original members hold the opening")
	c.game.players[5]=nodes[1]
	check(h.awaiting_crew() and h.waiting==[4],"late joins cannot prolong the assembly window")
	c.game.players.erase(4)
	check(not h.awaiting_crew(),"departure of the last pending member frees the room")
	c.game.players.erase(5); c.game.players[4]=nodes[3]
	h.begin_attempt()
	h.wait_until=Time.get_ticks_msec()-1
	check(not h.awaiting_crew() and not h.awaiting_crew(),"expired assembly window stays closed until another attempt")
	c.game.practice=true; h.begin_attempt()
	check(not h.awaiting_crew(),"solo play never waits")
	c.game.practice=false
	check(h.participants()==[1,2,3] and h.required()==1,"registered loading fourth peer does not increase active pressure requirement")
	for i in 200:
		h.tick(.25); Rules.tick(c.model,.25,h.participants(),1)
	check(not f.failed and f.pressure==0,"fifty seconds of loading fourth peer cannot overpower one sufficient active presser")
	check(h.state().active_peers==[1,2,3],"authority publishes only campaign-ready active identities")
	f.grace=0; c.ready_peers[4]=true; h.tick()
	check(h.required()==2 and f.grace==5,"fourth campaign-ready identity raises requirement with five-second grace")
	for i in 19: h.tick(.25); Rules.tick(c.model,.25,h.participants(),1)
	check(not f.failed and f.pressure==0,"newly ready participant has actual grace to resume edge work")
	Rules.tick(c.model,.25,h.participants(),1)
	check(f.pressure>0,"expired grace requires real second pressure input rather than permanent protection")
	var before=float(f.pressure); Rules.tick(c.model,.25,h.participants(),2)
	check(f.pressure<before,"second actual pressure count lowers pressure after readiness transition")
	f.grace=0; c.game.players.erase(4); h.tick()
	check(h.required()==1 and f.grace==5,"ready participant disconnect removes demand and grants loss grace")
	c.game.players[4]=nodes[3]; c.ready_peers.erase(4); f.grace=0; h.tick()
	check(h.required()==1 and f.grace==0,"transport re-registration alone does not add demand or fabricate grace")
	c.ready_peers.clear(); h.effect("press",{"id":1})
	check(h.state().stop and h.participants()==[1],"only active host can seat real single-player mechanical stop despite loading peers")
	h.state().stop=true; c.ready_peers={2:true,3:true}; c.game.players.erase(4); h.tick()
	check(h.context(1,{}).pressure_held,"bar context uses same three-ready participant requirement")
	c.game.players[4]=nodes[3]; c.ready_peers[4]=true; h.tick()
	check(not h.context(1,{}).pressure_held and not h.guard("bar",1).is_empty(),"bar context and world guard require second presser for four ready identities")
	h.state().released=true
	check(not h.guard("latch",1).is_empty(),"latch uses same ready participant pressure requirement")
	c.game.authority=false; c.public={"five_day":{"branches":{},"world":{"hatch_struggle":{"active_peers":[1,2,3]}}}}
	check(h.participants()==[1,2,3] and h.required()==1,"client uses synchronized readiness for physical edge hint requirement")
	var legacy=h.state().duplicate(true); legacy.erase("active_peers"); legacy.erase("pad_actors")
	check(Hatch.valid(legacy),"old production hatch saves remain valid without runtime readiness field")
	var bad=legacy.duplicate(true); bad.pad_actors=[1,1,0]
	check(not Hatch.valid(bad),"one actor cannot provide two accepted footprints")
	bad=legacy.duplicate(true); bad.active_peers=[1,1]
	check(not Hatch.valid(bad),"production validator rejects duplicate active readiness identities")
	bad.active_peers=[1,-2]
	check(not Hatch.valid(bad),"production validator rejects invalid readiness identity")
	for node in nodes: node.queue_free()
	print("LATE_HATCH_READY_GUARDS ",checks.size()," checks ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)

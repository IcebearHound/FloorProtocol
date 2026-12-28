extends RefCounted
## One local inhalation before the runner loses sprint, then a release
## after a full stop or exhaustion. Not a footstep or an AI stimulus.
const WARNING=.225
const SOFT="breath_draw"
const PUSH="breath_push"
const RELEASE="breath_let"
const WINDED="breath_wane"
const PARTS=[SOFT,PUSH,RELEASE,WINDED]

var primed=true
var hit_zero=false
var reserve=0.
var gap=0.
var space=0.
var rest=0.
var alternate=false
var warned=false
var last_tick=-1

static func paths() -> Dictionary:
	var result={}
	for key in PARTS: result[key]="res://assets/threshold_lane/"+key+".wav"
	return result

func clear():
	primed=true
	hit_zero=false
	reserve=0.
	gap=0.
	warned=false
	space=0.
	rest=0.

func step(dt: float,effort: bool,ratio: float,spent: bool) -> String:
	space=maxf(0.,space-dt)
	rest=maxf(0.,rest-dt)
	if ratio>.55: primed=true
	if effort:
		gap=0.
		reserve=minf(4.,reserve+dt)
	else:
		gap+=dt
		if gap>.132: reserve=0.
	# Let the end of the breath play, even with half the usual
	# capacity. A key held through recovery cannot produce a loop.
	if warned:
		hit_zero=hit_zero or spent
		if space>0.: return ""
		if hit_zero or gap>.28 or ratio>.33:
			warned=false
			rest=7.5
			return WINDED if hit_zero else RELEASE
	elif primed and rest<=0. and reserve>.85 and ratio<=WARNING and not spent:
		warned=true
		primed=false
		hit_zero=false
		space=1.21
		alternate=not alternate
		return PUSH if alternate else SOFT
	return ""

func contact(p,c,dt: float,running: bool,distance: float):
	var now=Engine.get_physics_frames()
	if last_tick+1!=now: clear()
	last_tick=now
	var effort=running and p.grounded and distance>dt*2.88 and distance<1.1
	if not effort and not warned and reserve<=0. and rest<=0.: return
	if c.paused or c.failure or c.game.ui_block or not c.game.pointer.gameplay() or p.monitor or p.inventory.bag_open or c.game.sound.hush>.09:
		if warned or reserve>0.: clear()
		return
	var key=step(dt,effort,p.stamina/maxf(1.,p.stamina_limit()),p.sprint_exhausted)
	if key.is_empty(): return
	var volume=-19.5 if key==WINDED else (-24. if key==RELEASE else -23.)
	c.game.sound.effect(key,volume,.989 if alternate else 1.037)

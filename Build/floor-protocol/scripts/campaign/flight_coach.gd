extends RefCounted
## Local teaching cues only. Never synthesize an input or send a packet.
## Read world altitude, not the rangefinder: crossing a roof isn't a climb.
const STILL=12.
const DISPLAY=3.35
const WORDS={"Ctrl":"下降","Space":"上升","Shift":"加速"}
var learned={}
var shown={}
var first_s=true
var high_hold=false
var altitude=NAN
var level_for=0.
var cruise_for=0.
var age=0.
var cooldown=0.
var hint=""
var left=0.

func pause():
	altitude=NAN; level_for=0.; cruise_for=0.; age=0.
	hint=""; left=0.

func takeoff():
	pause()
	high_hold=false

func show(cap: String):
	shown[cap]=true
	hint=cap; left=DISPLAY
	cooldown=DISPLAY+3.

func reverse():
	if not first_s: return
	first_s=false; high_hold=true
	if hint!="Ctrl" and not learned.has("Ctrl"): show("Ctrl")

func used(cap: String):
	learned[cap]=true
	if hint==cap: left=minf(left,.25)

func opacity() -> float:
	return .9*smoothstep(0.,.23,DISPLAY-left)*smoothstep(0.,.5,left)

func advance(dt: float,y: float,motion: Vector3,boost: bool):
	age+=dt
	left=maxf(0.,left-dt)
	if left==0.: hint=""
	cooldown=maxf(0.,cooldown-dt)
	if motion.y<0.: used("Ctrl")
	elif motion.y>0.: used("Space")
	var travelling=Vector2(motion.x,motion.z).length_squared()>.01
	if boost and travelling: used("Shift")
	cruise_for=cruise_for+dt if travelling and not boost else 0.
	if not is_finite(altitude) or absf(y-altitude)>.22 or motion.y!=0.:
		altitude=y; level_for=0.
	else: level_for+=dt
	if cooldown>0.: return
	if level_for>=STILL and not high_hold and not learned.has("Ctrl"):
		high_hold=true; show("Ctrl")
	elif age>=2.6 and not shown.has("Space") and not learned.has("Space"):
		show("Space")
	elif cruise_for>=2.2 and not shown.has("Shift") and not learned.has("Shift"):
		show("Shift")

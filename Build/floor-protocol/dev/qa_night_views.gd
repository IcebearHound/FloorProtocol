extends SceneTree
## Isolated lighting/pose rehearsal. The real platform and network cases
## also exercise this lens while the campaign and its HUD are active.
const Line=preload("res://scripts/campaign/night_junction.gd")
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Lens=preload("res://scripts/campaign/night_lens.gd")
var frame=0.
var authority=true
var walking_fov=76.
var head_bob=false
var health=83.
var downed=false
var revive_target=0
var c
var game
var sound
var vitals
var view
var players={}
var folder=""
var lens
var j=Line.make(1337)
var shots=0

func _initialize():
	c=self; game=self; sound=self; vitals=self; view=self
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	call_deferred("run")

func effect(_key:String,_volume:float,_pitch:float=1.): pass
func max_health() -> float: return 100.
func busy() -> bool: return false
func rescue_hint(_j,_p) -> String: return ""
func passenger_name(_token: String) -> String: return "林宁"

func run():
	lens=Lens.new()
	root.add_child(lens)
	lens.install()
	Line.register(j,["A","B"])
	for code in Line.CARS+Line.STATIONS:
		Line.open_room(j,"A",code,-1 if code in Line.CARS else 0)
		var a=j.people.A
		var r=j.rooms[a.room]
		if code=="ward": a.yaw=PI
		if code=="flood": a.pitch=-.197
		a.d=.377
		r.t=1.171
		await shot(code)
		match code:
			"ward": r.d=-1.524
			"switch": r.t=3.; a.x=-.956*Trial.rail_side(r); a.d=4.16; a.yaw=-.221*Trial.rail_side(r)
			"print": r.t=3.422; a.d=3.06; a.x=.613
			"claim": a.x=2.43; a.d=2.66; a.yaw=.14; r.d=6.968; r.x=1.03
			"veil": r.t=4.112
			"hooks": a.d=2.056
			"flood": r.t=7.277; a.d=2.24; a.yaw=-.561
			"kiln": r.t=3.91; a.d=10.142
		await shot(code+"-near")
		await shot(code+"-contact",false,true)
		assert(lens.clinch.visible and lens.clinch.skin.is_visible_in_tree())
		a.hurt=Trial.BRUISE-Trial.HOLD
		lens.present(self,j,"A",self,a,false,.016)
		assert(not lens.clinch.visible)
		a.hurt=Trial.BRUISE
		lens.present(self,j,"A",self,a,true,.016)
		assert(not lens.clinch.visible)
		a.hurt=0.
		if code=="ward":
			# The same floor and exit are seen from a fallen teammate’s
			# half-metre spectator camera, with the local HUD suppressed.
			a.yaw=0.; r.d=-4.4; downed=true
			await shot("ward-floor",true)
			downed=false
		Line.leave(j,"A")
	var actual=0
	for i in 6:
		var place=Line.stop(j,i)
		if place==Line.SAFE: actual=i
		Line.start(j,"A",i,"stop")
		await shot("stop-"+place)
	# Cover both angles and both positions on the shutter. Use a fresh
	# serial for every set, and the same serial while a motor is running.
	Line.leave(j,"A")
	Line.first_stops(j,{"A":true,"B":true})
	var turn=j.turnback
	Line.start(j,"A",turn.cue,"snatch")
	await shot("seized",false,false,1.693)
	Line.start(j,"A",turn.cue,"witness")
	await shot("pulled-away",false,false,2.31)
	Line.start(j,"A",turn.cue,"call")
	await shot("return-car")
	Line.start(j,"A",turn.cue,"reverse")
	await shot("moving-back",false,false,2.2)
	await shot("siding",false,false,4.861)
	turn.state="locked"
	Line.at_lock(j,"A")
	await shot("latch")
	turn.opened_by="A"
	turn.state="released"; turn.lift=.682
	await shot("latch-lifting")
	turn.lift=Line.LIFT
	Line.start(j,"A",actual,"gate")
	await shot("gate")
	Line.start(j,"A",actual,"safe")
	Line.start(j,"B",actual,"safe")
	j.film={"serial":Line.next(j),"t":0.,"seen":{}}
	for t in [1.12,3.15,4.51,6.39,8.26,10.47]:
		frame=t
		j.film.t=t
		await shot("film-%04d"%roundi(t*100))
	print("PASS NIGHT_VIEWS shots=",shots)
	lens.queue_free()
	await process_frame
	quit()

func shot(label:String,observing:=false,contact:=false,age:=1.68):
	var row=j.people.A
	row.age=age
	for i in 5:
		if contact: row.hurt=Trial.BRUISE-(.028+.058*i)
		lens.present(self,j,"A",self,row,observing,.058 if contact else .1)
		await process_frame
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var error=root.get_texture().get_image().save_webp(folder.path_join(label+".webp"),true,.91)
		if error!=OK: push_error("Cannot capture "+label)
	shots+=1

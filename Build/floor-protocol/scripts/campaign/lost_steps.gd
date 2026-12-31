extends RefCounted
## One traveller's inputs, view and answer. Only the host advances the puzzle.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const Motion=preload("res://scripts/pad_motion.gd")
const Passage=preload("res://scripts/campaign/lost_passage.gd")
const Witness=preload("res://scripts/campaign/lost_witness.gd")
const BEAM_OFFSET=Vector3.UP*1.32
const BEAM_RANGE_SQ=7.*7.
const IDLE_LIMIT=32.
var row={}
var traveller
var axis=Vector2.ZERO
var aim=Vector2.ZERO
var playing=false
var age=0.
var idle=0.
var idle_aim=Vector2.ZERO
var sent=0.
var projection={}
var forecast={}
var lead_left=0.
var stage: Passage
var witness: Witness
var concealed=false

# Hide the whole remote body (including equipment) locally, not its collider.
# Keep it hidden through a pause and both edges of the private camera fade.
func conceal(value: bool):
	if not is_instance_valid(traveller) or traveller.local: return
	if value:
		if is_instance_valid(witness): witness.hide()
		if traveller.visible:
			traveller.hide()
			concealed=true
	elif concealed:
		traveller.show()
		concealed=false

func clear():
	conceal(false)
	if is_instance_valid(traveller):
		traveller.lost=false
		traveller.campaign_pose_history.clear()
	traveller=null
	if is_instance_valid(stage):
		stage.display(false)
		stage.queue_free()
	if is_instance_valid(witness):
		witness.hide()
		witness.queue_free()
	stage=null
	witness=null
	row={}
	projection={}
	forecast={}
	lead_left=0.
	axis=Vector2.ZERO
	playing=false
	age=Path.STALE
	idle=0.
	sent=0.

func attach(w,p):
	traveller=p
	p.lost=true
	if p.local or w.c.game.authority: p.impact.pin(p)
	if p.local: w.clear_hold_attempt()
	aim=Vector2(0.,[.31,-.02,.58 if row.up else -.58][row.kind])
	idle_aim=aim
	if p.local and not w.c.game.authority: predict(0.)

func turn(delta: Vector2):
	if row.is_empty() or row.out>=0.: return
	aim-=delta
	aim.x=clampf(aim.x,-1.3,1.3) if row.kind==Path.LADDER else wrapf(aim.x,-PI,PI)
	aim.y=clampf(aim.y,-1.44,1.44)

func accept(id: int,key: int,walk: Vector2,look: Vector2,enabled: bool):
	if row.get("id",-1)!=id or row.serial!=key or not walk.is_finite() or not look.is_finite(): return
	axis=walk.limit_length(1.) if enabled else Vector2.ZERO
	aim=look.clamp(Vector2(-PI,-1.44),Vector2(PI,1.44))
	playing=enabled
	age=0.

func local_tick(c,dt: float):
	if row.is_empty() or not is_instance_valid(traveller) or not traveller.local: return
	if row.out>=0.:
		if not c.game.authority: predict(dt)
		return
	var enabled=c.game.pointer.gameplay() and not c.game.ui_block and not c.paused and not c.failure
	var walk=Motion.walk() if enabled else Vector2.ZERO
	if c.game.authority:
		accept(row.id,row.serial,walk,aim,enabled)
		return
	sent-=dt
	if sent<=0. or playing!=enabled or axis.is_zero_approx()!=walk.is_zero_approx() or axis.dot(walk)<-.25:
		c._lost_stride.rpc_id(1,c.session_clock_epoch,row.serial,walk,aim,enabled)
		sent=.0625
	axis=walk; playing=enabled
	predict(dt)

func predict(dt: float):
	# Correct against a moving copy of the latest sample. Pulling the view
	# towards a stationary 10 Hz packet made every step slow down and surge.
	var locked=row.out>=0. or (row.kind==Path.ROAD and row.answer>=Path.BOARD)
	if forecast.is_empty():
		projection={"kind":row.kind,"at":row.at,"side":row.side}
		forecast={"kind":row.kind,"t":-1.,"locked":false}
	if forecast.t!=row.t or forecast.locked!=locked:
		forecast.t=row.t
		forecast.locked=locked
		forecast.at=row.at
		forecast.side=row.side
		lead_left=0. if locked else Path.MAX_LEAD
	if lead_left>0.:
		var slice=minf(dt,lead_left)
		lead_left-=slice
		if not axis.is_zero_approx():
			var stride=Path.step(row.kind,axis,aim.x)
			Path.move(forecast,stride,slice)
			Path.move(projection,stride,slice)
	var follow=1.-exp(-dt*9.)
	projection.at=forecast.at if absf(projection.at-forecast.at)<.0001 else lerpf(projection.at,forecast.at,follow)
	projection.side=forecast.side if absf(projection.side-forecast.side)<.0001 else lerpf(projection.side,forecast.side,follow)
	# The shortest line between two valid samples can cross a windbreak.
	if row.kind==Path.ROAD and projection.side>Path.LANE and not Path.shelter(projection.at):
		projection.side=Path.LANE

func advance(dt: float,helper: int):
	age+=dt
	var live=playing and age<Path.STALE
	Path.advance(row,axis,aim,live,dt)
	Path.guide(row,helper,dt)
	# Looking around for clues counts as play. Repeated input packets
	# alone do not. Let an uninterrupted rescue finish before returning.
	if live and (axis.length_squared()>.01 or aim.distance_squared_to(idle_aim)>.0025):
		idle=0.
		idle_aim=aim
	else: idle+=dt
	if idle>IDLE_LIMIT and (row.helper==0 or idle>IDLE_LIMIT+Path.HELP): Path.finish(row,"back")

func guide(c) -> Array:
	if row.is_empty() or not is_instance_valid(traveller) or not is_instance_valid(c.game.local_player): return []
	var p=c.game.local_player
	if p==traveller or row.out>=0. or p.global_position.distance_squared_to(traveller.global_position)>81.: return []
	var who=str(traveller.name_tag).left(6)
	var echo=["影子还在上楼。","影子还在走。","影子还在爬。"][row.kind]
	if row.helper!=0 and row.light>.61: echo="影子快松手了。"
	# Six full-width characters leave room for only half of “没动”.
	# Keep the teammate's name intact and move the whole phrase below.
	var title=who+"没动"
	if who.length()==6:
		title=who
		echo="人没动，"+echo
	if row.helper!=0:
		var action="照稳同伴" if row.helper==p.peer_id else "队友正在接应"
		return [title,echo,action+"　%d%%"%floori(row.light*100.)]
	if p.global_position.distance_squared_to(traveller.global_position+BEAM_OFFSET)>BEAM_RANGE_SQ:
		return [title,echo,"再近些，别碰到同伴"]
	return [title,echo,"别碰，用手电照稳同伴"]

func veil(c):
	if is_instance_valid(stage): stage.display(not (c.paused or c.failure or c.panel.visible))

func present(c,dt: float,shoes: MeshInstance3D):
	if not is_instance_valid(traveller): return
	if not traveller.local:
		if row.t<=.25 or row.out>=.92 or c.game.local_player.global_position.distance_squared_to(traveller.global_position)>=225.:
			if is_instance_valid(witness): witness.hide()
			return
		if not is_instance_valid(witness):
			witness=Witness.new()
			traveller.add_child(witness)
			witness.fit()
		witness.play(c,row,dt)
		return
	if not is_instance_valid(stage):
		stage=Passage.new()
		stage.loading=c.game.campaign_loading
		traveller.add_child(stage)
		stage.install(row.kind,traveller.camera.fov,shoes.mesh if is_instance_valid(shoes) else null)
	veil(c)
	if stage.visible:
		stage.play(c,row,row if c.game.authority else projection,aim,dt)
		if row.out<0. and not c.game.pointer.gameplay() and not c.game.pointer.blocked():
			stage.caption.text="点击鼠标左键恢复操作　·　Esc 暂停"

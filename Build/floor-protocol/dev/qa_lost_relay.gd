extends "res://dev/qa_bedside_relay.gd"
## Two independent ENet clients. Only the affected player sees the detour.
## Disconnect halfway, change peer ID, receive help, then share a ladder.
const Marks=preload("res://dev/inbreath_cases.gd")
const Path=preload("res://scripts/campaign/lost_stride.gd")
var lost
var event="D1-05"

func expected_event(): return event

func seat_guest(id: int,episode: String):
	var at=Marks.place(c,episode)
	c.rehouse_player(id,at)
	c.five_day.commit()
	return at

func face_point(at: Vector3):
	var v=at-p.global_position-Vector3.UP*1.64
	p.yaw=atan2(-v.x,-v.z)
	p.pitch=atan2(v.y,Vector2(v.x,v.z).length())

func owner_route():
	c.model.begin_five_day(26141001)
	c.State.FiveDay.enter(c.model,expected_event())
	if not check(c.model.save_game(),"private overnight fixture"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","real local server"): return
	write("lobby")
	if not await wait_for(func(): return game.roster.size()==2,"guest registered"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func(): return ready() and c.ready_peers.size()==1,"two arrivals",420.): return
	p=game.local_player
	game.pointer.engaged=true
	var original=c.ready_peers.keys()[0]
	var token=c.member_tokens[original]
	lost=c.five_day.air.lost
	seat_guest(original,"Stairs")
	write("night")
	if not await wait_for(func():return lost.row.get("id",0)==original and lost.row.seen,"guest advanced upstairs on the server",70.): return
	if not check(not p.restrained() and lost.stage==null and not lost.guide(c).is_empty(),"a witness, not a second victim"): return
	if DisplayServer.get_name()!="headless" and not check(not root.disable_3d,"host still sees the guest on the real stairs"): return
	var old=lost.row.serial
	lost.accept(1,old,Vector2.DOWN,Vector2.ZERO,true)
	lost.back(c,1,str(old))
	if not check(lost.row.out<0. and lost.axis.y<0.,"witness cannot move or release someone else"): return
	write("walked")
	if not await wait_for(func():return game.players.size()==1 and lost.row.is_empty(),"disconnect drops live lock",200.): return
	if not check(not c.model.has_fact("five_borrowed_floor") and lost.traveller==null,"no answer or live pawn for the absent guest"): return
	write("clear")
	if not await wait_for(func():return c.ready_peers.size()==1 and marked("back"),"guest rejoins",390.): return
	var guest=c.ready_peers.keys()[0]
	if not check(guest!=original and c.member_tokens[guest]==token,"same resident, different peer"): return
	seat_guest(guest,"Stairs")
	write("again")
	if not await wait_for(func():return lost.row.get("id",0)==guest and lost.row.seen,"new peer crosses the same real treads"): return
	var still=game.players[guest].position
	lost.accept(guest,old,Vector2.DOWN,Vector2.ZERO,true)
	if not check(lost.axis.y<=0. and lost.row.serial!=old,"previous encounter input retired"): return
	await step(10)
	if not check(still.distance_to(game.players[guest].position)<.15,"looping traveller stays on the visible stair"): return
	face_point(still+Vector3.UP*1.32)
	await step(4)
	if not p.effective_flashlight(): await take(KEY_F)
	if not await wait_for(func():return p.effective_flashlight() and lost.row.get("light",0.)>.12,"F and line of sight start a rescue",14.):
		print("LOST_LIGHT ",p.position,"->",still," torch=",p.flashlight," equipped=",p.inventory.equipped," beam=",p.effective_flashlight()," pose=",p.yaw," ",p.pitch," guide=",lost.guide(c)," row=",lost.row)
		return
	p.yaw+=PI
	await step(6)
	if not check(lost.row.light==0. and lost.row.helper==0,"turning the beam away breaks contact"): return
	if not check(not lost.watching(c),"looking away restores ordinary wayfinding"): return
	face_point(still+Vector3.UP*1.32)
	if not await wait_for(func():return lost.row.get("light",0.)>.27,"beam starts again",12.): return
	var items=preload("res://scripts/campaign/physical_items.gd")
	if not check(lost.watching(c) and c.instrument.target.is_empty() and items.peer_target(c,p)==0 and not c.prompt.text.contains("递给"),"no offer or route marker across the rescue"): return
	await shot("behind")
	if not await wait_for(func():return lost.row.get("ending","")=="beam","steady beam brings them back",10.): return
	if not await wait_for(func():return marked("home") and c.model.has_fact("five_borrowed_floor"),"shared evidence",30.): return
	if not check(not game.players[guest].restrained() and not p.restrained() and c.model.data.evidence.five_borrowed_floor.text.contains("照了我一下"),"both free, rescue in the ledger"): return
	if p.effective_flashlight(): await take(KEY_F)
	await step(18)
	seat_guest(guest,"Ladder")
	write("rail")
	if not await wait_for(func():return lost.row.get("id",0)==guest and lost.row.kind==Path.LADDER and lost.row.seen,"guest climbs up the original ladder",65.): return
	if not check(not p.lost and c.access.shafts.is_empty() and not game.players[guest].traversing,"the shared rail is already free"): return
	await point_at(Marks.upstairs(c))
	key(KEY_E); key(KEY_E,false)
	if not await wait_for(func():return p.traversing and c.access.riders.has(1),"a second player can mount while the first is still lost",8.): return
	write("other-mounted")
	if not await wait_for(func():return marked("woke") and lost.row.is_empty(),"guest Q arrives on the reliable channel",30.): return
	if not check(p.traversing and not c.model.has_fact("five_borrowed_rung"),"guest waking leaves the other rider alone"): return
	Input.action_press("back")
	var dismounted=await wait_for(func():return not p.traversing,"second player dismounts normally",10.)
	Input.action_release("back")
	if not dismounted: return
	seat_guest(guest,"Road")
	write("street")
	Input.action_press("forward")
	var entered=await wait_for(func():return p.lost and lost.row.seen,"host lost on foot",40.)
	if not entered: return
	var serial=lost.row.serial
	if not await wait_for(func():return game.players.size()==1 and marked("left"),"witness goes offline",55.): return
	if not check(p.lost and lost.row.serial==serial,"leaving spectator cannot end someone else's loop"): return
	write("walking")
	if not await wait_for(func():return marked("watching") and c.ready_peers.size()==1,"late witness receives the live road",400.): return
	Input.action_release("forward")
	if not await wait_for(func():return marked("stranger"),"guest sent an invalid return",12.): return
	await step(15)
	if not check(p.lost and lost.row.out<0. and lost.row.side==0.,"guest cannot steer or exit the host's view"): return
	key(KEY_Q); key(KEY_Q,false)
	if not await wait_for(func():return not p.lost and marked("ordinary"),"host returns on both ends",14.): return
	write("done")
	await wait_for(func():return marked("receipt"),"guest receipt")

func climb_stairs(label: String) -> bool:
	if not await wait_for(func():return marked(label) and p.position.distance_to(Marks.foot(c.five_day))<.48,"stationed at stair foot"): return false
	game.pointer.engaged=true
	p.yaw=PI*.5; p.pitch=.257
	await step(7)
	Input.action_press("forward")
	var entered=await wait_for(func():return p.lost and lost.row.seen,"guest steering their own endless staircase",31.)
	if not entered: print("LOST_GUEST_MISS pos=",p.position-c.ORIGIN," ui=",game.ui_block," focus=",game.pointer.gameplay()," live=",lost.row)
	return entered

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"night ready",420.): return
	p=game.local_player
	lost=c.five_day.air.lost
	if not await climb_stairs("night"): return
	if not await wait_for(func():return marked("walked"),"host saw the climb"): return
	Input.action_release("forward")
	game.return_menu()
	await game.campaign_loading.drain_requests()
	if not await wait_for(func():return marked("clear") and game.phase=="menu","first peer retired"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"second arrival",390.): return
	p=game.local_player
	lost=c.five_day.air.lost
	if not check(not p.lost and lost.row.is_empty(),"no private position restored from save"): return
	if DisplayServer.get_name()!="headless" and not check(not root.disable_3d,"disconnect during the stairs restores the street before rejoin"): return
	write("back")
	if not await climb_stairs("again"): return
	Input.action_release("forward")
	await shot("inside")
	if not await wait_for(func():return lost.row.get("light",0.)>.15,"received helper light",30.): return
	if not await wait_for(func():return not p.lost and c.public.evidence.has("five_borrowed_floor"),"guest released with same evidence",30.): return
	write("home")
	if not await wait_for(func():return marked("rail") and c.public.five_day.event=="D5-05" and p.position.y-c.ORIGIN.y< -9.,"below the cover"): return
	await point_at(Marks.upstairs(c))
	key(KEY_E); key(KEY_E,false)
	if not await wait_for(func():return p.traversing,"guest on the real rail",10.): return
	Input.action_press("forward")
	if not await wait_for(func():return p.lost and not p.traversing and lost.row.seen,"natural handoff to the phantom rail",50.): return
	Input.action_release("forward")
	if not await wait_for(func():return marked("other-mounted"),"another player takes the rail",19.): return
	key(KEY_Q); key(KEY_Q,false)
	if not await wait_for(func():return not p.lost,"manual return acknowledged",12.): return
	write("woke")
	if not await wait_for(func():return marked("street") and lost.row.get("id",0)==1 and lost.row.seen,"host on the night road",55.): return
	if not check(not p.restrained() and not lost.guide(c).is_empty() and lost.stage==null,"guest sees a stationary host"): return
	var serial=lost.row.serial
	game.return_menu()
	await game.campaign_loading.drain_requests()
	write("left")
	if not await wait_for(func():return marked("walking") and game.phase=="menu","host still walking"): return
	event="D3-03"
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"join during a live detour",360.): return
	p=game.local_player
	lost=c.five_day.air.lost
	game.pointer.engaged=true
	if not await wait_for(func():return lost.row.get("id",0)==1 and game.players[1].lost,"late arrival sees lost actor",12.): return
	if not check(lost.row.serial==serial and lost.row.seen and not p.restrained() and lost.stage==null,"same road, newcomer not trapped"): return
	if DisplayServer.get_name()!="headless" and not check(not root.disable_3d,"late observer keeps a real street view"): return
	write("watching")
	c._lost_stride.rpc_id(1,c.session_clock_epoch,lost.row.serial,Vector2.RIGHT,Vector2.ZERO,true)
	c.request("five_wake",str(lost.row.serial))
	write("stranger")
	if not await wait_for(func():return lost.row.is_empty() and not game.players[1].lost,"guest observes a normal return",19.): return
	write("ordinary")
	if await wait_for(func():return marked("done"),"host complete"): write("receipt")

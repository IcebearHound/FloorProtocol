extends "res://dev/qa_bedside_relay.gd"
## Two independent household identities over loopback ENet. The guest
## disappears mid-gesture and reclaims the visit with a different peer ID.
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
var hall

func expected_event(): return "D2-04"

func owner_route():
	c.model.begin_five_day(26141001)
	c.State.FiveDay.enter(c.model,expected_event())
	c.model.data.five_day.done.escape=true
	if not check(c.model.save_game(),"temporary return from the alley"): return
	game.listen_port=port
	game.boot_args.append("--host-test"); game.host_game(); game.boot_args.remove_at(game.boot_args.size()-1)
	if not check(game.phase=="lobby","local lobby"): return
	write("lobby")
	if not await wait_for(func():return game.roster.size()==2,"guest registered"): return
	await game.campaign_loading.begin(true)
	if not await wait_for(func():return ready() and c.ready_peers.size()==1,"two arrivals",300.): return
	hall=c.five_day.seventh; p=game.local_player
	c.model.data.five_day.world.alley.escaped=true
	for id in game.players: c.rehouse_player(id,hall.landing())
	c.five_day.commit()
	var original=c.ready_peers.keys()[0]
	var member=c.member_tokens[original]
	write("landing")
	if not await wait_for(func():return marked("claimed") and game.players.size()==1,"guest offline mid-ceremony",180.): return
	if not check(not c.public.five_day.done.has("seventh") and c.public.five_day.world.seventh[member].beat==Rite.CLAIM,"host has not borrowed a gesture"): return
	write("absent")
	if not await wait_for(func():return c.ready_peers.size()==1 and marked("rejoined"),"guest reattached",300.): return
	var current=c.ready_peers.keys()[0]
	if not check(current!=original and c.member_tokens[current]==member and Rite.visitor(c.public,current).beat==Rite.CLAIM,"new peer restored the right reply"): return
	write("verified")
	if not await wait_for(func():return marked("guest-home") and Rite.visitor(c.public,current).get("beat",0)==Rite.HOME,"guest home in real roster"): return
	if not check(not c.public.five_day.done.has("seventh") and hall.local_beat()==Rite.OUTSIDE,"the host still owes a visit"): return
	if not await visit(false): return
	if not await wait_for(func():return c.public.five_day.done.has("seventh") and marked("unlocked"),"both saw the release"): return
	check(c.State.FiveDay.available(c.public,c.State.FiveDay.find_task(c.public,"rest")),"household may sleep")
	write("done")
	await wait_for(func():return marked("receipt"),"guest receipt")

func guest_route():
	if not await wait_for(func():return marked("lobby"),"local server"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(func():return ready() and marked("landing"),"landing prepared",300.): return
	hall=c.five_day.seventh; p=game.local_player
	if not await visit(true): return
	write("claimed")
	game.return_menu()
	await game.campaign_loading.drain_requests()
	if not await wait_for(func():return marked("absent") and game.phase=="menu","first peer retired"): return
	game.join_game("127.0.0.1:"+str(port))
	if not await wait_for(ready,"same resident rejoins",300.): return
	hall=c.five_day.seventh; p=game.local_player
	if not await wait_for(func():return hall.local_beat()==Rite.CLAIM and hall.at_door(p),"saved at the original threshold with a reply",35.): return
	write("rejoined")
	if not await wait_for(func():return marked("verified"),"host matched household identity"): return
	if not await visit(false): return
	if not await wait_for(func():return hall.local_beat()==Rite.HOME and not hall.inside(p.position),"guest returned"): return
	if not check(not c.public.five_day.done.has("seventh") and not c.State.FiveDay.available(c.public,c.State.FiveDay.find_task(c.public,"rest")),"one visitor cannot release a two-person household"): return
	write("guest-home")
	if not await wait_for(func():return c.public.five_day.done.has("seventh"),"team release synchronized"): return
	write("unlocked")
	if await wait_for(func():return marked("done"),"host also home"): write("receipt")

func visit(stop_after_bow: bool) -> bool:
	if not await wait_for(func():return hall.night==2 and hall.at_door(p),"on the stair",30.): return false
	game.pointer.engaged=true
	var resume=hall.local_beat()==Rite.CLAIM
	await point_at(c.targets[Rite.DOOR])
	if not await wait_for(func():return hall.closed() and c.aim()==Rite.DOOR,"door in reach",12.): return false
	await take()
	if not await wait_for(func():return hall.inside(p.position) and hall.local_beat()>0,"reliable threshold",15.): return false
	if not check(p.trail_revision>0 and p.last_safe.distance_to(p.position)<1.,"motion restarts on the right side"): return false
	var base=c.ORIGIN+Rite.ORIGIN
	if not await walk_line("real cushion",base+Rite.CUSHION): return false
	if not resume:
		p.yaw=0.; p.pitch=-.1
		if not await wait_for(func():return hall.local_beat()==Rite.ANSWER,"server saw the gaze",15.): return false
		p.pitch=-1.02
		if not await wait_for(func():return hall.local_beat()==Rite.CLAIM,"server saw the bow",15.): return false
	if stop_after_bow: return true
	await point_at(c.targets[Rite.KNOT])
	await take()
	if not await wait_for(func():return hall.local_beat()==Rite.RELEASED,"received silk",15.): return false
	if not await walk_line("real return",base+Vector3(0.,0.,-1.2)): return false
	await point_at(c.targets[Rite.EXIT])
	await take()
	return await wait_for(func():return hall.at_door(p),"stair pose received",15.)

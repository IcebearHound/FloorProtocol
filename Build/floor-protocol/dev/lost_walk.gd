extends RefCounted
## Answer the detours using just ordinary controls. Shared by map tests,
## network tests and the campaign's continuous on-foot route.
const Path=preload("res://scripts/campaign/lost_stride.gd")

static func release():
	for key in ["forward","back","left","right","sprint"]: Input.action_release(key)

static func look(route,angle: Vector2):
	var mouse=InputEventMouseMotion.new()
	mouse.screen_relative=angle/route.game.sensitivity
	if route.game.invert_y: mouse.screen_relative.y*=-1.
	route.game._input(mouse)

static func solve(route) -> bool:
	var c=route.c
	var p=route.p
	var lost=c.five_day.air.lost.mine
	if not p.lost or not lost or lost.row.get("id",0)!=p.peer_id: return false
	var kind=lost.row.kind
	var start=p.position
	var health=p.health
	release()
	var last=""
	for i in 1600:
		var row=lost.row
		if row.is_empty() or not p.lost or c.failure or p.downed: break
		var wanted=""
		if row.out<0.:
			match kind:
				Path.STAIR:
					wanted="back" if row.seen else "forward"
				Path.ROAD:
					if not row.seen or absf(wrapf(row.at-Path.STOP,-Path.BLOCK*.5,Path.BLOCK*.5))>.65: wanted="forward"
					elif row.side<3.: wanted="right"
				Path.LADDER:
					if not row.seen: wanted="forward" if row.up else "back"
					elif absf(lost.aim.y-(-1.15 if row.up else 1.15))>.015:
						look(route,Vector2(0,lost.aim.y-(-1.15 if row.up else 1.15)))
		if last!=wanted:
			if last!="": Input.action_release(last)
			if wanted!="": Input.action_press(wanted)
			last=wanted
		await route.step()
	release()
	await route.step(3)
	return route.check(not p.lost and not p.restrained() and not c.failure and health<=p.health and p.position.distance_to(start)<.34 and c.public.evidence.has("five_"+Path.FACTS[kind]),"on-foot return from "+Path.TITLES[kind])

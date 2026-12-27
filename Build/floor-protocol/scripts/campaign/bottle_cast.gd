extends RefCounted
## The server throws from the acting body, never from a coordinate in the
## request. The arc is a sight, not a lock: a closing door can catch a cast.
const Bottle=preload("res://scripts/campaign/rattle_bottle.gd")
const Ration=preload("res://scripts/campaign/field_ration.gd")
const GRAVITY=Vector3.DOWN*17.5
const STEP=.05
const CLEARANCE=1.1
const MAX_STEPS=39
var throwing={}
var flying=[]
var guide: Control

func restore():
	if is_instance_valid(guide): guide.queue_free()
	guide=null
	for shot in flying:
		if is_instance_valid(shot.mesh): shot.mesh.queue_free()
	flying.clear()
	throwing={}

static func point(at: Vector3,speed: Vector3,t: float) -> Vector3:
	return at+t*(speed+.5*t*GRAVITY)

static func trajectory(p) -> Dictionary:
	var space=p.get_world_3d().direct_space_state
	var basis=Basis.from_euler(Vector3(p.pitch,p.yaw,0))
	var eye=p.global_position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var at=eye+basis*Vector3(.17,-.14,-.22)
	var speed=-basis.z*9.+Vector3.UP*2.74
	var ray=PhysicsRayQueryParameters3D.create(eye,at,9)
	ray.hit_from_inside=true
	if not space.intersect_ray(ray).is_empty(): return {}
	for i in range(1,MAX_STEPS+1):
		ray.from=ray.to
		ray.to=point(at,speed,i*STEP)
		var hit=space.intersect_ray(ray)
		if hit.is_empty(): continue
		if hit.position.distance_to(eye)<CLEARANCE: return {}
		var t=STEP*(i-1+ray.from.distance_to(hit.position)/maxf(.0001,ray.from.distance_to(ray.to)))
		return {"at":at,"speed":speed,"time":t,"end":hit.position}
	return {}

func request(w,id: int):
	var c=w.c; var p=c.game.players.get(id); var data=c.model.data
	if not is_instance_valid(p) or p.inventory.equipped!=Bottle.NAME or data.stage!="home": return
	if c.life_view.sleeping or not Ration.free_hands(c,p,data) or not c.furniture.session(id).is_empty(): return
	if float(data.total_time)<float(c.nutrition_cooldowns.get(id,0)): return
	var token=str(c.member_tokens.get(id,""))
	var pack=data.physical_items.bags.get(token,{})
	if token.is_empty() or int(pack.get(Bottle.NAME,0))<=0: return
	var path=trajectory(p)
	if path.is_empty():
		c.send_message(id,"往远处瞄","bottle_blocked")
		return
	pack[Bottle.NAME]-=1
	p.inventory.equipped="none"
	p.inventory.begin(p,"interact")
	c.remember_member(id)
	path["sender"]=id
	launch(w,path)
	# One event on the existing reliable spend. It isn't a persistent
	# pickup, a motion delta or an event to replay on a late join.
	throwing=path
	w.commit()
	throwing={}

func launch(w,path: Dictionary):
	if not is_instance_valid(w.root): return
	var actor=w.c.game.players.get(path.sender)
	if is_instance_valid(actor):
		actor.held_item.release(Bottle.NAME)
		if actor.local: actor.set_meta(&"cast_release_ms",Time.get_ticks_msec())
	var model: Node3D
	if DisplayServer.get_name()!="headless":
		model=Bottle.make()
		w.root.add_child(model)
		model.global_position=path.at
		model.visible=not is_instance_valid(actor) or not actor.local
		if not w.c.game.sound.samples.has("rattle"): w.c.game.sound.samples.rattle=Bottle.clatter()
	flying.append({"mesh":model,"at":path.at,"speed":path.speed,"age":0.,"landed":false})

func strike(w,pos: Vector3):
	var c=w.c
	if DisplayServer.get_name()!="headless": c.game.sound.spatial("rattle",pos,-3.)
	if not c.game.authority: return
	var rows=c.model.data.five_day.world.actors
	for key in w.actors:
		var body=w.actors[key]
		if not is_instance_valid(body) or not rows.get(key,{}).get("chasing",false): continue
		body.pursuit.hear(c,body,pos)

func tick(w,delta: float):
	var p=w.c.game.local_player
	if is_instance_valid(p) and p.inventory.equipped==Bottle.NAME and not is_instance_valid(guide) and DisplayServer.get_name()!="headless":
		guide=preload("res://scripts/campaign/bottle_mark.gd").new()
		guide.mount(w)
	if is_instance_valid(guide): guide.aim(p,delta)
	if flying.is_empty(): return
	for i in range(flying.size()-1,-1,-1):
		var shot=flying[i]
		shot.age+=delta
		if shot.age>2. or not is_instance_valid(w.root):
			if is_instance_valid(shot.mesh): shot.mesh.queue_free()
			flying.remove_at(i)
			continue
		if shot.landed:
			if is_instance_valid(shot.mesh):
				shot.mesh.scale=Vector3.ONE*maxf(.001,1.-smoothstep(1.6,2.,shot.age))
			continue
		var target=point(shot.at,shot.speed,delta)
		var ray=PhysicsRayQueryParameters3D.create(shot.at,target,9)
		ray.hit_from_inside=true
		var hit=w.root.get_world_3d().direct_space_state.intersect_ray(ray)
		shot.speed+=GRAVITY*delta
		if not hit.is_empty():
			target=hit.position+hit.normal*.04
			if not shot.has("contact"):
				shot["contact"]=hit.position
				strike(w,target)
			if hit.normal.y>.52:
				shot.landed=true
			else:
				shot.speed=shot.speed.bounce(hit.normal)*.22 if hit.normal.is_normalized() else Vector3.DOWN
		shot.at=target
		if is_instance_valid(shot.mesh):
			if shot.age>.027: shot.mesh.show()
			shot.mesh.global_position=target
			shot.mesh.rotation=Vector3(PI*.5 if shot.landed else -shot.age*19.,shot.age*3.,0)

extends Node3D
## The public relay borrows the district geometry, not the household DVR.
## It never changes an installed lens, its recording, or the team's channel.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Incidents=preload("res://scripts/campaign/broadcast_incidents.gd")
enum {MAIN,NORTH,PORCH,HIGH,POST,WASH,CLINIC,ALLEY}
const NAMES=["直播","北窗","门外","远景","驿站","洗衣房","门诊","后巷"]
const PLACES=["国家应急广播","客厅北窗","A02  住宅门外","A02  街区远景","B07  驿站雨棚","B04  洗衣房 04","B01  门诊走廊","B05  便利店后巷"]
# Cut on the existing story beats, not a cycling timer. Return to the
# announcer between incidents and stay there for the final instructions.
# Remote images are atmosphere: no channel or mark is a task receipt.
const RELAY=[
	[1.8,8.4,POST], [13.2,20.,ALLEY], [21.5,27.5,WASH],
	[30.,36.2,PORCH], [38.,44.5,CLINIC], [46.5,52.,WASH],
	[59.,67.,POST], [73.,80.,CLINIC], [82.,89.,ALLEY],
	[90.,97.,HIGH], [98.,104.,NORTH], [105.,111.,WASH],
	[112.,118.5,POST], [120.,127.,CLINIC], [131.,137.,ALLEY],
	[140.,147.,WASH], [151.,158.,POST], [162.,168.,CLINIC],
	[171.,177.,ALLEY], [177.,182.,POST]
]

static func directed_channel(time: float,window_available: bool) -> int:
	for cut in RELAY:
		if time<cut[0]: break
		if time<cut[1]: return MAIN if cut[2]==NORTH and not window_available else cut[2]
	return MAIN

# Beats belong to programme time, not the time since the last camera change.
const CUTS={POST:[62.,94.,154.,179.],WASH:[48.,107.,143.,186.],CLINIC:[76.3,122.],ALLEY:[15.3,85.,134.,174.]}
const FOLEY={
	POST:[[6.2,"step_heavy"],[62.1,"case_clasp"],[94.1,"desk_paper"],[114.5,"step_scrape"],[154.2,"step_scrape"],[179.1,"door_knock"]],
	WASH:[[23.3,"locker_tap"],[24.7,"locker_tap"],[48.1,"locker_rattle"],[107.1,"spindle_stop"],[143.1,"locker_tap"],[186.1,"locker_rattle"]],
	CLINIC:[[40.1,"step_scrape"],[76.3,"door_knock"],[122.2,"step_scrape"],[165.2,"step_heavy"]],
	ALLEY:[[14.4,"step_heavy"],[15.3,"attack_hit"],[16.1,"attack_fall"],[29.1,"step_scrape"],[85.1,"step_heavy"],[135.3,"step_scrape"],[174.1,"attack_breath"]]
}
signal disconnected
var last=-1
var playhead=-INF
var actors

static func breakup(index: int,time: float) -> float:
	if CUTS.has(index):
		for cut in CUTS[index]:
			if absf(time-cut)<.35: return 1.-smoothstep(.06,.35,absf(time-cut))
	return 0.

func suspend():
	if last<0: return
	disconnected.emit()
	hide()
	last=-1
	playhead=-INF

func present(w,lens: Camera3D,index: int,time: float,zoom: bool):
	var c=w.c
	var changed=last!=index
	if changed:
		suspend()
		last=index
		if index>=POST:
			show()
			if not actors:
				actors=Incidents.new()
				add_child(actors)
	lens.cull_mask=5 | (Incidents.LAYER if index>=POST else 0)
	lens.environment=c.device_optical_environment()
	match index:
		PORCH:
			var entry=w.group_visit
			aim(lens,c.ORIGIN+entry.CAMERA_AT+Vector3(0,-.17,.4),c.ORIGIN+entry.CAMERA_LOOK,63.,zoom)
		HIGH:
			var block=Space.point(c,"A02",Vector3(-10.2,1.2,-15.5))
			aim(lens,c.ORIGIN+block+Vector3(6,17,23),c.ORIGIN+block,47.,zoom)
		POST:
			var post=w.preparation.surveillance.SITES.post
			if changed: locate(Space.point(c,"B07",Vector3(-38.3,.17,60.75)),-.42)
			aim(lens,c.ORIGIN+post[0]+Vector3(.07,-.36,-.18),c.ORIGIN+post[1],48.,zoom)
			actors.queue_at_post(time)
		WASH:
			# Look diagonally down the open side of the real 04 porthole.
			if changed: locate(Space.point(c,"B04",Vector3(-47.05,.14,-73.58)))
			aim(lens,to_global(Vector3(2.64,2.49,2.19)),to_global(Vector3(-.2,1.23,0)),53.,zoom)
			actors.wash(time)
		CLINIC:
			if changed: locate(Space.point(c,"B01",Vector3(-80.65,.012,-44.97)))
			aim(lens,to_global(Vector3(1.13,2.29,2.51)),to_global(Vector3(0,.94,0)),66.,zoom)
			actors.ward(time)
		ALLEY:
			if changed: locate(Space.point(c,"B05",Vector3(26.45,.15,-85.8)))
			aim(lens,to_global(Vector3(-1.85,2.68,4.7)),to_global(Vector3(0,.91,0)),43.,zoom)
			actors.alley(time)
	# Don't replay a hit on tune-in, a seek, or a hitch. Disconnect only the
	# local foley on a cut; the announcer continues on the Voice bus.
	if FOLEY.has(index) and time>playhead and time-playhead<.45:
		for cue in FOLEY[index]:
			if playhead<cue[0] and time>=cue[0]: c.game.sound.effect(cue[1],-20.,.84,disconnected)
	playhead=time

func locate(base: Vector3,yaw:=0.):
	position=base
	rotation.y=yaw
	actors.clear_shot()
	# The tiled corridor, laundrette sill and road have different finishes.
	# Locate the soles and stains together without moving the wall camera.
	var ray=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.3,global_position-Vector3.UP*.35,1)
	var hit=get_world_3d().direct_space_state.intersect_ray(ray)
	actors.position.y=hit.position.y-global_position.y+.003 if not hit.is_empty() and hit.normal.y>.98 else 0.

func aim(lens: Camera3D,eye: Vector3,subject: Vector3,wide: float,zoom: bool):
	lens.global_transform=Transform3D(Basis.looking_at((subject-eye).normalized()),eye)
	lens.fov=wide*.78 if zoom else wide

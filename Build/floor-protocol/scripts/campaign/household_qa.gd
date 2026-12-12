extends RefCounted
const Tasks=preload("res://scripts/campaign/household_tasks.gd")

func use(qa,c,station: String,action: String,value: String=""):
	if not qa.approaches.has(station): qa.check(false,"household missing physical approach "+station); return
	qa.game.local_player.position=qa.approaches[station]
	c.perform(1,action,value,station)

func run(qa,c):
	var s=c.model; var saved=s.data.duplicate(true); var p=qa.game.local_player
	var corrupt=saved.duplicate(true); corrupt.cargo={"item":"parcel","holder":1,"position":["bad",0,0]}
	qa.check(not s.valid(corrupt),"corrupt cargo position rejected before loading")
	var legacy=saved.duplicate(true); legacy.erase("cargo"); legacy.erase("home_tasks")
	qa.check(s.valid(legacy),"legacy saves remain valid without new errands")
	var parts=int(s.data.supplies.parts)
	use(qa,c,"power_home","home_replace")
	qa.check(s.data.supplies.parts==parts,"repair cannot consume material before isolation")
	use(qa,c,"diagram_home","home_diagram")
	var circuit=int(s.data.seed)%3
	use(qa,c,"power_home","home_isolate",str((circuit+1)%3))
	qa.check(not s.data.home_tasks.get("isolated",false),"wrong circuit leaves safe recoverable repair state")
	use(qa,c,"power_home","home_isolate",str(circuit))
	use(qa,c,"power_home","home_replace")
	use(qa,c,"power_home","home_replace")
	qa.check(s.data.supplies.parts==parts-1,"repeated replacement cannot spend twice")
	use(qa,c,"power_home","home_reset")
	use(qa,c,"power_home","home_reset")
	qa.check(s.data.supplies.parts==parts+1 and s.data.home_tasks.lamp_fixed,"real station repair awards remaining material once")
	var lit=false
	for n in c.map.get_children():
		if n is Light3D and n.get_meta("circuit","")=="hallway" and n.light_energy>.4: lit=true
	qa.check(lit,"repair result changes actual hallway light")
	s.data.day=3; c.public=s.public_view(); c.update_stage()
	var funds=int(s.data.funds); var water=int(s.data.supplies.water)
	use(qa,c,"shop","home_water")
	qa.check(Tasks.carrying(s.data,1) and s.data.funds==funds-3 and s.data.supplies.water==water,"buying crate creates physical cargo without teleporting water to inventory")
	if DisplayServer.get_name()!="headless":
		p.position=c.ORIGIN+Vector3(-33,-6.4,16.7); p.yaw=PI/2; p.pitch=.2; c.close_panel()
		await qa.get_tree().create_timer(.3).timeout
		await qa.capture("carrying-water.png")
	use(qa,c,"shop","home_water")
	qa.check(s.data.funds==funds-3,"second pickup cannot create duplicate crate or charge")
	var view=s.public_view()
	qa.check(not view.cargo.has("token"),"cargo does not disclose reconnect token")
	var before=s.data.cargo.duplicate(true)
	s.act("home_unload","",{"id":555})
	qa.check(s.data.cargo==before,"noncarrier cannot unload teammate cargo")
	p.position=c.ORIGIN+Vector3(-1,0,3.6)
	c.perform(1,"home_drop","","")
	qa.check(s.data.cargo.holder==0 and c.targets.has("errand_cargo"),"dropped cargo becomes a physical pickup")
	await qa.get_tree().physics_frame
	p.position+=Vector3(.6,0,.6)
	p.camera.look_at(c.targets.errand_cargo.global_position)
	qa.check(c.aim()=="errand_cargo","first person ray can aim at dropped cargo")
	c.perform(1,"home_pickup","","errand_cargo")
	qa.check(Tasks.carrying(s.data,1),"actual pickup station restores possession")
	s.data.supplies.water=12
	use(qa,c,"pantry","home_unload")
	qa.check(not s.data.cargo.is_empty() and s.data.supplies.water==12,"full storage keeps crate without destroying goods")
	use(qa,c,"pantry","home_donate")
	qa.check(s.data.cargo.is_empty() and s.data.home_tasks.water_done and s.data.funds==funds-2,"donation resolves full storage without blocking rest")
	use(qa,c,"shop","home_water")
	qa.check(s.data.cargo.is_empty(),"completed household quota cannot be farmed")
	s.data.day=4; s.data.power=120; c.public=s.public_view()
	use(qa,c,"power_home","home_load","hallway")
	qa.check(not Tasks.cameras_online(c.public),"lighting-only route actually disconnects optical cameras")
	use(qa,c,"power_home","home_load","cameras")
	var cameras_rate=Tasks.power_rate(c.public)
	qa.check(Tasks.cameras_online(c.public),"camera-only route restores optical power")
	use(qa,c,"power_home","home_load","balanced")
	qa.check(Tasks.power_rate(c.public)>cameras_rate,"power tradeoff changes real battery load")
	qa.check(s.save_game("user://qa-household.json"),"household transaction save")
	var reloaded=load("res://scripts/campaign/campaign_state.gd").new(); reloaded.load_game("user://qa-household.json")
	qa.check(reloaded.data.home_tasks.water_done and reloaded.data.home_tasks.lamp_fixed,"household quotas and repairs survive reload")
	s.data=saved; c.public=s.public_view(); c.update_stage()

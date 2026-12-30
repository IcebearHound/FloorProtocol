extends SceneTree
## Drive the player's real cost curve and the live Range contract on
## both full and nutrition-limited tanks. No world, no player profile.
const Gauge=preload("res://scripts/campaign/pixel_status_bar.gd")
const Air=preload("res://scripts/after_run.gd")
const Audio=preload("res://scripts/sound.gd")
const Actor=preload("res://scripts/player.gd")
class Stage extends Node:
	const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
	var public={"stage":"home","nutrition":{"1":{"hunger":100.,"hydration":100.}}}
	var game
	var enabled=false
	var active=true
	var paused=false
	var failure=false

class Hall extends Node:
	var campaign=Stage.new()
	var state={"elapsed":0.}
	var ui_block=false
	var phase="playing"
	var local_player
	var pointer
	var sound
	var hush=0.
	var calls=[]
	func gameplay(): return true
	func effect(key,volume,pitch): calls.append([key,volume,pitch])

var hall=Hall.new()
var p=Actor.new()
var failures=0
var checks=0
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
func _initialize(): run.call_deferred()

func expect(ok: bool,what: String):
	checks+=1
	if not ok:
		failures+=1
		push_error("FAIL "+what)

func exert(hydration: float,hz: int,carry_on: bool):
	hall.campaign.public.nutrition["1"].hydration=hydration
	p.stamina=p.stamina_limit(); p.sprint_exhausted=false
	var mic=Air.new()
	var dt=1./hz
	var count=0
	var first=-1.
	var second=-1.
	var released=false
	for tick in range(hz*13):
		var run=not p.sprint_exhausted and not released
		p.update_stamina(dt,run)
		var ratio=p.stamina/p.stamina_limit()
		var heard=mic.step(dt,run,ratio,p.sprint_exhausted)
		if heard.is_empty(): continue
		count+=1
		if count==1:
			first=tick*dt
			expect(heard==Air.PUSH and ratio<=Air.WARNING and ratio>.19,"usable warning before exhaustion")
			released=not carry_on
		elif count==2:
			second=tick*dt
			expect(heard==(Air.WINDED if carry_on else Air.RELEASE),"observed the player's response")
	expect(count==2 and second-first>1.1,"no repeated loop or stacked takes")
	print("WIND hydration=",hydration," hz=",hz," to_lock=",carry_on," at=",first," ",second," count=",count)

func energy_drink():
	var data=hall.campaign.public
	var n=data.nutrition["1"]
	hall.campaign.Nutrition.restore_consumed(data,1,"energy_drink")
	p.stamina=0.; p.sprint_exhausted=true
	p.update_stamina(1.,false)
	expect(is_equal_approx(p.stamina,28.5) and p.sprint_exhausted,"boost speeds recovery without skipping the rearm threshold")
	n.hydration=5.
	p.stamina=0.; p.update_stamina(1.,false)
	expect(is_equal_approx(p.stamina,14.25) and p.stamina_limit()==p.max_stamina()*.5,"boost respects the dehydration cap")
	n.hydration=0.
	p.update_stamina(1.,false)
	expect(p.stamina==0.,"no running on an empty hydration bar")
	hall.campaign.Nutrition.tick(data,45.,{1:true})
	n.hydration=100.; n.hunger=100.
	p.update_stamina(1.,false)
	expect(is_equal_approx(p.stamina,19.),"ordinary recovery resumes at expiry")

func cues():
	var bank=Audio.effects([])
	for key in Air.PARTS:
		var clip=load(bank[key]) as AudioStreamWAV
		expect(clip.mix_rate==24000 and not clip.stereo and clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and clip.get_length()>.91,"dry one shot "+key)
		expect(Audio.effect_priority(key)<Audio.effect_priority("door_pound"),"footfall pool only")
	var mixer=Audio.new()
	mixer.game=hall; hall.local_player=p
	var voice=AudioStreamPlayer.new()
	root.add_child(voice)
	mixer.effect_pool.append(voice)
	mixer.samples[Air.WINDED]=load(bank[Air.WINDED])
	mixer.samples.door_pound=load(bank.door_pound)
	mixer.effect(Air.WINDED,-26.)
	expect(mixer.own_breath==voice and voice.playing,"local exhale starts on a free channel")
	p.hidden=true
	mixer.conceal_breath(.02)
	expect(voice.volume_db< -27. and voice.playing,"duck before stopping")
	mixer.conceal_breath(.11)
	expect(not voice.playing and not mixer.own_breath,"hide leaves the space to the enemy")
	p.hidden=false
	mixer.effect(Air.WINDED,-29.)
	mixer.effect("door_pound",-26.)
	expect(not mixer.own_breath and voice.get_meta("sfx_key")=="door_pound","priority cue can re-use and keep its channel")
	voice.stop(); mixer.finish_effect_voice(voice)
	voice.free(); mixer.free()
	var mic=Air.new()
	var sounds=[]
	for i in 180:
		var cue=mic.step(1./60.,i%15<4,.15,false)
		if not cue.is_empty(): sounds.append(cue)
	expect(sounds.is_empty(),"tiny taps are not a sprint")
	var puffs=[]
	for i in 780:
		var heard=mic.step(1./60.,i%600<80,.14 if i%600<80 else .66,false)
		if not heard.is_empty(): puffs.append(heard)
	print("TAKES ",puffs)
	expect(puffs==[Air.PUSH,Air.RELEASE,Air.SOFT,Air.RELEASE],"quiet intervals alternate the take")
	p.stamina=10.
	p.sprint_exhausted=false
	p.grounded=true
	for i in 150:
		await physics_frame
		hall.ui_block=i>=60 and i<100
		p.lungs.contact(p,hall.campaign,1./60.,true,0. if i>=100 else .083)
	expect(hall.calls.size()==1 and hall.calls[0][0]==Air.PUSH,"pause cancels the tail and pushing a wall cannot restart it")
	p.lungs.clear()

func paint(stamina: float,water: float,spent: bool,fast: bool,low: bool,y: float):
	hall.campaign.public.nutrition["1"].hydration=water
	p.stamina=stamina
	p.sprint_exhausted=spent
	p.view_running=fast
	p.crouching=low
	p.free_look_presented=low
	var actual
	for i in 2:
		var bar=Gauge.create("stamina")
		root.add_child(bar)
		bar.position=Vector2(65 if i==0 else 332,y)
		if i: bar.scale=Vector2.ONE*2.1
		Gauge.update_stamina(bar,p)
		if not i: actual=bar
	return actual

func plates():
	var base=ColorRect.new(); base.color=Color("1d2122")
	base.size=root.get_visible_rect().size
	root.add_child(base)
	var fast=paint(97.,100.,false,true,false,31)
	var low=paint(24.,100.,false,true,false,114)
	var empty=paint(17.,100.,true,false,false,197)
	var thirst=paint(15.,5.,true,false,false,280)
	var stealth=paint(12.,5.,true,false,true,363)
	var rested=paint(43.,100.,true,false,false,446)
	expect(fast.ratio>fast.reserve and "体力将尽" not in fast.accessibility_name,"normal stride")
	expect(low.reserve>low.ratio and "体力将尽" in low.accessibility_name,"same warning on and off screen")
	expect(is_equal_approx(empty.rearm,p.SPRINT_REARM) and "45" in empty.accessibility_name,"full capacity rearm")
	expect(thirst.rearm==empty.rearm*.5 and "23" in thirst.accessibility_name,"rearm follows effective cap")
	expect(stealth.low and stealth.rearm==thirst.rearm,"crouch is independent")
	p.stamina=45.
	p.sprint_exhausted=false
	Gauge.update_stamina(rested,p)
	expect(rested.rearm==0. and rested.animation_time>0. and "回气" not in rested.accessibility_name,"positive cue at actual rearm")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		expect(root.get_texture().get_image().save_webp(output.path_join("second-wind.webp"),false,.98)==OK,"rendered scales")
	await create_timer(.86).timeout
	expect(rested.animation_time==0. and not rested.is_processing(),"no idle animation")

func run():
	root.unfocusable=true
	hall.campaign.game=hall
	hall.add_child(hall.campaign)
	hall.pointer=hall; hall.sound=hall
	p.game=hall
	energy_drink()
	for hz in [30,60,120]:
		exert(100.,hz,true)
		exert(5.,hz,true)
		exert(100.,hz,false)
	await cues()
	await plates()
	p.free()
	hall.free()
	print("SECOND_WIND ",checks," checks ",failures," failures")
	quit(0 if not failures else 1)

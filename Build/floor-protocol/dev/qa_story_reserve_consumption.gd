extends SceneTree
## Pure RefCounted prerequisite fixtures; no scene, player node or user save.
const Reserve=preload("res://scripts/campaign/five_day_reserve.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Nutrition=preload("res://scripts/campaign/nutrition_rules.gd")
const Tools=preload("res://scripts/campaign/five_day_well_tools.gd")
class Context extends RefCounted:
	const Domestic=preload("res://scripts/campaign/domestic.gd")
	var model
	var game={"players":{}}
class World extends RefCounted:
	var underground={}
var checks=[]
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,title: String):
	checks.append({"pass":ok,"detail":title}); print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)
func fixture(event: String,count: int=1) -> Dictionary:
	var context=Context.new(); context.model=State.new(); context.model.begin_five_day(26141003)
	State.FiveDay.enter(context.model,event)
	context.model.data.five_day.world={"preparation":{"backup_connected":true}}
	for id in range(1,count+1): context.game.players[id]=true
	var world=World.new(); var tools=Tools.new(); tools.c=context; world.underground.tools_line=tools
	var reserve=Reserve.new(); reserve.c=context; reserve.w=world
	var f=context.model.data.five_day; var s=reserve.state()
	context.model.data.supplies.bread=0; context.model.data.supplies.water=0
	s.goods={"bread":count*2,"water":count*2,"parts":6 if event=="D4-02" else 2}
	for key in Reserve.GEAR: f.items[key]=true; s.gear[key]=true
	context.model.data.flags.radio_location="bathroom"; s.radio_cell=true
	if event=="D5-04":
		for key in Reserve.EVAC_GEAR: f.items[key]=true; s.gear[key]=true
		f.world.well_tools={"progress":1.0,"mode":"stored","holder":0,"token":"","blocked":false}
		context.model.data.supplies.flashlight=1
	return {"context":context,"world":world,"reserve":reserve}

func field_supplies():
	var sample=fixture("D4-02")
	var box=sample.reserve; var data=box.c.model.data; var f=data.five_day
	var host="a".repeat(64); var guest="b".repeat(64); var pilot="c".repeat(64)
	var ground={"1":{"item":"bread","at":[0,0,1],"region":"home"},"2":{"item":"medical_kit","at":[1,0,1],"region":"home"}}
	var bags={host:{},guest:{"water":2,"parts":4},pilot:{"water":1}}
	data.physical_items={"members":{"1":host,"9":pilot},"bags":bags,"ground":ground,
		"freight":{"car":[{"item":"bread","owner":guest},{"item":"parts","owner":guest}]},
		"airlift":{pilot:{"load":"parts","phase":"grounded"},guest:{"load":"water","phase":"manual"}}}
	box.state().goods={"parts":4}; box.state().gear.erase("medical_kit")
	f.done.route=true; f.world.preparation.repair_granted=true
	data.supplies.water=3; data.supplies.parts=4
	var run=State.FiveDay.Run
	var before=data.duplicate(true)
	check(run.quote(data,"desk",1,0).goods=={"water":1},"floor and shared freight count; absent bags and absent pilot's ordinary payload do not")
	check(run.parts_missing(data)==0,"active pilot and a shared boot both count before checkout")
	check(box.line_for(data,1,"medical_kit").info.contains("地上") and box.line_for(data,1,"bread").info.contains("地上"),"reserve points to real dropped supplies")
	check(box.line_for(data,1,"water").info.contains("队友") and box.line_for(data,1,"parts").info.contains("收机"),"a registered member still loading the scene counts; a stopped pilot can pack")
	check(before==data,"preview never moves supplies or charges the buyer")
	data.physical_items.members.erase("9")
	run.refresh(data,1)
	check(f.done.has("food") and not f.done.has("water") and run.quote(data,"water",1,0).goods=={"water":2,"parts":1},"disconnect reopens just the live household deficit")
	check(box.line_for(data,1,"parts").info.contains("车上") and box.line_for(data,1,"water").info.contains("便利店"),"offline airlift does not mask shared freight or point at a departed player")
	f.event="D4-04"
	check(box.targets(data).bread==0 and box.targets(data).water==0,"after the break-in do not send the household outdoors or after offline bottles")

func run():
	field_supplies()
	for count in [1,2,4,8]:
		var fixture_data=fixture("D4-02",count); var r=fixture_data.reserve; var s=r.state()
		check(r.guard().is_empty(),"D4-02 complete initial ration passes for "+str(count)+" fixture participants")
		r.c.model.data.five_day.world.preparation.backup_connected=false
		check(not r.guard().is_empty() and r.first_gap(r.c.model.data,1).contains("厨房"),"a disconnected spare power unit cannot pass for a wired one")
		r.c.model.data.five_day.world.preparation.backup_connected=true
		for item in ["bread","water"]:
			s.goods[item]-=1
			check(not r.guard().is_empty(),"D4-02 still refuses one missing initial "+item+" for "+str(count)+" participants")
			r.c.model.data.supplies[item]=1
			check(not r.guard().is_empty(),"D4-02 carried but unstored initial "+item+" remains insufficient")
			r.transfer(item,true)
			check(r.guard().is_empty() and r.total(r.c.model.data,item)==count*2,"real initial deposit conserves "+item+" and satisfies required initial stock")
	for event in ["D4-04","D5-04"]:
		var fixture_data=fixture(event); var r=fixture_data.reserve; var model=r.c.model; var f=model.data.five_day; var s=r.state()
		Nutrition.bind(model.data,1,("reserve-consumption-"+event).sha256_text())
		# Leave room for the whole +45 bottle, not just a top-up at the cap.
		Nutrition.tick(model.data,1000,r.c.game.players)
		check(is_equal_approx(Nutrition.state(model.data,1).hydration,50),event+" production elapsed nutrition creates real need without assigning earned hydration")
		check(r.guard().is_empty(),event+" initial late prerequisite fixture satisfies guard")
		model.data.supplies.bread=53; model.data.supplies.water=54
		check(r.guard().is_empty() and r.targets(model.data).bread==2 and r.targets(model.data).water==2,event+" surplus stays portable even if more than cabinet volume")
		model.data.supplies.bread=0; model.data.supplies.water=0
		for item in ["water","bread"]:
			var before=r.total(model.data,item); var profile_before=Nutrition.state(model.data,1).duplicate(true)
			r.transfer(item,false)
			check(r.total(model.data,item)==before and model.data.supplies[item]==1,event+" real withdrawal conserves "+item+" across carried and reserve quantities")
			check(not r.guard().is_empty(),event+" refuses unstored remaining "+item+" before consumption")
			f.done.cache=true; f.items.bathroom_stock=true; r.refresh()
			check(not f.done.has("cache") and not f.items.bathroom_stock,event+" unstored remaining "+item+" reopens cache via real refresh")
			var response=Nutrition.consume(model,1,item)
			check(response.begins_with("已使用") and model.data.supplies[item]==0 and r.total(model.data,item)==before-1,event+" actual Nutrition.consume spends exactly one "+item)
			var field="hydration" if item=="water" else "hunger"
			check(is_equal_approx(Nutrition.state(model.data,1)[field],minf(100,profile_before[field]+Nutrition.FOODS[item][field])),event+" consumption applies catalog benefit once")
			check(r.guard().is_empty(),event+" remaining stored ration below initial minimum passes after actual "+item+" consumption")
		# Exhaust remaining food/water through real production consumption.
		for item in ["water","bread"]:
			Nutrition.tick(model.data,300,r.c.game.players); var before=r.total(model.data,item)
			r.transfer(item,false); Nutrition.consume(model,1,item)
			check(before==1 and r.total(model.data,item)==0 and r.guard().is_empty(),event+" fully consumed "+item+" causes no permanent late cache lock")
		check(Nutrition.valid(model.data),event+" production nutrition result remains valid")
		check(Reserve.valid(s),event+" consumed reserve remains valid")
		check(State.FiveDay.valid(f),event+" late five-day fixture and physical-toolbox data remain valid")
		for key in Reserve.GEAR:
			s.gear[key]=false; check(not r.guard().is_empty(),event+" still refuses unstored essential "+key); s.gear[key]=true
			f.items[key]=false; check(not r.guard().is_empty(),event+" still refuses missing essential "+key); f.items[key]=true
		s.goods.parts=1; check(not r.guard().is_empty(),event+" still refuses missing required repair material"); s.goods.parts=2
		model.data.flags.radio_location="living"; check(not r.guard().is_empty(),event+" still refuses receiver absent from bathroom"); model.data.flags.radio_location="bathroom"
		s.radio_cell=false; check(not r.guard().is_empty(),event+" still refuses receiver without independent battery"); s.radio_cell=true
		if event=="D5-04":
			for key in Reserve.EVAC_GEAR:
				s.gear[key]=false; check(not r.guard().is_empty(),"D5-04 still refuses unstored "+key); s.gear[key]=true
				f.items[key]=false; check(not r.guard().is_empty(),"D5-04 still refuses absent "+key); f.items[key]=true
			f.world.well_tools.mode="taken"; check(not r.guard().is_empty(),"D5-04 stored gear flag cannot replace real toolbox stored state"); f.world.well_tools.mode="stored"
			model.data.supplies.flashlight=0; check(not r.guard().is_empty(),"D5-04 still requires carried flashlight"); model.data.supplies.flashlight=1
			f.branches.extra_bar=true; s.goods.parts=1
			check(r.guard().is_empty(),"D5-04 installed extra bar preserves documented one-part final-pin minimum")
			s.goods.parts=0; check(not r.guard().is_empty(),"D5-04 extra bar cannot waive final repair part"); s.goods.parts=2; f.branches.extra_bar=false
		check(r.guard().is_empty(),event+" restored prerequisite fixtures pass after missing-key guard probes")
	var night=fixture("D5-05")
	var box=night.reserve; var night_data=night.context.model.data
	var pocket=night_data.supplies.parts
	box.transfer("parts",false,2)
	check(box.state().goods.parts==1 and night_data.supplies.parts==pocket+1,"after lockdown a stack withdrawal leaves exactly one real pin")
	night_data.five_day.event="D5-06"
	box.transfer("parts",false)
	check(box.state().goods.parts==1 and night_data.supplies.parts==pocket+1,"a late request cannot take the last pin during the struggle")
	night_data.five_day.world.hatch_struggle={"pin_spent":true}
	box.transfer("parts",false)
	check(box.state().goods.parts==0 and night_data.supplies.parts==pocket+2,"surplus stock is free once the pin has seated")
	var legacy={"goods":{"bread":2,"water":2,"battery":3,"parts":6},"gear":{"medical_kit":true,"portable_power":true},"radio_cell":true}
	check(Reserve.valid(legacy) and Reserve.valid(JSON.parse_string(JSON.stringify(legacy))),"unchanged older reserve format remains valid in memory and JSON numeric round-trip")
	for bad in [-1,0.5,97]:
		var broken=legacy.duplicate(true); broken.goods.water=bad
		check(not Reserve.valid(broken),"reserve validation still rejects invalid water amount "+str(bad))
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty(): output="res://qa"
	DirAccess.make_dir_recursive_absolute(output)
	FileAccess.open(output.path_join("persistence-reserve-consumption.json"),FileAccess.WRITE).store_string(JSON.stringify({"scope":"pure RefCounted explicit D4/D5 prerequisite fixtures; real Reserve.guard/transfer/refresh, State.spend and Nutrition.tick/consume; no physical UI, player nodes, user saves or campaign playthrough","checks":checks,"failures":failures},"\t"))
	print("STORY_RESERVE_CONSUMPTION checks=",checks.size()," failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

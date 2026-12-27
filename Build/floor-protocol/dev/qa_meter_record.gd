extends SceneTree
## Fast headless contracts: projection, story gating, persistence and the
## paid-off first bolt. The porch walk/keys are tested in qa_carbon_copy.
const Story=preload("res://scripts/campaign/carbon_story.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Record=Story.Record
const Pages=Story.Pages
const Pressure=preload("res://scripts/campaign/five_day_refuge_pressure.gd")
const Echo=preload("res://scripts/campaign/refuge_echo.gd")
const Dial=preload("res://scripts/campaign/field_instrument.gd")
var checks=0
var failed=[]
var path="user://meter-copy-"+str(Time.get_ticks_usec())+".json"

func ok(value: bool,title: String):
	checks+=1
	if not value:
		print("CARBON FAIL ",title)
		failed.append(title)

func set_event(model,key: String):
	var f=model.data.five_day
	f.event=key; f.done={}; f.holds={}
	model.data.day=int(Pages.Rules.catalog()[key].day)
	f.history=Pages.Rules.catalog().keys().slice(0,Pages.Rules.catalog().keys().find(key))

func write(model,verb: String):
	var fact=Record.receipt(model.data,verb)
	model.fact(fact[0],fact[1],fact[2])

func story():
	var model=State.new(); model.begin(16)
	var view=model.data
	ok(Record.phase(view)=="blank" and not Record.accepts(view,"take",""),"no foreknowledge")
	var seed=0
	while seed<10000 and not Record.digits({"seed":seed}).begins_with("0"): seed+=1
	ok(seed<10000 and Record.digits({"seed":seed}).length()==4,"leading zero is a real drum")
	var n=Record.digits(view)
	set_event(model,"D1-02")
	ok(Record.page(view,Record.phase(view)).title=="门缝来信","the first sheet keeps the last sheet's secret")
	ok(Record.accepts(view,"take","") and not Record.accepts(view,"take",n),"exact request")
	write(model,"take")
	ok(Record.phase(view)=="read" and not Record.accepts(view,"take",""),"one notice")
	for bad in ["",n+"0",n.substr(1),n+" ",n+".",n+"\n","００００"]:
		ok(not Record.accepts(view,"copy",bad),"wrong reading "+bad)
	ok(Record.accepts(view,"copy",n),"matching four black drums")
	write(model,"copy")
	ok(Record.phase(view)=="wait" and not Record.accepts(view,"listen",""),"cannot force a second sheet on day one")
	ok(model.save_game(path),"real isolated save")
	var resumed=State.new()
	ok(resumed.load_game(path) and Record.phase(resumed.public_view())=="wait" and Record.digits(resumed.data)==n,"resume exact meter and both sheets")
	set_event(model,"D2-01")
	ok(Record.phase(view)=="wait" and Story.waiting_for_visitor(view.five_day),"courier owns the front door")
	view.five_day.done.receive=true
	ok(Record.accepts(view,"listen","") and not Story.waiting_for_visitor(view.five_day),"courier left")
	write(model,"heard")
	ok(Record.phase(view)=="carbon" and not Record.accepts(view,"strip",""),"no early material")
	set_event(model,"D3-01")
	for end in ["decline","close"]:
		view.five_day.done={end:true}
		ok(Record.accepts(view,"strip","") and Record.accepts(view,"seal",""),"both hospital decisions lead back: "+end)
	for verb in ["seal","strip"]:
		var branch=State.new()
		branch.data=view.duplicate(true)
		write(branch,verb)
		ok(not Record.accepts(branch.data,"strip","") and not Record.accepts(branch.data,"seal",""),"one piece only "+verb)
		set_event(branch,"D5-04")
		ok(Record.phase(branch.public_view())==("salvaged" if verb=="strip" else "sealed"),"the choice persists through the siege")
	set_event(model,"D4-03")
	ok(Record.phase(view)=="gone" and not Record.accepts(view,"strip",""),"after lockdown the slot is no longer a work station")
	var late=State.new(); late.begin(879)
	set_event(late,"D4-02")
	for verb in ["take","copy","listen"]:
		ok(Record.accepts(late.data,verb,Record.digits(late.data) if verb=="copy" else ""),"late catch-up "+verb)
		write(late,"heard" if verb=="listen" else verb)
	ok(Record.accepts(late.data,"seal",""),"late decision before sleep")

func pages():
	var model=State.new(); model.begin(1)
	var catalog=Pages.Rules.catalog()
	ok(Pages.START.keys()==catalog.keys() and Pages.END.keys()==catalog.keys(),"each authored event has two tenses")
	for key in catalog:
		set_event(model,key)
		var entries=Pages.pages(model.public_view())
		ok(entries.size()==model.data.five_day.history.size()+1 and entries.back().live and entries.back().id==key and entries.filter(func(r):return r.live).size()==1,"only reached leaves "+key)
		var live=entries.back()
		ok(live.heading!="" and live.body!="" and live.clock!="","live heading "+key)
		for group in catalog[key].groups:
			for choice in catalog[key].tasks.filter(func(t): return t.get("group","")==group):
				model.data.five_day.branches[group]=choice.id
				ok(Pages.pages(model.data).back().choice!="","written outcome "+key+"/"+choice.id)
	for text in ["把背包里的电线钳递给周师傅","打开弱电柜，给周师傅留出维修位置","等同伴一起回到街口，留意身后的动静"]:
		var words=Dial.wrap_action(text)
		ok(words.replace("\n","")==text and words.count("\n")==1 and words.get_slice("\n",1).length()>2,"no orphan: "+text)
	ok(Dial.wrap_action("Tab　检查住处的网络")=="检查住处的网络","one Tab caption")

func pressure():
	var door={"charge":30.,"strength":100.,"fraction":1.,"uses":1,"hit_at":0.,"breached":false}
	var shim=door.duplicate(); shim.washer=3
	var world={"alarm_seconds":0.,"doors":{"front":shim,"garage":door},"repelled":[],"viewed":[]}
	for j in 3:
		ok(is_equal_approx(Echo.interval(shim,false),Echo.interval(door,false)),"unchanged tempo on hit "+str(j+1))
		Pressure.absorb(shim); Pressure.absorb(door)
		ok(shim.charge==30. and shim.washer==2-j and Pressure.valid(world),"one sacrificial contact "+str(j+1))
	Pressure.absorb(shim)
	ok(shim.charge==28. and door.charge==24. and shim.strength==door.strength,"fourth strike hits the real bolt")
	for j in 14: Pressure.absorb(shim)
	ok(shim.charge==0. and shim.strength==100.,"three extra hits, no extra door health")
	Pressure.absorb(shim)
	ok(shim.strength==98.,"unbraced damage remains real")
	shim.charge=30.; shim.uses=2
	Pressure.absorb(shim)
	ok(shim.charge==28. and shim.washer==0,"repressing cannot regenerate copper")
	for bad in [-1,1.,1.5,4,"1",null]:
		shim.washer=bad
		ok(not Pressure.valid(world),"cannot restore invalid copper "+str(bad))
	shim.erase("washer")
	ok(Pressure.valid(world),"previous saves have no copper field")

func _init():
	story()
	pages()
	pressure()
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("METER_RECORD ",checks," checks ",failed.size()," failures")
	quit(0 if failed.is_empty() else 1)

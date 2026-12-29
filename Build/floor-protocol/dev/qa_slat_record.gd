extends SceneTree
## A narrow host/ledger fixture. The actual camera, controls and caller
## silhouettes are exercised separately by qa_north_faces.
const Look=preload("res://scripts/campaign/near_callers.gd")
const Siege=preload("res://scripts/campaign/five_day_siege.gd")
const Story=preload("res://scripts/campaign/carbon_story.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Pages=Story.Pages

class Walker extends Node3D:
	var moving=false
	var hopping=false
	var downed=false
	var hidden=false
	var traversing=false

class Room extends RefCounted:
	var ORIGIN=Vector3.ZERO
	var member_tokens={1:"glass",2:"desk"}
	var game
	var model
	var public
	var paused=false
	var failure=false
	var clear=true
	var players={}
	func clear_line(_a,_b): return clear

class Pavement extends RefCounted:
	const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
	var actors={}
	var tv
	var LEAD=5.
	var changes=0
	var watching=true
	func observing_street(_id): return watching
	func commit(): changes+=1

var checks=0
var failures=0
func check(condition: bool,what: String):
	checks+=1
	if not condition: failures+=1; push_error("FAIL "+what)

func _initialize(): run.call_deferred()

func returns():
	var host=Room.new(); host.game=host
	var street=Pavement.new(); street.tv=street
	var gap=Siege.new(); gap.c=host; gap._world=weakref(street)
	gap.view_origin=Vector3(0,1.82,0); gap.aperture=Vector3(0,1.82,.092)
	host.model=State.new()
	host.model.begin(13)
	host.public=host.model.data
	var f=host.model.data.five_day
	f.world={"actors":{}}
	f.event="D5-01"
	f.world.broadcast={"elapsed":150.}
	f.world.siege={"deployed":true,"observed":{"glass":1.98,"desk":2.}}
	var s=gap.state()
	var patient=Walker.new()
	root.add_child(patient)
	patient.position=Vector3(0,-.18,4.)
	var viewer=Walker.new()
	root.add_child(viewer)
	host.players[1]=viewer
	street.actors.siege_1=patient
	f.world.actors.siege_1={"phase":"siege_wait","skin":Look.Roles.SKINS[1],"home":[0,-.18,4.],"moving":false,"chasing":false}
	gap.request(1,"portrait/bell")
	check(not s.has("portraits") and gap.valid(s),"old format, insufficient sight")
	s.observed.glass=2.
	gap.request(1,"portrait/")
	gap.request(1,"portrait/bell/fake")
	gap.request(1,"portrait/vest")
	gap.request(2,"portrait/bell")
	check(not s.has("portraits"),"bad subject, missing person and stale peer")
	for pair in [[host,"paused"],[host,"failure"],[viewer,"hidden"],[viewer,"traversing"],[viewer,"downed"],[patient,"moving"],[patient,"hopping"]]:
		pair[0].set(pair[1],true)
		gap.request(1,"portrait/bell")
		check(not s.has("portraits"),"protect "+pair[1])
		pair[0].set(pair[1],false)
	host.clear=false; gap.request(1,"portrait/bell")
	host.clear=true; street.watching=false; gap.request(1,"portrait/bell")
	street.watching=true; patient.position.x=.15; gap.request(1,"portrait/bell")
	patient.position.x=0.; f.world.broadcast.elapsed=1.; gap.request(1,"portrait/bell")
	check(street.changes==0,"closed aperture, television, pursuer or before turn")
	f.world.broadcast.elapsed=138.
	gap.request(1,"portrait/bell"); gap.request(1,"portrait/bell")
	check(street.changes==1 and Look.mark(s,"glass")==2 and Look.mark(s,"desk")==0,"single writer and idempotent read")
	check(gap.valid(JSON.parse_string(JSON.stringify(s))),"replicated receipt survives JSON")
	for forged in [null,{"stranger":1},{"desk":1.5},{"glass":0},{"glass":8},{"glass":INF},{"glass":"7"}]:
		var bad=s.duplicate(true); bad.portraits=forged
		check(not gap.valid(bad),"reject forged mask "+str(forged))
	s.observed.glass=1.99
	check(not gap.valid(s),"portrait cannot precede the two seconds")
	host.players.clear(); street.actors.clear()
	patient.free(); viewer.free()
	street.tv=null; host.game=null

func photo(tag: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): return
	check(root.get_texture().get_image().save_webp(folder.path_join(tag+".webp"),false,.95)==OK,tag)

func notebook():
	var model=State.new(); model.begin(17)
	var data=model.data; var f=data.five_day
	f.event="D5-07"; data.day=6
	f.history=Pages.Rules.catalog().keys().slice(0,Pages.Rules.catalog().keys().find(f.event))
	var page=Story.Book.new()
	root.add_child(page)
	page.position=((root.get_visible_rect().size-page.EXTENT)*.5).round()
	var slip=Story.Record.page(data,Story.Record.phase(data))
	f.world={}
	f.world.siege={"deployed":true,"observed":{"local":2.},"portraits":{"local":1}}
	f.world.false_platform={"seen":{"another":3.}}
	check(not Pages.pages(data,"","another").back().has("portraits"),"guest did not inherit the drawing")
	for marks in [1,2,4,5,7]:
		f.world.siege.portraits.local=marks
		page.bind(Pages.pages(data,"","local"),[],slip,false,true,true)
		check(page.has_sketch() and page.sheet().portraits==marks and not page.sheet().again,"personal leaf "+str(marks))
		if marks==1: print("TABS ",page.buttons.sketch.get_rect(),page.buttons.slip.get_rect(),page.buttons.close.get_rect())
		check(not page.buttons.sketch.get_rect().intersects(page.buttons.slip.get_rect()) and not page.buttons.slip.get_rect().intersects(page.buttons.close.get_rect()),"slip, drawing and close")
		await photo("paper-"+str(marks))
	f.world.false_platform.seen.local=3.
	page.bind(Pages.pages(data,"","local"),[],slip,false,true,true)
	page.turn(page.pages.size()-7)
	check(page.sheet().id=="D5-01" and page.sheet().again and "白线" in page.accessibility_name,"station postscript after personal sighting")
	var rows=0
	for item in page.buttons:
		if not item.begins_with("index"): continue
		rows+=1
		check(page.buttons[item].get_rect().end.y<574,"index clear of folio "+item)
	check(rows==4,"the four daylight leaves end before the midnight broadcast")
	page.turn(f.history.find("D5-05"))
	check(page.sheet().day==6 and page.sheet().clock=="00:08" and page.buttons.keys().filter(func(key): return key.begins_with("index")).size()==3,"day six begins with the wire and continues with the struggle and treatment")
	page.turn(f.history.find("D5-01"))
	await photo("return")
	page.face_leaf(false)
	check(page.has_sketch() and not page.show_sketch,"water slip remains available")
	page.bind(Pages.pages(data,"","local"),[],slip,true,true,true)
	check(not page.has_sketch() and not page.buttons.has("sketch"),"door work keeps the meter page")
	# Same fourth-day binding: both keepsakes must remain readable along
	# with the original utility letter, and later the personal sketches.
	f.event="E-02"
	f.history=Pages.Rules.catalog().keys().slice(0,Pages.Rules.catalog().keys().find(f.event))
	data.evidence.east_winch={}
	data.evidence.ferry_return={"day":4}
	page.bind(Pages.pages(data,"","local"),[],slip,false,true,true)
	var branches=["fare","sketch","slip"]
	check(page.has_fare() and page.insert()=="fare" and page.leaves()==branches,"return and personal study in the same register")
	var previous=0.
	for label in branches+["close"]:
		var tab=page.buttons[label]
		check(tab.position.x>=previous and tab.get_rect().end.x<page.size.x,"non-overlapping "+label)
		previous=tab.get_rect().end.x
	page.turn_ticket()
	check("剪票的" in page.accessibility_name and page.reverse_ticket,"R reads the pencil note")
	page.choose_insert(page.next_leaf())
	check(page.show_sketch and not page.reverse_ticket and page.has_sketch(),"switch to the faces, not their backs")
	await photo("all-portraits")
	page.turn(f.history.find("D4-02"))
	check(page.has_ticket() and page.has_fare() and page.leaves()==branches,"east gate tag and west window ticket")
	await photo("all-tickets")
	page.choose_insert("sketch")
	page.turn_ticket()
	check("你的声音" in page.accessibility_name,"the guard's reverse remains available")
	await photo("all-guard")
	page.choose_insert("slip")
	check(not page.reversible() and page.next_leaf()=="fare","complete three-tab cycle")
	f.world.evacuation={"line":{"returned":true}}
	page.bind(Pages.pages(data,"","local"),[],slip,false,true,true)
	page.choose_insert("fare")
	check(not page.reversible() and "票根" in page.accessibility_name,"tear persists even on a previous page")
	await photo("torn")
	page.bind(Pages.pages(data,"","local"),[],slip,true,true,true)
	check(page.leaves()==["slip"],"actual door work still exposed with all three inserts")
	page.free()

func run():
	root.unfocusable=true
	returns()
	await notebook()
	print("SLAT_RECORD ",checks," checks ",failures," failures")
	quit(1 if failures>0 else 0)

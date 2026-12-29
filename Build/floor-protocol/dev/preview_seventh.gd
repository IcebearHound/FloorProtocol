extends Node
## Play the actual stair encounter without touching an existing household.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Rite=preload("res://scripts/campaign/seventh_rite.gd")
var host
var choices: Label
var elapsed=0.

func _ready():
	var profile=OS.get_environment("APPDATA").replace("\\","/").simplify_path()
	var isolated=profile.contains("/FloorProtocol-prepare-user-") and OS.get_user_data_dir().simplify_path().begins_with(profile+"/")
	if not isolated or OS.get_environment("FLOOR_PROTOCOL_SEVENTH_PREVIEW") not in ["2","3","4"]:
		push_error("Start with Tools/game/Start-SeventhPreview.ps1 in a temporary profile.")
		get_tree().quit(2); return
	get_parent().completed.connect(enter)

func enter(game):
	reparent(game)
	host=game
	var c=game.campaign
	game.campaign_loading.select_save_path("user://seventh-preview.json")
	await game.campaign_loading.begin(false)
	if not c.active or game.phase!="playing":
		push_error("Could not enter the residential campaign")
		get_tree().quit(2); return
	var night=int(OS.get_environment("FLOOR_PROTOCOL_SEVENTH_PREVIEW"))
	var testing="--preview-check" in OS.get_cmdline_user_args()
	choices=c.label("再进一扇门     2  喜门     3  白门     4  戏门         Esc  退出试玩",20)
	var bar=StyleBoxFlat.new()
	bar.bg_color=Color("150f10ea"); bar.border_color=Color("bb905d")
	bar.border_width_top=1
	choices.add_theme_stylebox_override("normal",bar)
	choices.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	choices.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	choices.theme=game.hud.theme
	c.ui.add_child(choices)
	choices.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	choices.offset_top=-70.; choices.offset_bottom=0.
	start(night)
	if not testing: return
	for i_night in 3:
		var which=2+(night-2+i_night)%3
		if which!=night:
			choose()
			var ev=InputEventKey.new(); ev.pressed=true; ev.keycode=KEY_0+which
			get_viewport().push_input(ev,true)
		for i in 45: await get_tree().physics_frame
		var p=game.local_player
		if which==2 and p.inventory.amount("flashlight",p)<1:
			push_error("The wedding preview needs the second night's flashlight")
			get_tree().quit(2); return
		if c.five_day.seventh.night!=which or c.targets[Rite.DOOR].collision_layer!=4 or not p.grounded or c.failure or c.paused or game.ui_block or choices.visible:
			push_error("Night %d failed to reach the stairs: %s"%[which,[c.five_day.seventh.night,p.grounded,c.failure,c.paused,c.public.five_day.done]])
			get_tree().quit(2); return
		print("SEVENTH_PREVIEW_OK night=",which," feet=",p.position-c.ORIGIN)
	game.request_quit()

func start(night: int):
	choices.hide(); elapsed=0.
	host.ui_block=false
	stage(host.campaign,night)
	get_window().title="本层须知 · 第%d晚 · %s（临时体验）"%[night,Rite.NAMES[night]]

func _process(dt: float):
	if not is_instance_valid(choices) or choices.visible or host.phase!="playing" or host.ui_block: return
	var c=host.campaign
	if c.active and not c.paused and c.public.five_day.done.has("seventh"):
		elapsed+=dt
		if elapsed>1.85: choose()

func choose():
	host.campaign.paused=true; host.ui_block=true
	choices.show()

func _input(event):
	if not is_instance_valid(choices) or not choices.visible: return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var code=event.keycode
	if code in [KEY_2,KEY_3,KEY_4] or code in [KEY_KP_2,KEY_KP_3,KEY_KP_4]:
		get_viewport().set_input_as_handled()
		start(code-KEY_KP_0 if code>=KEY_KP_0 else code-KEY_0)
	elif code==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		host.request_quit()

static func stage(c,which: int):
	var w=c.five_day
	Rules.enter(c.model,Rite.NIGHTS.find_key(which))
	var f=c.model.data.five_day
	if which==4:
		w.preparation.initialize("D4-02")
		w.intrusion.initialize("D4-03")
		f.world.intrusion.phase="left"; f.world.intrusion.wake_ready=true
		f.world.intrusion.nightmare_until=0.
		c.model.data.sleep_scene={}
		f.world.preparation.backup_connected=true
		var stock=w.preparation.reserve.state()
		stock.goods={"bread":2,"water":2,"parts":2}
		for gear in w.preparation.reserve.GEAR:
			f.items[gear]=true; stock.gear[gear]=true
		c.model.data.flags.radio_location="bathroom"; stock.radio_cell=true
		f.items.bathroom_stock=true
	f.world.actors.clear()
	w.initialize_event()
	for task in Rules.current(c.model.data).tasks:
		if task.id=="seventh": break
		if task.required: f.done[task.id]=true
	if which==2: f.world.alley.escaped=true
	if which==3:
		var state=f.world.night
		for flag in ["broken","started","fallen","wrapped","disposed","shutter_fixed","glass_fixed","bolt_fixed"]: state[flag]=true
		state.sound=3; state.scene=4.; state.age=180.
		f.doors.back.damage="temporary_board"
	var p=c.game.local_player; var home=w.seventh.house
	var foot=home.to_global(Vector3(1.68,.486,.15))
	var pos=c.residential_space.restore_position(c,foot,w.seventh.landing())
	preload("res://scripts/player_motion_guard.gd").place(p,pos,PI*.5)
	p.pitch=.257; p.face_yaw(p.yaw)
	c.close_panel(); c.actions.finish(true); c.paused=false
	c.remember_member(p.peer_id,false); c.model._checkpoint(); w.commit()
	w.update_visuals(0.)

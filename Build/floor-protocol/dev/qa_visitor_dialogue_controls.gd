extends SceneTree
## Production choice/caption ownership at each D1 visitor verification gate.
const Actions=preload("res://scripts/campaign/scene_actions.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
const Interaction=preload("res://scripts/campaign/five_day_interaction.gd")
class StoryFixture extends RefCounted:
	var public={}
	var actions
	func enabled(): return true
	func conversation(_key): return true
	func dialogue_options(key):
		for task in Rules.tasks(public):
			if task.station!=key or Interaction.OBSERVE.has(str(public.five_day.event)+"/"+str(task.id)): continue
			actions.add(task.title,"five_act",str(public.five_day.event)+"/"+str(task.id),task.station)
class PointerFixture extends RefCounted:
	var focused=true
	var resumed=false
	func resume_from_ui(): resumed=true
class PlayerFixture extends Node3D:
	var camera: Camera3D
class SoundFixture extends RefCounted:
	func ui(_key): pass
class GameFixture extends Node:
	signal captions_changed
	var subtitle_size=2
	var dark_subtitles=true
	var ui_block=true
	var pointer=PointerFixture.new()
	var local_player
	var sound=SoundFixture.new()
var checks=0
var failures=0
func check(ok: bool,title: String):
	checks+=1; print("PASS " if ok else "FAIL ",title)
	if not ok: failures+=1
func _initialize(): call_deferred("run")
func frames():
	for i in 8: await process_frame
func run():
	root.size=Vector2i(1440,900)
	var screen=Control.new(); screen.size=Vector2(1440,900); root.add_child(screen)
	screen.theme=load("res://assets/ui/adwitr/theme.tres")
	var box=preload("res://scripts/dialogue/ev_textbox.gd").new(); box.voiced=false; box.silent=true; box.field_subtitles=true
	box.position=Vector2(200,575); box.size=Vector2(1040,0); box.bottom_limit=865; screen.add_child(box); box.enable_choices()
	var actions=Actions.new(); var story=StoryFixture.new(); var game=GameFixture.new(); root.add_child(game)
	box.listen_to(game)
	var player=PlayerFixture.new(); game.add_child(player); player.camera=Camera3D.new(); player.add_child(player.camera); game.local_player=player
	var view={"stage":"home","day":1,"revision":1,"clock":480,"flags":{},"evidence":{},"five_day":{"version":2,"event":"D1-01","failed":false,"branches":{},"done":{"wifi_check":true,"data_pack":true,"repair_sms":true}}}
	story.public=view; story.actions=actions
	view.five_day.done.notice=true # The released catalog uses the original notice prerequisite.
	actions.c={"Layout":Layout,"State":{"FiveDay":Rules},"public":view,"targets":{},"five_day":story,"game":game,"life_view":{"sleeping":false}}
	actions.textbox=box; actions.speaker=box.speaker; actions.talking="visitor"; box.choices.confirmed.connect(actions.submit_choice)
	var opening=preload("res://scripts/campaign/five_day_story_feedback.gd").SPOKEN["D1-01/ask"][0]
	box.present(opening[0],opening[1],"ask",false)
	actions.refresh_choices(); await frames()
	check(box.visible and box.choices.visible and box.choices.rows.size()==2,"first inquiry coexists with caption and explicit exit")
	var caption=box.get_global_rect(); var choices=box.choices.get_global_rect()
	check(choices.position.x>=caption.end.x+20 and is_equal_approx(choices.end.y,865),"choices occupy separate bottom-right column")
	check(box.reply_height>0 and box.letter_size==35 and box.dark_backing and box.body.get_line_count()==2 and box.body.get_content_height()<=box.body.size.y+2,"large high-contrast dialogue fits its own side of the reply strip")
	var spoken=box.source_text
	game.subtitle_size=0; game.dark_subtitles=false; game.captions_changed.emit(); await frames()
	check(box.letter_size==25 and box.row_break==-1 and box.body.get_parsed_text()==spoken,"widening restores the printed line, not a changed transcript")
	view.five_day.done.ask=true; view.revision+=1; actions.transcript_until=Time.get_ticks_msec()-1
	actions.refresh_choices(); await frames()
	check(box.visible and box.source_text==opening[1] and box.choices.rows.size()==1,"automatic work-order observation keeps expired caption and exit")
	check(box.facts.text.contains("维修单"),"work-order waiting explains actual observation")
	view.five_day.done.slip=true; view.revision+=1; actions.refresh_choices()
	check(box.visible and box.choices.rows[0].id=="__end" and box.facts.text.contains("回拨物业"),"phone callback gate has visible return and guidance")
	view.five_day.done.callback=true; view.revision+=1; actions.refresh_choices()
	check(box.facts.text.contains("按 E 开门") and box.choices.rows[0].id=="__end","admission gate returns to physical door controls")
	# Keyboard and mouse share the same actual confirmed signal, including exit.
	var press=InputEventKey.new(); press.physical_keycode=KEY_ENTER; press.pressed=true
	box.choices.input(press); await frames()
	check(actions.talking.is_empty() and not game.ui_block and game.pointer.resumed and not box.visible,"Enter exits camera/input ownership without requiring another task")
	check(is_equal_approx(box.position.x,200) and is_equal_approx(box.size.x,1040),"passive captions recover full-width layout")
	actions.talking="visitor"; game.ui_block=true; game.pointer.resumed=false; actions.refresh_choices(); await frames()
	var click=InputEventMouseButton.new(); click.button_index=MOUSE_BUTTON_LEFT; click.pressed=true
	click.position=box.choices.buttons[0].get_global_rect().get_center(); box.choices.input(click); await frames()
	check(actions.talking.is_empty() and not game.ui_block,"mouse click on bottom-right exit also releases conversation")
	if not InputMap.has_action("fullscreen"): InputMap.add_action("fullscreen")
	if not InputMap.has_action("jump"): InputMap.add_action("jump")
	actions.talking="visitor"; game.ui_block=true; actions.refresh_choices(); await frames()
	press.physical_keycode=KEY_ESCAPE; actions.input(press); await frames()
	check(actions.talking.is_empty() and not game.ui_block,"Esc leaves the callback gate without an invisible modal")
	box.present("周师傅","维修单号码，请按原登记号码核对预约。".repeat(8),"long",false); box.show()
	var rows=[]
	for i in 12: rows.append({"id":str(i),"text":"较长的交谈选项，用于检查滚动列表中的末项仍可选择。"})
	box.choices.set_options(rows); await frames(); box.choices.move_selection(-1); await frames()
	check(box.choices.selected==11 and box.choices.scroll.scroll_vertical>0,"keyboard reaches last response in long list")
	check(not box.get_global_rect().intersects(box.choices.get_global_rect()) and box.get_global_rect().position.y>=0,"long dialogue and scrollable replies do not overlap or leave screen")
	# Close a scrolling exchange into a walking subtitle, then a short one.
	box.choices.set_options([]); box.choices.context_active=false
	box.details("","退格  跳过")
	var prompt=Label.new(); prompt.size=Vector2(720,90); screen.add_child(prompt)
	var chips=preload("res://scripts/campaign/context_icons.gd").new(); chips.source=prompt; chips.caption=box; screen.add_child(chips)
	prompt.text="[ E ] 开关门  [ 左键 ] 看猫眼"
	box.present("08:20  ·  寝室门外","我是陈医生。把门开一点，我只看一眼。".repeat(4),"wake",true)
	await frames()
	var long_height=box.size.y
	check(box.body.horizontal_alignment==HORIZONTAL_ALIGNMENT_CENTER and box.reply_height==0 and box.position.x==200 and box.size.x==1040,"passive caption recovers the centre lane after a long exchange")
	check(box.get_rect().end.y<748 and not box.get_rect().intersects(chips.get_rect()),"field subtitles leave the notification and real door controls clear")
	box.complete(); await frames()
	check(absf(long_height-box.size.y)<1 and box.body.get_visible_line_count()==box.body.get_line_count(),"revealing the full line preserves the anchored height and all characters")
	box.present("真实快递员","是我。","real",false); await frames()
	check(box.speaker.text=="快递员" and box.size.y<long_height and box.size.y<116 and box.band_width<420,"short lines shrink to the voice and never reveal a hidden identity")
	actions.talking="visitor"; actions.refresh_choices(); await frames()
	check(box.body.horizontal_alignment==HORIZONTAL_ALIGNMENT_LEFT and not box.get_rect().intersects(box.choices.get_rect()),"a second conversation recovers the split view")
	story.actions=null; actions.c=null; game.queue_free(); screen.queue_free(); await frames()
	print("VISITOR_DIALOGUE_CONTROLS ",checks," checks ",failures," failures")
	quit(0 if failures==0 else 1)

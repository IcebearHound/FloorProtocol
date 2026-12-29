extends SceneTree
## Exercise the production task panel without starting a campaign or loading a save.
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
const Brief=preload("res://scripts/campaign/field_brief.gd")
const Lost=preload("res://scripts/campaign/lost_steps.gd")
var c=Chapter.new()
var checks=0
var failures=0

class Witness extends Node3D:
	var name_tag="甲乙丙丁戊己"
	var peer_id=1

func _initialize(): call_deferred("run")

func fits(label: Label,text: String,source: String):
	if text.is_empty(): return
	label.text=text
	checks+=1
	# An extra auto-wrap next to an authored break can strand a single
	# character. Measure shaped text, including punctuation and Latin IDs.
	if label.get_line_count()>text.count("\n")+1:
		failures+=1
		print("WRAP ",source," ",label.size.x," px: ",text.replace("\n"," / "))

func brief(pair: Array,source: String):
	fits(c.field_heading,pair[0],source)
	fits(c.field_reason,pair[1],source)

func run():
	var screen=Control.new()
	root.add_child(screen)
	c.build_objective_hud(screen)
	c.title.custom_minimum_size.x=100.
	c.title.text="DAY 02    19:00"
	c.objective.add_theme_font_size_override("font_size",21)
	await process_frame; await process_frame
	var catalog=Brief.Rules.catalog()
	for event in catalog:
		var f={"event":event,"done":{}}
		brief(Brief.story(f),event)
		for task in catalog[event].tasks:
			var step=event+"/"+task.id
			f.done={task.id:true}
			brief(Brief.story(f),step)
			fits(c.objective,c.instrument.action_line(Brief.Rules.ACTION_WORDS.get(step,task.title)),step)
	brief(Brief.story({"event":"D2-01","branches":{"courier":"decline"},"done":{}}),"courier")
	brief(Brief.story({"event":"D4-02","local_order":{"status":"reserved","loaves_reserved":1},"done":{"route":true}},"pickup"),"bread")
	brief(Brief.story({"event":"E-02","done":{"medical":true,"train":true}}),"boarding")
	var lost=Lost.new()
	var player=Witness.new()
	screen.add_child(player)
	lost.traveller=Witness.new()
	screen.add_child(lost.traveller)
	lost.row={"out":-1.,"kind":0,"helper":0,"light":0.}
	for helper in [0,1]:
		lost.row.helper=helper
		lost.row.light=.8
		brief(lost.guide({"game":{"local_player":player}}),"teammate")
	c.title.custom_minimum_size.x=0.
	c.title.text="SAFE-07"
	await process_frame; await process_frame
	var morning={"stage":"morning","evidence":{"medic":true}}
	for key in ["","meal","morning_log","alarm"]:
		brief(Chapter.SafeGuide.brief(morning,key),"morning/"+key)
	screen.free()
	c.free()
	print("FIELD_COPY ",checks," checks; failures=",failures)
	quit(1 if failures else 0)

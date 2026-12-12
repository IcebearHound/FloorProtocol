extends RefCounted
## Standalone walkthrough adapter. Exercises the campaign lift controller without
## starting a campaign, networking, or loading/writing any player save.
const Controller=preload("res://scripts/campaign/elevator.gd")
const Reach=preload("res://scripts/interaction_reach.gd")
const ORIGIN=Vector3.ZERO
class PreviewModel extends RefCounted:
	var data={"stage":"home"}
	func public_view(): return data.duplicate(true)
class PreviewSound extends RefCounted:
	func spatial(_key,_at,_volume): pass
var model=PreviewModel.new()
var public={"stage":"home"}
var game: Dictionary
var map: Node3D
var map_kind="home"
var active=true
var paused=false
var failure=false
var targets={}
var controller=Controller.new()
var reply=""
func setup(world: Node3D,player: CharacterBody3D):
	map=world; game={"authority":true,"players":{1:player},"sound":PreviewSound.new()}
	for n in map.find_children("*","Area3D",true,false):
		var key=str(n.get_meta("campaign_target",""))
		if key.begins_with("lift_"): targets[key]=n
	controller.c=self; controller.prepare(); public=model.public_view(); controller.tick(0)
func sync_state(): pass
func send_message(_id: int,text: String): reply=text
func dispose():
	controller.c=null; targets.clear(); game.clear(); map=null

extends SceneTree
## Observation must remain accurate; an idle crowd must not cast unused sight rays.
class Crowd extends "res://scripts/campaign/five_day_siege.gd":
	var visibility_queries=0
	var visible_people=3
	var deployments=0
	func visible_count() -> int: visibility_queries+=1; return visible_people
	func deploy(): deployments+=1; state().deployed=true
class Context extends RefCounted:
	var game
	var model
	var map_kind="home"
	var map: Node3D
	var ORIGIN=Vector3.ZERO
	var member_tokens={1:"test-member"}
class Model extends RefCounted:
	var data={"total_time":10.0,"five_day":{"world":{"siege":{"deployed":true,"observed":{}}}}}
class Game extends RefCounted:
	var players={}
class World extends RefCounted:
	var tv
class Film extends RefCounted:
	var cinema=false
	func state(): return {"elapsed":10} if cinema else {}
	func observing_street(_id): return cinema
class Player extends Node3D:
	var downed=false
	var hidden=false
	var traversing=false
var failures=[]
func check(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures.append(label)
func _initialize(): call_deferred("run")
func run():
	var c=Context.new(); c.game=Game.new(); c.model=Model.new(); c.map=Node3D.new(); root.add_child(c.map)
	var p=Player.new(); root.add_child(p); p.position=Vector3(-8.75,.57,-17.6); c.game.players[1]=p
	var world=World.new(); world.tv=Film.new()
	var crowd=Crowd.new(); crowd.c=c; crowd._world=weakref(world)
	var state=c.model.data.five_day.world.siege
	crowd.tick(.1)
	check(crowd.visibility_queries==0,"idle crowd does not query sight without an observer")
	crowd.sessions[1]={"token":"test-member","at":10.0}; crowd.tick(.5)
	check(crowd.visibility_queries==1 and state.observed.get("test-member",0)==.5,"live peephole observer still queries and earns actual observation time")
	state.observed["test-member"]=2.0; crowd.tick(.5)
	check(crowd.visibility_queries==1 and state.observed["test-member"]==2.0,"completed observation remains capped without repeated sight queries")
	state.observed.clear(); crowd.sessions[1].at=8.0; crowd.tick(.5)
	check(crowd.visibility_queries==1 and state.observed.is_empty(),"expired observation cannot earn progress or trigger sight queries")
	crowd.sessions[1]={"token":"previous-identity","at":10.0}; crowd.tick(.5)
	check(crowd.visibility_queries==1 and state.observed.is_empty(),"replaced peer identity cannot observe")
	crowd.sessions.clear(); world.tv.cinema=true; crowd.tick(.5)
	check(crowd.visibility_queries==2 and state.observed.get("test-member",0)==.5,"real cinematic observer retains the same visibility and timing checks")
	p.hidden=true; crowd.tick(.5)
	check(crowd.visibility_queries==2 and state.observed["test-member"]==.5,"hidden player cannot accumulate cinematic observation")
	p.hidden=false; crowd.visible_people=2; crowd.tick(.5)
	check(crowd.visibility_queries==3 and state.observed["test-member"]==.5,"fewer than three visible people still prevents observation progress")
	state.deployed=false; crowd.tick(.5)
	check(crowd.deployments==1,"initial physical crowd deployment still runs")
	p.free(); c.map.free(); crowd.c=null
	print("SIEGE_OBSERVATION_WORK failures=",failures.size()); quit(0 if failures.is_empty() else 1)

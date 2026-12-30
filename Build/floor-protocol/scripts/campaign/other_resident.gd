extends RefCounted
## The extra passenger appears in the actual space being visited. Own
## exactly one encounter; remove it on route changes, retries and teardown.
const STOPS={
	"D1-02":preload("res://scripts/campaign/parcel_tenant.gd"),
	"D1-03":preload("res://scripts/campaign/night_post_receipt.gd"),
	"D1-04":preload("res://scripts/campaign/wrong_extension.gd"),
	"D1-05":preload("res://scripts/campaign/wrong_extension.gd"),
	"D2-01":preload("res://scripts/campaign/second_exposure.gd"),
	"D2-03":preload("res://scripts/campaign/forecourt_tide.gd"),
	"D3-01":preload("res://scripts/campaign/collar_guest.gd"),
	"D3-03":preload("res://scripts/campaign/last_slice.gd"),
	"D3-05":preload("res://scripts/campaign/glass_stitches.gd"),
	"D4-01":preload("res://scripts/campaign/visitor_carbon.gd"),
	"D4-02":preload("res://scripts/campaign/cell_hatchling.gd"),
	"D4-04":preload("res://scripts/campaign/upper_berth.gd"),
	"D5-02":preload("res://scripts/campaign/living_plan.gd"),
	"D5-03":preload("res://scripts/campaign/weight_of_one.gd"),
	"D5-04":preload("res://scripts/campaign/spare_raincoat.gd"),
	"D5-05":preload("res://scripts/campaign/radio_larvae.gd"),
	"E-01":preload("res://scripts/campaign/drowned_commute.gd"),
	"E-02":preload("res://scripts/campaign/return_freight.gd"),
}
var current=""
var stage

func reset():
	if is_instance_valid(stage):
		stage.retire()
		stage.hide()
		stage.queue_free()
	stage=null
	current=""

func select(w,f) -> bool:
	var key=str(f.event)
	if f.get("failed",false) or not STOPS.has(key) or not STOPS[key].active(f): key=""
	if current==key and (key=="" or is_instance_valid(stage)): return key!=""
	reset()
	if key=="" or not is_instance_valid(w.root): return false
	current=key
	stage=STOPS[key].new()
	stage.name="ExtraPassenger"
	stage.hide()
	w.root.add_child(stage)
	return true

func tick(w,dt: float):
	if select(w,w.c.model.data.five_day): stage.tick(w,minf(dt,.1))

func snapshot() -> Dictionary:
	if not is_instance_valid(stage) or stage.shared.is_empty(): return {}
	return {"event":current,"view":stage.shared}

func view(c) -> Dictionary:
	if c.game.authority: return stage.shared
	var frame=c.public.get("inbreath",{}).get("guest",{})
	return frame.view if frame.get("event","")==current else {}

func guide(c) -> Array:
	if not is_instance_valid(stage) or current!=c.public.five_day.event: return []
	var state=view(c)
	if state.is_empty() or not is_instance_valid(c.game.local_player): return []
	return stage.guide(c,state)

func present(w,dt: float):
	var c=w.c
	if not select(w,c.public.five_day): return
	stage.present(w,view(c),clampf(dt,0.,.1))

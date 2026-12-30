extends RefCounted
## One visible held item, shared by first-person equipment and the body rig.
const LOWER_TIME=.18
const RAISE_TIME=.22
var current="flashlight"
var target="flashlight"
var lowered=0.0
var phase="ready"
func desired(p) -> String:
	if p.downed or p.hidden or p.captured or p.death_until>p.game.state.get("elapsed",0) or p.inventory.bag_open: return "none"
	if p.revive_target!=0: return "defibrillator" if p.revive_echo==-1 else "revival"
	if p.hold_key.begins_with("oct_") or p.hold_key=="stub_palm": return "none"
	if p.hold_key.begins_with("haul_") or p.hold_key.begins_with("cord_") or p.hold_key.begins_with("bleed_") or p.hold_key.begins_with("proof_") or p.hold_key in ["campaign_manifest","facility_inlet","facility_outlet","relay_pump","stub_withdraw","stub_sign","stub_retire","return_stub"]: return "none"
	# Free the line of sight without unequipping the handset. The real
	# inventory selection and the shared flashlight state stay untouched.
	if p.local and not p.monitor and p.inventory.equipped=="phone" and p.game.state.has("double_entry") and p.game.state.power_done and p.game.state.reception_done:
		var gate=preload("res://scripts/campaign/double_entry.gd").STATION
		if p.game.within_reach(p.position,gate) and p.aim_target()==gate: return "none"
	var chapter=p.game.campaign
	if p.inventory.equipped=="fixed_alarm" and is_instance_valid(chapter) and chapter.active:
		var f=chapter.public.get("five_day",{})
		if f.get("event")=="D4-02" and f.get("holds",{}).get("alarm",{}).get("actor",0)==p.peer_id and f.world.preparation.get("alarm_on",false): return "none"
	if p.local and is_instance_valid(chapter) and chapter.active and chapter.five_day.hold_event=="D4-02" and not chapter.five_day.preparation.boarding.local_work(p).is_empty(): return "none"
	if is_instance_valid(chapter) and chapter.active and chapter.public.get("stage","")=="intake" and chapter.safe07.hands_busy(p.peer_id): return "none"
	if is_instance_valid(chapter) and chapter.active and p.inventory.equipped=="window_boards" and preload("res://scripts/campaign/five_day_emergency_boards.gd").carrying(chapter.public,p.peer_id): return "window_boards"
	if p.carrying_cargo() and ((not is_instance_valid(chapter) or not chapter.active) and p.inventory.equipped=="case" or is_instance_valid(chapter) and chapter.active and p.inventory.equipped in ["parcel","water_cargo","contaminated_parcel","evac_toolbox"]): return "cargo"
	var c=p.game.campaign
	if is_instance_valid(c) and c.active and p.inventory.equipped=="well_bypass" and preload("res://scripts/campaign/five_day_well_repair.gd").carrying(c.public,p.peer_id): return "well_bypass"
	if is_instance_valid(c) and c.enabled and p.inventory.equipped=="powerbank" and p.inventory.amount("powerbank",p)>0:
		return "powerbank"
	if is_instance_valid(c) and c.active:
		var f=c.public.get("five_day",{})
		if f.get("event","")=="D5-07":
			var token=preload("res://scripts/campaign/five_day_care_identity.gd").token(c,p.peer_id)
			for row in f.get("world",{}).get("medical_care",{}).get("supplies",{}).values():
				if row.get("mode","")=="held" and row.get("holder","")==token and p.inventory.equipped in ["care_kit","care_dressing","care_water","dirty_canvas"]: return "none"
		if c.nutrition_view.effects.has(p.peer_id): return "nutrition"
		return "terminal" if p.monitor else (p.inventory.equipped if p.inventory.available(p.inventory.equipped,p) else "none")
	if p.badge: return "badge"
	if p.inventory.busy(p):
		if p.inventory.action=="scan": return "detector"
		if p.inventory.action in ["battery","aid","lure","tool"]: return p.inventory.action
	return "terminal" if p.monitor else (p.inventory.equipped if p.inventory.available(p.inventory.equipped,p) else "none")
func update(p,delta: float):
	var next=desired(p)
	if next!=target:
		target=next; phase="raising" if current==target else "lowering"
	if phase=="lowering":
		lowered=minf(1,lowered+delta/LOWER_TIME)
		if lowered>=1: current=target; phase="raising"
	elif phase=="raising":
		lowered=maxf(0,lowered-delta/RAISE_TIME)
		if lowered<=0: phase="ready"
# A released projectile must not also spend the next 180 ms in the hand.
func release(key: String):
	if current!=key: return
	current="none"; target="none"; lowered=1.; phase="ready"

func shows(key: String) -> bool: return current==key and lowered<.999
func beam_allowed() -> bool: return target=="flashlight" and shows("flashlight") and lowered<.15

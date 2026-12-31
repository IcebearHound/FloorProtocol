extends Control
## A ring of coarse bearings, not a tracker. Events have a direction only at
## playback; looking around turns the ring, but a source cannot drag it along.
enum { TREAD, IMPACT, VOICE, BELL }
const STEP=TAU/8.
const FADE=.93
const INK=Color("0d1015")
const PAPER=Color("ffecd0")
const GLOW=Color("ffbb76")
const RADIUS=205.
const MARK_SIZE=23.
const ICONS=["脚步","撞击","异响","铃声"]
var game: Node
var marks=[]
var preview=-1

static func kind(cue: String) -> int:
	# Only spatial playback calls this. A stamp in the phone or on the
	# ticket in your hand must never point to a person out in the world.
	if cue.begins_with("other_"):
		if cue in ["other_trail","other_rescue","other_patter","other_wire"]: return TREAD
		if cue in ["other_extension","other_wake"]: return BELL
		if cue in ["other_inside","other_jamb","other_fall","other_shutter","other_thread","other_bed","other_stamp","other_molt","other_ratchet","other_station","other_latch"]: return IMPACT
		return VOICE
	if cue in ["lung_shutter","lung_teeth","lung_parcel","lung_joists","lung_chest","lung_filament"]: return IMPACT
	if cue.begins_with("lung_") or cue=="safe07_radio": return VOICE
	if cue in ["rattle","safe07_trip","safe07_close"]: return IMPACT
	if cue=="safe07_horn": return BELL
	if cue=="step" or cue.begins_with("step_"): return TREAD
	if cue in ["door","door_knock","door_pound","spindle_stop","spindle_return","locker_tap","rain_tap","locker_rattle","lift_seal","five_glass","attack_hit"]: return IMPACT
	if cue in ["dry_cup","bed_drip","attack_breath","attack_grab","five_reverse_breath","stray_tick"] or cue.begins_with("alien_") or cue.begins_with("porter_") or cue.begins_with("enemy_"): return VOICE
	if cue in ["bell","bed_ring","b3_tap","b3_burr","lift_chime","metro_chime","scanner","supper_answer","supper_ping"]: return BELL
	return -1

func mount(g: Node,layer: CanvasLayer):
	name="NearbySounds"; game=g
	mouse_filter=MOUSE_FILTER_IGNORE
	layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	set_process(false)

func listening() -> bool:
	return (game.noise_cues and game.phase=="playing" and not game.ui_block
		and is_instance_valid(game.local_player) and is_visible_in_tree()
		and is_instance_valid(game.local_player.camera)
		and game.local_player.camera.current)

func sector(dir: Vector2) -> int:
	var right: Vector3=game.local_player.camera.global_basis.x
	var side=Vector2(right.x,right.z).normalized()
	var relative=Vector2(side.dot(dir),side.cross(dir))
	return posmod(roundi(relative.angle()/STEP),8)

func sounded(glyph: int,at: Vector3,gain: float):
	if not listening(): return
	var delta: Vector3=at-preload("res://scripts/player_hearing.gd").position_for(game.local_player)
	var dir=Vector2(delta.x,delta.z)
	if dir.length_squared()<.12: return
	var distance=delta.length()
	if distance>=22.: return
	# Before the user's volume faders: this remains useful when playing muted.
	var strength=gain+linear_to_db(minf(1.,3./distance)*maxf(0.,1.-distance/22.))
	if strength< -46.: return
	var slot=sector(dir)
	for item in marks:
		if sector(item.dir)!=slot: continue
		if item.life>.69 and item.strength>strength+5.: return
		marks.erase(item)
		break
	if marks.size()>=4: marks.pop_front()
	marks.append({"dir":dir.normalized(),"icon":glyph,"life":FADE,"strength":strength})
	set_process(true)
	queue_redraw()

func _ready():
	if preview>=0: set_process(false)

func _process(delta):
	if not listening(): marks.clear()
	for i in range(marks.size()-1,-1,-1):
		marks[i].life-=delta
		if marks[i].life<=0.: marks.remove_at(i)
	if marks.is_empty(): set_process(false)
	queue_redraw()

func _draw():
	if preview>=0:
		symbol(preview,size*.5,.87,PAPER)
		return
	if marks.is_empty(): return
	var center=size*.5
	for item in marks:
		var bearing=sector(item.dir)*STEP
		var direction=Vector2.from_angle(bearing)
		var intensity=smoothstep(-43.,-17.,item.strength)
		var opacity=smoothstep(0.,.53,item.life)
		var pulse=1.-smoothstep(0.,.24,FADE-item.life)
		var r=RADIUS+7.*pulse
		var span=.15+.073*intensity
		var point=center+r*direction
		draw_arc(center,r,bearing-span,bearing+span,24,Color(INK,.76*opacity),9.,true)
		draw_arc(center,r,bearing-span,bearing+span,24,Color(GLOW,.94*opacity),2.+intensity,true)
		draw_circle(point,MARK_SIZE,Color(INK,.95*opacity),true,-1,true)
		draw_arc(point,MARK_SIZE-2.,bearing-1.34,bearing+1.34,21,Color(GLOW,opacity),2.6,true)
		if pulse>0.:
			draw_arc(point,MARK_SIZE+6.,bearing-.97,bearing+.97,19,Color(GLOW,opacity*pulse),2.,true)
		symbol(item.icon,point,1.,Color(PAPER,opacity))

func symbol(id: int,point: Vector2,by: float,tint: Color):
	draw_set_transform(point,0.,Vector2.ONE*by)
	match id:
		TREAD:
			for side in [-1,1]:
				var sole=Vector2(side*5.,-side*3.5)
				draw_line(sole+Vector2(0,-5),sole,tint,7,true)
				draw_circle(sole+Vector2(0,-5),3.48,tint,true,-1,true)
				draw_line(sole+Vector2(0,3),sole+Vector2(0,7),tint,6,true)
		IMPACT:
			draw_polyline(PackedVector2Array([Vector2(2,-12),Vector2(10,-12),Vector2(10,12),Vector2(2,12)]),tint,2.6,true)
			for i in [-1,0,1]:
				draw_line(Vector2(-11,i*9),Vector2(-3,i*4),tint,3.,true)
			draw_circle(Vector2(2,0),2.,tint,true,-1,true)
		VOICE:
			for i in 5:
				var height=[3.,7.,12.,5.,8.][i]
				draw_line(Vector2((i-2)*5.,-height),Vector2((i-2)*5.,height),tint,2.8,true)
		BELL:
			draw_arc(Vector2(0,-1),8.,PI,TAU,17,tint,2.5,true)
			draw_polyline(PackedVector2Array([Vector2(-8,-1),Vector2(-10,6),Vector2(10,6),Vector2(8,-1)]),tint,2.5,true)
			draw_circle(Vector2(0,10),2.6,tint,true,-1,true)
			draw_circle(Vector2(0,-11),2.,tint,true,-1,true)
	draw_set_transform(Vector2.ZERO)

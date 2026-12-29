extends "res://scripts/campaign/guest_stage.gd"
## Something has learnt which side of the glass you are on. Pressing play
## never changes either collision shell, the latch, the Q shot or its fact.
const Frost=preload("res://shaders/breathing_frost.gdshader")
const MARK=preload("res://assets/ui/registry/rain/palm.png")
var skin=ShaderMaterial.new()
var face=Vector2.ZERO
var found=false
var sheet
var bulb
var breath=-1
var sealed=false
var gone=false
var attention=0.
var next=0.

static func active(f) -> bool:
	var fix=f.world.get("reinforcement",{})
	return fix.get("materials",false) and not f.done.has("rest")

static func pane(w) -> AABB:
	var window=w.night.pane
	return window.global_transform*window.mesh.get_aabb()

func tick(w,dt: float):
	if gone or not is_instance_valid(w.night.pane): return
	var c=w.c
	var f=c.model.data.five_day
	var now=float(f.event_seconds)
	var fix=f.world.reinforcement
	var closed=fix.doors.back.locked
	var snapped=fix.get("rear_photo_pending",false) or fix.glass_checked or f.done.has("weakness")
	if snapped and shared.is_empty():
		gone=true
		return
	if not shared.is_empty():
		if closed and shared.sewn<0.: shared.sewn=maxf(now,shared.at+2.44)
		if snapped and shared.withdraw<0.: shared.withdraw=now
		if shared.withdraw>=0. and now-shared.withdraw>1.38:
			gone=true
			shared={}
			return
	next-=dt
	if next>0.: return
	next=.075
	var pane_bounds=pane(w)
	var center=pane_bounds.get_center()
	var at=center+Vector3(0,.24,pane_bounds.size.z*.5+.093)
	var watcher
	var gap=4.85
	for p in c.game.players.values():
		if not present_body(p) or p.global_position.z<at.z+.27: continue
		if sees(c,p,at,gap,.69):
			gap=eye(p).distance_to(at)
			watcher=p
	if not is_instance_valid(watcher):
		attention=0.
		return
	if shared.is_empty():
		if c.model.has_fact("five_pane_guest"): return
		shared={"at":now,"sewn":now+2.44 if closed else -1.,"withdraw":-1.,"mark":Vector2.ZERO}
	var delta=eye(watcher)-center
	shared.mark=Vector2(clampf(delta.x*.37,-.19,.19),clampf(delta.y*.83,-.12,.43)).snapped(Vector2(.015,.015))
	if now-shared.at<.8: return
	attention+=.075
	if attention>.81 and not c.model.has_fact("five_pane_guest"):
		remember(w,"pane_guest","加固 · 夹层","玻璃里那张嘴一开一合。哈出来的雾在外头，鼻尖却顶在屋里。")

func mount(w):
	var size=pane(w).size
	skin.shader=Frost
	skin.render_priority=3
	skin.set_shader_parameter("stamp",MARK)
	skin.set_shader_parameter("moisture",preload("res://assets/fieldwork/carriage_condensation.png"))
	var span=Vector2(size.x-.016,size.y-.016)
	skin.set_shader_parameter("extent",span*.5)
	sheet=MeshInstance3D.new()
	sheet.mesh=QuadMesh.new()
	sheet.mesh.size=span
	# Concentrate vertices around the moving contact in breathing_frost.
	sheet.mesh.subdivide_width=107
	sheet.mesh.subdivide_depth=173
	sheet.material_override=skin
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	sheet.extra_cull_margin=.58
	sheet.set_meta("optical_only",true)
	add_child(sheet)
	var kit=Fit.new()
	bulb=kit.light(self,Vector3.ZERO,Color("cbe8ff"),.32,1.39)
	kit.free()

func sample(w,s: Dictionary,dt: float):
	var bounds=pane(w)
	global_position=bounds.get_center()+Vector3.BACK*(bounds.size.z*.5+.013)
	var viewer=w.c.game.local_player
	if viewer.global_position.distance_squared_to(global_position)>11.*11.:
		hide()
		return
	var age=time-s.at
	var locked=maxf(0.,time-s.sewn) if s.sewn>=0. else 0.
	var dried=smoothstep(.03,1.29,time-s.withdraw) if s.withdraw>=0. else 0.
	var frost=smoothstep(0.,.97,age)*(1.-dried)
	var strain=smoothstep(.28,1.85,locked)
	if not found:
		face=s.mark
		found=true
	face=face.lerp(s.mark,1.-exp(-4.*dt))
	var pulse=.5+.5*sin(time*3.69+.46*sin(time*3.4))
	var scream=(.071+.87*pow(pulse,1.6))*(1.-strain)
	var at=face+Vector2(.008*sin(time*3.77)+.022*sin(29.*locked)*(1.-strain),-.174*strain-.041*pulse-.43*dried)
	bulb.position=Vector3(at.x-.23,at.y+.19,.54)
	bulb.light_energy=.39*frost
	skin.set_shader_parameter("pressure",Vector4(time,frost,scream,strain))
	skin.set_shader_parameter("centre",at)
	var beat=floori(age/8.48)
	if beat!=breath and locked<=0.:
		breath=beat
		if fposmod(age,8.48)<.46: w.c.game.sound.spatial("other_glass",global_position,-17)
	if s.sewn>=0. and time>=s.sewn and not sealed:
		sealed=true
		if locked<.49: w.c.game.sound.spatial("other_thread",global_position,-15)

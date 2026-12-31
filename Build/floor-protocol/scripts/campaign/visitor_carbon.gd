extends "res://scripts/campaign/guest_stage.gd"
## Only the copy under the blind is private. The actual arrival footage,
## closure progress and identities of the three visitors remain unchanged.
const IRIS=preload("res://shaders/fourth_visitor.gdshader")
var frame=ShaderMaterial.new()
var leaf
var sheet
var pencil
var caption
var surname
var posture
var stamp
var lamp
var witnesses={}
var dwell=0.
var last=""
var tip=0.
var replied=false

static func active(f) -> bool:
	return (f.done.has("reject") or f.done.has("escape")) and not f.done.has("slit") and not f.world.get("group_visit",{}).get("slit",false)

static func role(who: int,s) -> String:
	if s.answer>=0.: return "same"
	if who==s.lower: return "lower"
	return "upper" if who in s.upper else ""

static func page(which: String) -> Array:
	if which=="lower": return ["访 客 联   /   04","来访人","蹲下 · 看帘缝"]
	if which=="upper": return ["存 根 联   /   03","屋内证人","站直 · 看帘缝"]
	if which=="same": return ["核 验 完 成","同 一 人","随行壹人 · 101"]
	return ["入 户 核 验","—  —","待签"]

func guide(c,s: Dictionary) -> Array:
	var p=c.game.local_player
	var who=role(p.peer_id,s)
	if who in ["","same"] or not present_body(p): return []
	var age=c.public.five_day.event_seconds-s.at
	if age<1.17 or age>9.38: return []
	var bottom=who=="lower"
	if s.upper.is_empty(): return ["第四个来访者","来访人一栏写着你的名字。","蹲下，看着帘缝"]
	return ["存根和访客联","你是来访人，同伴是证人。" if bottom else "你是证人，同伴是来访人。","你蹲下，同伴站着，一起看帘缝" if bottom else "你站着，同伴蹲下，一起看帘缝"]

func tick(w,dt: float):
	var c=w.c
	var f=c.model.data.five_day
	var now=float(f.event_seconds)
	if not shared.is_empty() and shared.answer>=0.: return
	if shared.is_empty() and c.model.has_fact("five_carbon"): return
	var at=c.targets.five_side_window.global_position+Vector3.LEFT*.068
	var nearby=[]
	var seeing=[]
	var live={}
	for p in c.game.players.values():
		if not in_room(p) or p.perch.active() or not c.member_tokens.has(p.peer_id): continue
		var head=eye(p)
		if head.x>at.x-.22 or head.distance_squared_to(at)>4.1*4.1 or not c.game.clear_line(head,at): continue
		nearby.append(p.peer_id)
		live[p.peer_id]=p.get_instance_id()
		if field_focus(c,p) and look(p).dot(head.direction_to(at))>.823: seeing.append(p.peer_id)
	if seeing.is_empty():
		dwell=0.
		if nearby.is_empty(): shared={}
		return
	if shared.is_empty():
		shared={"at":now,"lower":seeing.front(),"upper":[],"answer":-1.}
	if witnesses!=live:
		dwell=0.
		witnesses=live
		if shared.lower not in nearby: shared.lower=seeing.front()
	# Hold on to the person who first peered through the slit. Anyone
	# else in front of the blind can take the upper copy and testify.
	nearby.erase(shared.lower)
	shared.upper=nearby
	var crouch=shared.lower in seeing and c.game.players[shared.lower].crouching
	var stand=nearby.is_empty()
	for id in nearby:
		if id in seeing and not c.game.players[id].crouching: stand=true
	if crouch and stand and now-shared.at>1.31: dwell+=dt
	else: dwell=0.
	if dwell>=.86:
		shared.answer=now
		var words="我蹲下读第四行，笔尖也蹲了下来。签名笔是从窗外递进来的。"
		if not nearby.is_empty(): words="同一张登记表，我这面写着「来访人」，另一面却写着「屋内证人」。我们报出各自的名字，下面的笔迹变成了「同一人」。"
		remember(w,"carbon","观察缝 · 第四个来访者",words)

func mount(w):
	var group=w.group_visit
	if not is_instance_valid(group.privacy_leaf): group.update_privacy_screen()
	var rim=group.privacy_leaf
	var width=rim.get_child(0).mesh.size.z
	global_basis=Basis(Vector3.UP,-PI*.5)
	global_position=Vector3(rim.global_position.x+.022,w.c.targets.five_side_window.global_position.y,rim.global_position.z)
	var offset=w.c.targets.five_side_window.global_position.z-global_position.z
	frame.shader=IRIS
	frame.set_shader_parameter("span",Vector2(width*.5,.113))
	leaf=MeshInstance3D.new()
	leaf.mesh=QuadMesh.new()
	leaf.mesh.size=Vector2(width-.039,.22)
	leaf.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	leaf.material_override=frame
	leaf.set_meta("optical_only",true)
	add_child(leaf)
	sheet=branch(self,Vector3(clampf(offset-.406,-width*.5+.23,width*.5-.23),0,.092))
	var paper=Meshwork.new()
	var ink=Color("462822")
	paper.box(Vector3(0,-.191,.003),Vector3(.342,.379,.003),Color("792b27"))
	paper.box(Vector3(.012,-.201,.006),Vector3(.333,.362,.003),Color("b69970"))
	paper.box(Vector3(0,-.185,.009),Vector3(.337,.364,.003),Color("f1dfae"))
	for y in [.026,.094,.213,.289,.334]:
		paper.box(Vector3(0,-y,.011),Vector3(.304,.002,.001),ink)
	for i in 11:
		for side in [-1,1]: paper.rod(Vector3(.159*side,-.031-i*.028,.01),Vector3(.159*side,-.031-i*.028,.012),.0046,ink,paper.PAINT,8)
	for side in [-1,1]:
		paper.rod(Vector3(.137*side,.006,-.081),Vector3(.137*side,-.04,.005),.004,Color("453331"))
		paper.soft(Vector3(.136*side,-.023,.017),Vector3(.021,.047,.015),.006,Color("aa773d"),paper.METAL)
	prop(paper,sheet,"CarbonCopy",8.)
	var kit=Fit.new()
	caption=kit.print_on(sheet,Vector3(0,-.064,.014),"",.035,ink)
	surname=kit.print_on(sheet,Vector3(0,-.154,.014),"",.045,Color("301911"))
	ink=Color("681917")
	posture=kit.print_on(sheet,Vector3(0,-.251,.014),"",.035,ink)
	stamp=kit.print_on(sheet,Vector3(0,-.312,.014),"",.030,ink)
	lamp=kit.light(self,Vector3(sheet.position.x,.22,.5),Color("ffbd8c"),.21,1.42)
	kit.free()
	pencil=branch(sheet,Vector3.ZERO)
	var pen=Meshwork.new()
	pen.turn(Vector3.ZERO,[Vector2(.0007,0),Vector2(.005,.019),Vector2(.007,.026),Vector2(.007,.159),Vector2(.005,.166),Vector2(0,.168)],Color("261918"),pen.GLAZE,14)
	for mark in [.023,.027,.102,.146,.157]:
		pen.rod(Vector3.UP*mark,Vector3.UP*(mark+.004),.0077,Color("eba955"))
	pen.soft(Vector3(.007,.136,0),Vector3(.003,.048,.006),.001,Color("e6bf89"),pen.METAL)
	prop(pen,pencil,"ClerkPen",8.)

func sample(w,s: Dictionary,dt: float):
	var c=w.c
	var gap=1.-clampf(float(c.public.five_day.world.group_visit.get("slit_progress",0.)),0.,1.)
	var position_of_viewer=to_local(eye(c.game.local_player))
	if position_of_viewer.length_squared()>6.1*6.1 or position_of_viewer.z<0.:
		hide()
		return
	var age=time-s.at
	var effect=time-s.answer if s.answer>=0. else -1.
	var opening=smoothstep(.01,.73,age)
	var click=1.-smoothstep(.08,.48,absf(effect-.22))
	var shake=.023*sin(age*8.6)+.012*sin(age*15.62)
	var offset=to_local(c.targets.five_side_window.global_position).x
	var glance=clampf(.46*(position_of_viewer.x-offset)+shake,-.19,.19)
	var blink=1.-smoothstep(.955,1.,cos(age*2.19))
	var eye_open=opening*blink*(1.-.98*click)
	frame.set_shader_parameter("state",Vector4(time,eye_open,offset+glance,.33+.24*sin(age*3.27)+.65*click))
	frame.set_shader_parameter("gaze",Vector2(glance*2.1,clampf(position_of_viewer.y,-.5,.5)))
	leaf.visible=gap>.024 and opening>.01
	var who=role(c.game.local_player.peer_id,s)
	var values=page(who)
	var words=str(c.game.local_player.name_tag).strip_edges().replace("\n"," ").left(6)
	if words.is_empty(): words="住户"
	if who in ["same",""]: words=values[1]
	if last!=who:
		last=who
		tip=0.
		caption.text=values[0]
		posture.text=values[2]
		stamp.text=values[1] if who!="same" else "证件已收回"
		surname.text=""
	var written=tip
	tip=minf(1.,tip+dt*.82)
	surname.text=words.left(ceili(words.length()*tip))
	sheet.position.y=.096-.185*(1.-gap)
	sheet.rotation=Vector3(-.058+.036*sin(time*3.77)-click*.31,-.064,.043*sin(time*4.51)+click*.077)
	sheet.scale=Vector3(1.24,maxf(.003,1.24*opening*gap),1.)
	pencil.position=Vector3((tip-.5)*minf(.262,.044*words.length()),-.155+.016*sin(tip*57.),.018)
	pencil.rotation=Vector3(.89,.12+.083*sin(tip*18.),-.83+.06*sin(tip*48.))
	pencil.scale=Vector3.ONE*maxf(.001,1.-smoothstep(.85,1.,tip))
	pencil.visible=tip<.99
	lamp.light_energy=.32*opening*(1.+.38*click)
	if not replied and effect>=0.:
		replied=true
		if effect<.38: c.game.sound.spatial("other_stamp",global_position,-15)
	if written<.04 and tip>=.04 and age<1.13: c.game.sound.spatial("other_pen",global_position,-19)

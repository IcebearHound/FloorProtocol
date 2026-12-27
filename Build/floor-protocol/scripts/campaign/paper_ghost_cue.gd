extends Control
## Local-only theatre: the paper follows the real moving lip socket. No
## collision, shadow, AI sound event, camera transform or player animation.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const ART="res://assets/fieldwork/paper_ghost.png"
const MINT=Color("a8e7ce")
static var ledger: ArrayMesh
var paper: Texture2D=load(ART)
var mask: MeshInstance3D
var last_start=-1.
var result=""
var headline=""
var detail=""
var remaining=0.
var focus=0.
var ghost=false
var startled=false
var peek=0.
var accent=Ink.WARM

func _ready():
	name="PaperGhostCue"
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func dismiss():
	if is_instance_valid(mask):
		mask.hide()
		mask.queue_free()
		mask=null
	hide()

func _exit_tree():
	dismiss()

# Fold the ledger at the nose and curl both cheek tabs back to the ears.
# Alpha testing keeps the ragged edge depth-tested against the actual room.
static func fold() -> ArrayMesh:
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in 8:
		for x in 12:
			for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var uv=(Vector2(x,y)+corner)/Vector2(12,8)
				var dx=uv.x*2.-1.; var dy=1.-uv.y*2.
				var nose=maxf(0.,1.-absf(dx)*4.-absf(dy+.17)*2.3)
				var depth=.039+.027*nose-.088*dx*dx-.024*dy*dy
				surface.set_uv(uv)
				surface.add_vertex(Vector3(.132*dx,.165*dy,depth))
	surface.generate_normals()
	var mat=StandardMaterial3D.new()
	# The folds are inked on the paper. Keep the face readable in a
	# blackout and use one shader variant across different room lights.
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=load(ART)
	mat.albedo_color=Color(.82,.81,.79)
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold=.46
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.set_material(mat)
	return surface.commit()

static func mount(parent: Node3D) -> MeshInstance3D:
	if not ledger: ledger=fold()
	var sheet=MeshInstance3D.new(); sheet.name="FoldedLedger"
	sheet.mesh=ledger
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(sheet)
	return sheet

func follow(actor,age: float):
	if DisplayServer.get_name()=="headless" or not is_instance_valid(actor.equipment): return
	if not is_instance_valid(mask): mask=mount(actor.avatar)
	var mouth=actor.equipment.pizza_mouth()
	var lip=mouth.get("point",actor.avatar.to_global(Vector3(0,1.59,.14)))
	mask.position=actor.avatar.to_local(lip)+Vector3.UP*.071
	mask.rotation.z=.16*sin(age*3.6)-.08
	mask.scale=Vector3(lerpf(.5,1.,smoothstep(0.,.16,age)),1.,1.)

func update_scene(c,s: Dictionary,window: float,stare: float,reveal: float):
	var g=c.game; var now=float(g.state.elapsed)
	ghost=g.local_player.peer_id==s.actor
	var other=g.players.get(s.mark if ghost else s.actor)
	if not is_instance_valid(other) or now>=s.until:
		dismiss(); return
	var who=str(g.roster.get(other.peer_id,{}).get("name","同伴")).left(8)
	var age=now-float(s.start)
	if last_start!=s.start:
		# Never flash a result upon returning from a menu or a loading stall.
		if not s.result.is_empty():
			dismiss(); return
		last_start=s.start; result=""
		if ghost: g.sound.effect("cloth",-18,.78)
		else:
			g.sound.spatial("step_scrape",other.global_position,-18)
			g.sound.spatial("locker_tap",other.global_position+Vector3.UP*1.5,-17)
	if result!=s.result:
		result=s.result
		dismiss()
		if result!="away":
			if (result=="caught")==ghost: g.sound.effect("attack_breath",-20,1.23)
			else: g.sound.effect("cloth",-17,1.21)
	remaining=1. if s.pending else clampf((s.until-now)/(window if result.is_empty() else reveal),0.,1.)
	focus=clampf(s.gaze/stare,0.,1.)
	startled=(result=="caught" and ghost) or (result=="boo" and not ghost)
	peek=(1.-remaining)*reveal if startled and g.horror_fx else -1.
	if result.is_empty():
		if not ghost: follow(other,age)
		accent=Ink.WARM if ghost else Ink.RED
		headline="别让%s认出来"%who if ghost else "背后多了一步"
		detail="跟紧对方，别被盯住" if ghost else "按住 %s，回头盯住面具"%(Pad.label("Alt") if Pad.active else "Alt 或中键")
	elif result=="away":
		headline="被躲开了" if ghost else "甩掉了纸面鬼"
		detail=who+" 跑出了视线" if ghost else "原来是 "+who
		accent=Ink.WARM
	else:
		accent=Ink.RED if startled else MINT
		if result=="caught":
			headline="面具反扑！" if ghost else "抓到你了！"
			detail=who+" 识破了你" if ghost else who+" 在扮鬼"
		else:
			headline="吓到了！" if ghost else "纸面鬼贴了上来"
			detail=who+" 没来得及回头" if ghost else "原来是 "+who
	accessibility_name=headline+"。"+detail
	modulate.a=smoothstep(0.,.15,remaining) if not result.is_empty() else 1.
	show(); queue_redraw()

func _draw():
	# The losing face only peeks in from the edge. Always leave the reticle,
	# scene interaction keys, objectives and movement area unobstructed.
	if peek>=0. and peek<.81:
		var rise=smoothstep(0.,.14,peek)*(1.-smoothstep(.36,.81,peek))
		var h=minf(size.y*.5,size.x*.36)
		draw_set_transform(Vector2(size.x+h*(.52-.79*rise),size.y*.44),-.36*rise)
		draw_texture_rect(paper,Rect2(-.4*h,-.5*h,.8*h,h),false,Color(1,1,1,rise))
		draw_set_transform(Vector2.ZERO)
	var middle=size*.5
	if result.is_empty() and focus>0.:
		draw_arc(middle,17,0,TAU,40,Color("101515ca"),5,true)
		draw_arc(middle,17,-PI*.5,TAU*focus-PI*.5,40,Ink.RED if ghost else MINT,3,true)
	var at=middle+Vector2(-177,163)
	draw_rect(Rect2(at,Vector2(354,69)),Color("101519ec"))
	draw_rect(Rect2(at,Vector2(3,69)),accent)
	draw_texture_rect(paper,Rect2(at+Vector2(13,9),Vector2(40,50)),false)
	draw_string(Ink.BODY,at+Vector2(66,27),headline,HORIZONTAL_ALIGNMENT_LEFT,273,20,accent)
	draw_string(Ink.BODY,at+Vector2(66,54),detail,HORIZONTAL_ALIGNMENT_LEFT,273,17,Ink.INK)
	if result.is_empty():
		draw_rect(Rect2(at+Vector2(3,67),Vector2(351*remaining,2)),accent)

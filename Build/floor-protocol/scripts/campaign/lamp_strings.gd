extends RefCounted
## The poles pull the figure, not the other way round. A steady torch
## severs one cable at a time. A shout, a closing gate and an ally cannot
## multiply the charge, and the path home remains a physical one.
const Tenant=preload("res://scripts/campaign/airless.gd")
const Street=preload("res://scripts/campaign/dusk_lamps.gd")
const CUT_TIME=.663
const PERIOD=1.39
var poles=[]
var strands: MeshInstance3D
var lacquer: StandardMaterial3D
var previous=-1
var beat=-1

static func rhythm(s: Dictionary,now: float) -> float:
	var t=now-float(s.get("pull_at",now))
	return fposmod(t,PERIOD)/PERIOD

static func speed(s: Dictionary,now: float) -> float:
	var phase=rhythm(s,now)
	var leap=smoothstep(.2,.32,phase)*(1.-smoothstep(.79,.97,phase))
	# At the panel a full pull would use up the entire four-metre gap
	# before the player has ever seen her hang still. The first is short.
	var rate=2.69 if now-float(s.get("pull_at",now))<PERIOD else 6.2
	return (rate*leap)*(1.-.18*float(s.get("cut",0)))

static func lit(c,p,body) -> bool:
	if not body.pursuit.exposed(p) or p.monitor or p.inventory.bag_open or not p.effective_flashlight(): return false
	var from=p.global_position+Vector3.UP*(.99 if p.crouching else 1.52)
	var collar=body.global_position+Vector3.UP*1.36
	var ray=collar-from
	if ray.length_squared()>17.*17.: return false
	var front=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	if front.dot(ray.normalized())<.956: return false
	return c.game.clear_line(from,collar)

static func tick(alley,body,s: Dictionary,now: float,delta: float) -> bool:
	var c=alley.c
	if not s.has("pull_at"): s["pull_at"]=now
	if int(s.get("cut",0))>=3:
		# The fall buys one head start. A severed puppet can run on her own.
		if now-float(s.get("snap",-10.))<2.2: return true
		s["loose"]=true
		return false
	var watch=false
	for p in c.game.players.values():
		if lit(c,p,body):
			watch=true
			break
	var charge=float(s.get("burn",0.))
	charge=clampf(charge+(delta/CUT_TIME if watch else -delta*1.4),0.,1.)
	if charge>=1.:
		s["cut"]=int(s.get("cut",0))+1
		s["snap"]=now
		charge=0.
		if s.cut==3:
			alley.w.Rules.evidence(c.model,"three_wires","后巷 · 路灯","最后一根线断了。她的鞋尖第一次落到了地上。")
	s["burn"]=charge
	if watch or now-float(s.get("snap",-10.))<.25:
		body.pursuit.reset()
		body.moving=false
		body.velocity=Vector3.ZERO
		return true
	return false

func record(mesh: MeshInstance3D,foot: Vector3,bulb: OmniLight3D,at: Vector3):
	poles.append({"model":mesh,"sill":foot,"pole":mesh.global_transform,"lamp":bulb,"socket":bulb.global_position,"lens":mesh.to_local(at)})

func restore():
	for row in poles:
		if is_instance_valid(row.model): row.model.global_transform=row.pole
		if is_instance_valid(row.lamp):
			row.lamp.global_position=row.socket
			row.lamp.light_color=Color("ffe3b5")
		if is_instance_valid(row.get("arm")): row.arm.queue_free()
	if is_instance_valid(strands): strands.queue_free()
	strands=null
	poles.clear()
	previous=-1
	beat=-1
	lacquer=null

func make(parent: Node3D):
	strands=MeshInstance3D.new()
	strands.name="Filaments"
	strands.mesh=ImmediateMesh.new()
	strands.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(strands)
	lacquer=StandardMaterial3D.new()
	lacquer.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lacquer.cull_mode=BaseMaterial3D.CULL_DISABLED
	lacquer.vertex_color_use_as_albedo=true
	lacquer.vertex_color_is_srgb=true
	for row in poles:
		var arm=Tenant.part(parent,"sleeve")
		row.arm=arm
		var wrist=Tenant.part(arm,"wrist",Vector3.DOWN*.412)
		row.wrist=wrist
		var hand=Tenant.part(wrist,"claw",Vector3.DOWN*.423)
		row.hand=hand

func ribbon(a: Vector3,b: Vector3,width: float,view: Vector3,col: Color,taut: float,now: float,index: float):
	var left=Vector3.ZERO
	var right=Vector3.ZERO
	var edge=(b-a).cross(view-a).normalized()*width
	for i in 15:
		var t=i/14.
		var point=a.lerp(b,t)
		point.y-=sin(t*PI)*(.37-.3*taut)
		point.x+=sin(t*PI)*(.087*cos(t*7.+index+now*5.)+.027*sin(t*38.-now*16.))
		var e=edge*(1.+.46*sin(now*13.-t*TAU+index))
		if i>0:
			strands.mesh.surface_set_color(col.lerp(Color("ff9d70"),.26*pow(maxf(.0,sin(t*5.-now*8.+index)),8.)))
			for v in [left,right,point+e,point+e,point-e,left]:
				strands.mesh.surface_add_vertex(strands.to_local(v))
		left=point-e
		right=point+e

func present(alley,body,state: Dictionary,s: Dictionary,now: float):
	if poles.is_empty() or DisplayServer.get_name()=="headless": return
	var live=state.phase in ["turn","rush","pursuit"] and not s.escaped and not s.get("loose",false)
	var age=now-float(state.get("turned_at",now))
	if not live and not is_instance_valid(strands): return
	if not is_instance_valid(strands): make(alley.props)
	var cut=int(s.get("cut",0))
	var burn=float(s.get("burn",0.))
	var hold=clampf(now-float(s.get("snap",-10.)),0.,1.)
	var phase=rhythm(s,now)
	var taut=smoothstep(.01,.28,phase)*(1.-smoothstep(.39,.87,phase)) if live else .0
	var drop=smoothstep(.0,.62,hold) if cut==3 else .0
	var shoulder=body.global_position+Vector3.UP*1.44
	var observer=alley.c.game.local_player
	var view=observer.global_position+Vector3.UP*1.59 if is_instance_valid(observer) else alley.c.ORIGIN+alley.PANEL
	strands.mesh.clear_surfaces()
	body.avatar.position.y=(.05+.165*taut+.037*sin(now*5.2))*(1.-drop) if live else 0.
	if live and is_instance_valid(alley.fittings.twist):
		alley.fittings.twist.bend+=.29*taut+.81*drop+.24*burn
	if live and cut>previous and previous>=0 and hold<.65:
		alley.c.game.sound.spatial("lung_teeth",shoulder,-13.)
	if live and state.phase=="pursuit" and cut<3:
		var snap=floori((now-float(s.get("pull_at",now)))/PERIOD)
		if beat!=snap and snap>=0 and phase<.49:
			beat=snap
			alley.c.game.sound.spatial("lung_drag",poles[2-cut].lamp.global_position,-22.)
	previous=cut
	var writing=false
	for i in poles.size():
		var row=poles[i]
		var gone=2-i<cut
		var flash=exp(-hold*7.) if cut>0 and 3-i==cut else 0.
		var uncoil=flash if gone else 1.
		var pull=smoothstep(i*.15,.83+i*.15,age)*uncoil if live else 0.
		var offset=(shoulder-row.sill)
		offset.y=0.
		var axis=Vector3.UP.cross(offset).normalized()
		if axis.is_zero_approx(): axis=Vector3.FORWARD
		var flex=pull*(.21+.136*taut+.064*sin(now*3.+i*2.05)+burn*.113)
		var rot=Basis(axis,flex)
		row.model.global_transform=Transform3D(rot*row.pole.basis,row.sill+rot*(row.pole.origin-row.sill))
		row.lamp.global_position=row.sill+rot*(row.socket-row.sill)
		var white=burn if i==2-cut else .0
		row.lamp.light_color=Color("ffe3b5").lerp(Color("fa6242"),pull).lerp(Color("eaffff"),white)
		row.lamp.light_energy*=.04 if gone and live else 1.+pull*(.19+1.2*taut+white)
		if i<alley.lenses.size():
			alley.lenses[i].emission_energy_multiplier=Street.STREET_EMISSION*(.04 if gone and live else 1.+pull) if int(s.lamps)>i else 0.
		row.arm.visible=pull>.035
		if not row.arm.visible: continue
		var origin=row.model.to_global(row.lens)
		var direction=origin.direction_to(shoulder)
		var bend=Quaternion(Vector3.DOWN,direction)
		row.arm.global_position=origin
		row.arm.global_basis=Basis(bend)*Basis(Vector3.UP,now*.55+i)*Basis.from_scale(Vector3.ONE*(2.01*pull))
		row.wrist.rotation.x=-.38+.26*taut
		row.hand.rotation.x=-.54+.22*taut
		row.hand.reach(now+i,.41+.39*taut,.88-.35*taut)
		if not writing:
			strands.mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,lacquer)
			writing=true
		var end=shoulder+Vector3((i-1)*.24,.24*(i%2)+body.avatar.position.y,0.)
		var start=row.hand.to_global(Vector3.DOWN*.114)
		var finish=start.lerp(end,pull)
		ribbon(start,finish,.025,view,Color("270f12"),taut,now,i)
		ribbon(start+Vector3.RIGHT*.063,finish,.011,view,Color("cf3524").lerp(Color("fdf9c4"),white),taut,now,i+.52)
	if writing: strands.mesh.surface_end()
	strands.visible=writing

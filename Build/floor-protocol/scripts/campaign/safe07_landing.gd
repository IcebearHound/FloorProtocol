extends "res://scripts/campaign/field_hardware.gd"
## Both floors share the same pressed-steel doors, sill, seals and car.
const Leaf=preload("res://scripts/campaign/dispatch_leaf.gd")
const Car=preload("res://scripts/campaign/dispatch_car.gd")
const Clearance=preload("res://scripts/campaign/clearance_relief.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Vfd=preload("res://scripts/campaign/safe07_display.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const DOOR_SIGNS=[Rect2i(2,2,623,206),Rect2i(2,212,623,205)]
var cabin=Car.new()
var stop=StaticBody3D.new()
var backing: MeshInstance3D
const STOP=Color("ff734c")
var leaves=[]
var badge_frames: Array[Node3D]=[]
var lamps=[]
var car: Vfd
var indicator: Vfd

func build_frame(world,upper: bool):
	# Stop at the new threshold rather than clipping through the recess.
	add_child(cabin)
	add_child(stop)
	stop.collision_layer=1; stop.collision_mask=2
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new(); shape.shape.size=Vector3(3.65,2.72,.67)
	stop.add_child(shape); shape.position=Vector3(0,1.36,-.165)
	# Sill, reveal, light box, alternating strips and two scuffed steel leaves.
	backing=plate(self,Vector3(0,1.37,-.39),Vector3(3.05,2.74,.11),INK)
	plate(self,Vector3(0,.025,.014),Vector3(3.14,.05,.41),TRIM)
	for i in 4: plate(self,Vector3(0,.052,-.083+i*.071),Vector3(2.99,.007,.019),INK)
	var jamb=world.mat("485065",.52,.55)
	for side in [-1,1]:
		var leaf=mount(self,Vector3(.69*side,1.37,.012))
		leaves.append(leaf)
		Leaf.fit(leaf,side)
		# The backs of both doors stay put during the floor handover. The
		# duplicate wristband numbers only appear later, downstairs.
		var holder=mount(leaf,Vector3(-.317*side,.25,-.055),PI)
		plate(holder,Vector3.ZERO,Vector3(.711,.33,.03),INK)
		plate(holder,Vector3(0,0,.018),Vector3(.663,.295,.011),CAST)
		badge_frames.append(holder)
		# Leave the four raised brass slashes exposed on the outer edge.
		plate(leaf,Vector3(0,-.185,.046),Vector3(1.217,.224,.019),INK)
		var row=int(side>0)
		var slot_at=Vector3(-side*.203,-.185,.058)
		if upper: Press.face(leaf,slot_at,Vector2(.799,.227),Car.PLATES,DOOR_SIGNS[row])
		else: Press.face(leaf,slot_at,Vector2(.681,.222),"service03",Press.office(row))
		# The sleeves occlude the sliding leaves when the cab is visible.
		var post=plate(self,Vector3(side*1.608,1.38,.014),Vector3(.46,2.76,.34),CAST)
		post.material_override=jamb
		plate(self,Vector3(side*1.415,1.38,.199),Vector3(.063,2.73,.055),INK)
		plate(self,Vector3(side*1.81,1.38,.193),Vector3(.048,2.73,.033),TRIM)
		for y in [.29,1.535,2.52]:
			var lamp=plate(self,Vector3(side*1.417,y,.223),Vector3(.022,.318,.014),PAPER)
			lamps.append(lit(lamp,STOP))
		plate(self,Vector3(side*2.372,1.38,.119),Vector3(1.088,2.76,.069),CAST).material_override=jamb
	finish_enclosure()
	Leaf.kick_grilles(self)
	plate(self,Vector3(0,2.76,.009),Vector3(3.7,.302,.362),INK)
	plate(self,Vector3(0,2.62,.154),Vector3(3.42,.031,.092),TRIM)
	Press.face(self,Vector3(0,2.763,.193),Vector2(1.927,.265),Car.PANELS,Rect2i(2,686,1250,205),Basis.IDENTITY,.39)
	car=Vfd.fit(self,Vector3(.13,2.763,.199),Vector2(.856,.163),"07",STOP)

	var fascia=mount(self,Vector3(0,2.459,-.585),PI)
	plate(fascia,Vector3.ZERO,Vector3(2.77,.388,.138),INK)
	plate(fascia,Vector3(0,-.189,0),Vector3(2.787,.025,.143),TRIM)
	for x in [-1.275,1.275]:
		plate(fascia,Vector3(x,0,.073),Vector3(.031,.212,.012),GOLD)
	fit_well()
	Press.face(fascia,Vector3(0,0,.072),Vector2(2.436,.343),Car.PANELS,Car.GLASS,Basis.IDENTITY,.32)
	indicator=Vfd.fit(fascia,Vector3(0,0,.079),Vector2(.992,.206),"07",Clearance.VFD)

# The 07 lift is recessed into a continuous steel portal. Each equipment
# bay has a folded side, plinth, shallow access doors and a ventilated head.
# Keep the return outboard of the fully retracted leaves (x=2.78).
func finish_enclosure():
	var b=preload("res://scripts/campaign/residential_mesh.gd").new()
	var steel=Color("485065")
	b.box(Vector3(0,3.054,-.213),Vector3(5.88,.292,.764),CAST,b.METAL)
	b.box(Vector3(0,3.158,.163),Vector3(5.88,.061,.05),TRIM,b.METAL)
	b.box(Vector3(0,2.917,.159),Vector3(5.88,.039,.061),INK)
	for side in [-1,1]:
		var x=side*2.372
		b.box(Vector3(side*2.905,1.463,-.218),Vector3(.069,2.923,.754),steel,b.METAL)
		b.box(Vector3(side*2.895,1.471,.165),Vector3(.041,2.88,.036),TRIM,b.METAL)
		b.box(Vector3(x,2.826,-.217),Vector3(1.085,.182,.741),steel,b.METAL)
		b.box(Vector3(side*2.169,.064,.159),Vector3(1.54,.127,.056),INK)
		b.box(Vector3(side*2.912,.064,-.208),Vector3(.054,.127,.765),INK)
		for y in [.49,2.28]:
			b.box(Vector3(x,y,.155),Vector3(1.005,.019,.008),INK)
			b.box(Vector3(x,y+.014,.16),Vector3(.991,.009,.013),TRIM,b.METAL)
			for d in [-1,1]:
				b.box(Vector3(x+.434*d,y+.067,.162),Vector3(.027,.027,.016),Car.COPPER,b.METAL)
		for i in 3:
			b.box(Vector3(side*1.41,2.972+i*.047,.17),Vector3(2.745,.022,.012),INK)
	b.mount(self,"Portal",1,0.)

func motor(gap: float,can_enter: bool):
	leaves[0].position.x=-.69-1.403*gap
	leaves[1].position.x=.69+1.403*gap
	stop.collision_layer=0 if can_enter else 1

func signal_car(text: String,color: Color):
	if car.text==text and car.modulate==color: return
	car.text=text
	car.modulate=color
	for lamp in lamps:
		lamp.emission=color; lamp.albedo_color=color

# A narrow wired inspection pane on either side. Passing floor lights
# move up the well, not across the player's camera.
var shaft_marks: Array[MeshInstance3D]=[]
var shaft_glow: OmniLight3D

func fit_well():
	for side in [-1,1]:
		var rim=mount(cabin,Vector3(1.498*side,1.805,-1.763),-side*PI*.5)
		plate(rim,Vector3.ZERO,Vector3(1.193,.83,.053),TRIM)
		plate(rim,Vector3(0,0,.029),Vector3(1.106,.731,.013),INK)
		var line=plate(rim,Vector3(0,0,.042),Vector3(1.071,.075,.009),PAPER)
		lit(line,Color("ffd7a2"))
		line.hide()
		shaft_marks.append(line)
		for j in 10:
			plate(rim,Vector3((j-4.5)*.103,0,.061),Vector3(.019,.728,.028),CAST)
		for y in [-.301,.301]:
			plate(rim,Vector3(0,y,.068),Vector3(1.126,.027,.041),TRIM)
	shaft_glow=light(cabin,Vector3(1.239,1.87,-1.77),Color("ffc785"),0.,2.9)

func inbound(text: String,present: int,capacity: int,ghost: bool,intensity: float,level: float,landing_title: String=""):
	var tint=STOP if ghost else Clearance.VFD
	indicator.text=text if landing_title.is_empty() else landing_title
	indicator.modulate=tint
	cabin.channel.text=text
	cabin.channel.modulate=tint
	cabin.count_text.modulate=tint if ghost else PAPER
	cabin.count_text.text="乘 员    %02d  /  %02d"%[present+int(ghost),capacity]
	cabin.glow.light_energy=1.24*intensity
	cabin.glow.light_color=Color("ffc691") if ghost else Color("ffe7be")
	cabin.car_lights.albedo_color=INK.lerp(PAPER,intensity)
	cabin.car_lights.emission_energy_multiplier=1.26*intensity
	for i in cabin.board_lights.size():
		var lamp=cabin.board_lights[i]
		var here=i<present
		lamp.emission=Clearance.VFD if here else STOP if ghost else GOLD
		lamp.albedo_color=lamp.emission
		lamp.emission_energy_multiplier=1.35 if here or ghost else .21
		var led=cabin.marker.get_child(i)
		led.visible=i<capacity+int(ghost)
		led.position.x=(i-(capacity+int(ghost)-1)*.5)*.168
	var position_y=fposmod(level,1.)-.5
	var energy=1.-smoothstep(.218,.306,absf(position_y))
	shaft_glow.light_energy=.38*energy
	for bar in shaft_marks:
		bar.visible=energy>.001
		bar.position.y=position_y
		bar.material_override.emission_energy_multiplier=energy*1.17

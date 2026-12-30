extends "res://scripts/campaign/route_objects.gd"
## Wall instrument finishes. +Z is the operator side.
const Steel=preload("res://scripts/campaign/casting_surface.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const OXIDE=Color("303c50")
const SAGE=Color("c2c6d1")
const MILK=Color("f6f2e9")
const GOLD=Color("f4b229")
const SCREEN=5
const GLAZED=6
const BRUSH=7
const STRIP=8
const SHEET=9
var room: Node3D
var panes: Dictionary

func begin(parent: Node3D,key: String,materials: Dictionary):
	room=Node3D.new(); room.name=key; parent.add_child(room)
	panes=materials

func finish():
	mount(room,"Millwork",1,32.)

func surface(kind: int) -> StandardMaterial3D:
	if panes.has(kind): return panes[kind]
	var m=super.surface(PAINT if kind>=SCREEN else kind)
	match kind:
		SCREEN:
			m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color=Color(.87,.93,1.,.14)
			m.roughness=.18; m.metallic_specular=.72
			m.cull_mode=BaseMaterial3D.CULL_BACK
		GLAZED,SHEET:
			# Factory paint over zinc. Colour is in the batch, not baked
			# into the common green hammertone swatch.
			Steel.coat(m,Steel.ZINC)
			m.albedo_color=Color(1.44,1.41,1.44)
			m.metallic=.14 if kind==GLAZED else .08
			m.roughness=.33 if kind==GLAZED else .53
		BRUSH: Steel.coat(m,Steel.ZINC)
		STRIP:
			m.emission_enabled=true; m.emission=Color("fff7e9"); m.emission_energy_multiplier=.58
	panes[kind]=m
	return m

func token(at: Vector3,w: float,h: float,index: int,yaw=0.):
	Press.number(room,pose*at,Vector2(w,h),index,pose.basis*Basis(Vector3.UP,yaw))
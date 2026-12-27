extends RefCounted
## A spent water bottle with two loose nuts under its cap. Same profile,
## grip and points of contact as the unopened bottle. No quest parts spent.
const Spring=preload("res://scripts/campaign/spring_bottle.gd")
const NAME="rattle"
static var body: ArrayMesh
static var chip: TorusMesh
static var stamp: Texture2D

static func save_empty(data: Dictionary,id: int) -> bool:
	# Keep at most one spare from drinking. This is personal gear, not
	# water stock: shops, fridges and the patient may not consume it.
	var ledger=data.get("physical_items",{})
	var token=ledger.get("members",{}).get(str(id),"")
	if token.is_empty() or not data.has("five_day"): return false
	var bag=ledger.get("bags",{}).get(token,{})
	if not ledger.get("bags",{}).has(token) or int(bag.get(NAME,0))!=0: return false
	bag[NAME]=1
	return true

static func stamp_icon() -> Texture2D:
	if stamp: return stamp
	var image=Image.new()
	var art='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="96" height="96"><g transform="rotate(27,48,48)" stroke="#201f26" stroke-width="4" stroke-linejoin="round"><path fill="#adc4be" d="M40 11h16v10l10 11v50l-4 5H34l-4-5V32l10-11Z"/><path fill="#d87333" d="M38 5h20v11H38zM30 36h36v21H30z"/><path stroke="#fce7be" d="M36 33V73m5-31 7 9 9-9"/><path fill="#ba8f4b" d="m42 69 9-3 7 6-1 7-9 3-8-7Zm12-5 4-4 5 5-4 5z"/><circle cx="49" cy="74" r="2"/></g><path fill="none" stroke="#ffdb9e" stroke-width="4" stroke-linecap="round" d="M21 32q-7 4-8 15m3-26Q4 28 3 41M78 68q6-4 7-14M82 79q10-6 11-19"/></svg>'
	if image.load_svg_from_string(art)!=OK: return null
	image.generate_mipmaps()
	stamp=ImageTexture.create_from_image(image)
	return stamp

static func make() -> Node3D:
	var holder=Spring.make()
	holder.name="Held_rattle"
	var bottle=holder.get_node(Spring.PATH)
	if not body:
		body=bottle.mesh.duplicate()
		var tape=Spring.resin(Color("b35e2a"),.68)
		var stripe=Spring.resin(Color.WHITE,.48)
		body.surface_set_material(1,tape)
		body.surface_set_material(body.get_surface_count()-1,Spring.resin(Color("cb752d"),.41))
		Spring.section(body,[[29.56,-12,Color("211f23")],[29.56,-8,Color("473832")],
			[29.54,-7,Color("fcdb97")],[29.54,-4,Color("eeb264")]],48,Spring.PLAIN,stripe)
		Spring.section(body,[[29.54,25,Color("f2c57a")],[29.54,29,Color("fff2ce")],
			[29.54,30,Color("392f2c")],[29.54,35,Color("221f28")]],48,Spring.PLAIN,stripe)
		chip=TorusMesh.new()
		chip.inner_radius=.0038; chip.outer_radius=.010
		chip.rings=6; chip.ring_segments=6
		chip.material=Spring.resin(Color("c0a075"),.29)
		chip.material.metallic=.67
	bottle.mesh=body
	Spring.level(holder,0.)
	for i in 2:
		var nut=MeshInstance3D.new(); nut.mesh=chip
		nut.name="Nut"+str(i)
		nut.position=Vector3(.009 if i else -.011,-.079,.01 if i else -.009)
		nut.rotation=Vector3(.74-i*1.54,i*.4,1.2)
		bottle.add_child(nut)
	return holder

static func clatter() -> AudioStreamWAV:
	# Short PET knock, then two loose pieces hit the wall at different
	# speeds. Seeded locally so an impact cannot change the story seed.
	var rng=RandomNumberGenerator.new()
	rng.seed=71182
	var mix=PackedFloat32Array()
	mix.resize(14700)
	for pair in [[0,.72],[162,.44],[490,.27],[820,.21],[3280,.36],[3487,.28],[4112,.17],[5921,.21],[6284,.17],[7585,.14],[9050,.072],[10408,.039]]:
		var ring=rng.randf_range(.85,1.17)
		var fast=pair[0]!=0
		var tone=1. if fast else .53
		var envelope=1.
		for i in 2760:
			var t=i*ring*tone
			var fizz=rng.randf_range(-.38,.38)
			var click=.29*sin(t*.62)+.24*sin(t*1.047)+.19*sin(t*.148)
			var impulse=(fizz+click)*envelope+.24*sin(t*.21)*sqrt(envelope)
			mix[pair[0]+i]+=impulse*pair[1]
			envelope*=.993 if fast else .997
	var pcm=PackedByteArray()
	pcm.resize(2*mix.size())
	for i in mix.size(): pcm.encode_s16(2*i,int(31500*clampf(mix[i],-.98,.98)))
	var stream=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS; stream.mix_rate=24000; stream.data=pcm
	return stream

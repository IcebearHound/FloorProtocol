extends SceneTree
## Art/inspection fixture, independent of the player's inventory or save.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Icons=Catalog.Icons
const Inspector=preload("res://scripts/campaign/pack_inspector.gd")
class Fixture extends Node:
	var game={"world":{"library":preload("res://scripts/asset_library.gd").new()}}
	var public={"five_day":{"world":{"preparation":{"backup_seconds":1200}}}}

var errors=[]
var folder=""

func _initialize():
	call_deferred("exercise")

func verify(ok: bool,what: String):
	if not ok:
		errors.append(what); print("FAIL ",what)

func capture(tag: String):
	if DisplayServer.get_name()=="headless": return
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	if folder.is_empty(): return
	var shot=root.get_texture().get_image()
	verify(shot.save_png(folder.path_join(tag+".png"))==OK,tag+" saved")

func exercise():
	folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	root.unfocusable=true; root.size=Vector2i(1280,800)
	var chapter=Fixture.new(); root.add_child(chapter)
	var matte=ColorRect.new(); matte.color=Color("141c1e"); matte.size=root.size; root.add_child(matte)
	var ids={}
	for i in Icons.FIELD_IDS.size():
		var key=Icons.FIELD_IDS[i]
		var cut=Catalog.ui_icon(key)
		verify(is_instance_valid(cut) and cut==Icons.texture(key),key+" resolves to the same art in both inventories")
		if not cut: continue
		var signature=cut.resource_path
		if cut is AtlasTexture:
			signature=cut.atlas.resource_path+str(cut.region)
			verify(Rect2(Vector2.ZERO,cut.atlas.get_size()).encloses(cut.region) and cut.filter_clip and cut.get_width()==cut.get_height(),key+" has a valid clipped square")
		verify(signature.begins_with("res://assets/fieldwork/") and not ids.has(signature),key+" unique illustration")
		ids[signature]=key
		var slot=TextureRect.new()
		slot.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		slot.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		slot.texture=cut; slot.position=Vector2(15+(i%8)*86,14+floorf(i/8.)*96)
		slot.size=Vector2(75,75); root.add_child(slot)
	for alias in Icons.FIELD_ART_ALIASES:
		verify(Catalog.ui_icon(alias)==Catalog.ui_icon(Icons.FIELD_ART_ALIASES[alias]),alias+" preserves icon identity")
	verify(Catalog.ui_icon("npc_302_key")==Catalog.ui_icon("resident_key"),"tenant keys use the apartment artwork")
	var inspect=Inspector.new()
	inspect.size=Vector2(540,464); inspect.position=Vector2(715,158); root.add_child(inspect)
	for key in ["portable_power","repair_stock","flashlight","water"]:
		inspect.examine(chapter,key,Catalog.ui_icon(key))
		verify(inspect.rig!=null,key+" opens in the real 3D inspector")
		if key=="portable_power":
			var housing=inspect.rig.get_child(0)
			var counter=preload("res://scripts/campaign/five_day_assets.gd").instantiate(key)
			verify(housing.get_node("BatteryHousing").mesh==counter.get_node("BatteryHousing").mesh,"counter and inspector share the same power station")
			verify(housing.get_node("Charge").text=="100%" and counter.get_node("Charge").text=="0%","per-device display, no shared charge mutation")
			counter.free()
			await capture("supply")
			chapter.public.five_day.world.preparation.backup_seconds=180
			inspect.update_power(chapter)
			verify(housing.get_node("Charge").text=="15%" and housing.get_node("Charge").modulate==Color("ffc764"),"visible charge falls to amber without reselecting")
			await capture("low")
		if key=="repair_stock":
			var kit=inspect.rig.get_node("SpringKit")
			var span=kit.get_aabb().size
			verify(absf(span.x-.164)<.003 and absf(span.y-.08)<.003 and span.z<.052,"bent plate remains in palm space")
		await capture(key)
	print("FIELD_CABINET ids=",ids.size()," failed=",errors.size())
	quit(0 if errors.is_empty() else 1)

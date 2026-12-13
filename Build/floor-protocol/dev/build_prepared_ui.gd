extends SceneTree
const Portrait=preload("res://scripts/campaign/person_portrait.gd")
const Phone=preload("res://scripts/campaign/phone_device.gd")
func _initialize(): call_deferred("run")
func run():
	var handset_only="--handset-only" in OS.get_cmdline_user_args()
	if not handset_only and DisplayServer.get_name()=="headless": push_error("Portrait baking requires GPU rendering"); quit(1); return
	if not handset_only:
		root.unfocusable=true; root.position=Vector2i(-32000,-32000); root.mode=Window.MODE_WINDOWED
	DirAccess.make_dir_recursive_absolute("res://assets/prepared")
	var handset=Node3D.new(); handset.name="HandsetBody"; Phone.generate_handset(handset)
	preload("res://scripts/campaign/offline_preparation.gd").own(handset,handset)
	var packed=PackedScene.new(); assert(packed.pack(handset)==OK)
	if ResourceSaver.save(packed,Phone.HANDSET,ResourceSaver.FLAG_COMPRESS)!=OK: quit(1); return
	handset.free()
	if handset_only:
		print("PREPARED_HANDSET ",Phone.HANDSET)
		quit(0); return
	var data=preload("res://scripts/campaign/offline_preparation_data.gd").new()
	var skins=preload("res://scripts/campaign/residential_cast.gd").SKINS.duplicate()
	skins.append_array(["cast/psx/Character_08","cast/psx/Character_17_Police","cast/psx/Character_25_Doctor","cast/psx/Character_18_Police"])
	for skin in skins:
		var parent=Control.new(); root.add_child(parent)
		var card=Portrait.add_live(parent,skin,132)
		if card is TextureRect:
			data.steps[skin]=card.texture; parent.free(); continue
		var viewport=card.get_child(0) as SubViewport
		if not viewport: push_error("Expected a rendered portrait: "+skin); quit(1); return
		await process_frame; await RenderingServer.frame_post_draw
		viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
		await process_frame; await RenderingServer.frame_post_draw
		var image=viewport.get_texture().get_image()
		if image.is_empty(): push_error("Empty portrait: "+skin); quit(1); return
		data.steps[skin]=ImageTexture.create_from_image(image)
		parent.free(); await process_frame
	var error=ResourceSaver.save(data,Portrait.PORTRAITS,ResourceSaver.FLAG_COMPRESS)
	print("PREPARED_UI portraits=",data.steps.size()," handset=",Phone.HANDSET," result=",error)
	quit(0 if error==OK else 1)

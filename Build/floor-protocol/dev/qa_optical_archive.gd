extends SceneTree
const Archive=preload("res://dev/optical_archive_observer.gd")
class Availability extends RefCounted:
	static func cameras_online(view): return view.online
	static func camera_online(view,key): return view.online and view.channels.get(key,true)
class Context extends RefCounted:
	const Household=Availability
	var active=false
	var map_kind="home"
	var paused=false
	var failure=false
	var public={"total_time":1.1,"clock":61.0,"day":2,"stage":"home","online":true,"channels":{}}
	var optical_views={}
	var optical_samples={}
	var channel="entry"
	var modal_key="monitor"
	var five_day:
		get: return self
	var preparation:
		get: return self
	var surveillance:
		get: return self
	var projected=Rect2(.12,.3,.2,.45)
	func targets(_f,_key): return {"group_0":projected}
	func label(text: String,size: int):
		var node=Label.new(); node.text=text; node.add_theme_font_size_override("font_size",size); return node
class UnsupportedView extends RefCounted:
	var texture: Texture2D
	var transparent_bg=false
	func get_texture(): return texture
var checks=0
var failures=[]
var c=Context.new()
var archive
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); print("FAIL ",label)
func viewport_fixture() -> SubViewport:
	var viewport=SubViewport.new(); viewport.size=Vector2i(64,48); viewport.disable_3d=true; viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(viewport)
	for entry in [[Rect2(0,0,32,48),Color(.8,.1,.2)],[Rect2(32,0,32,24),Color(.1,.7,.3)],[Rect2(32,24,32,24),Color(.1,.2,.9)]]:
		var rect=ColorRect.new(); rect.position=entry[0].position; rect.size=entry[0].size; rect.color=entry[1]; viewport.add_child(rect)
	return viewport
func settle_pending():
	var started=Time.get_ticks_msec()
	while not archive._readback_pending.is_empty() and Time.get_ticks_msec()-started<5000: await process_frame
	check(archive._readback_pending.is_empty(),"bounded native request completes")
func sample(time: float):
	c.public.total_time=time; c.public.clock=time+60; c.optical_samples.entry=time
	archive.note_sample("entry",c.public)
	archive.capture(); await settle_pending()
func run():
	var tag=OS.get_environment("FLOOR_PROTOCOL_ARCHIVE_QA_TAG")
	if tag.is_empty(): tag="production-r1"
	var output="E:/GameDevelop/Tools/game/diagnostics/foreground-20261025/optical-archive-"+tag+".json"
	if FileAccess.file_exists(output): push_error("Preserve archive evidence"); quit(1); return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps=0
	archive=Archive.new(); archive.chapter=c; root.add_child(archive)
	c.optical_views.entry=viewport_fixture(); c.optical_samples.entry=c.public.total_time
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	var reference=c.optical_views.entry.get_texture().get_image(); reference.resize(320,180,Image.INTERPOLATE_BILINEAR)
	c.active=true; var native_async=RenderingServer.get_rendering_device()!=null
	c.public.five_day={"event":"D4-01"}
	var original=c.projected
	archive.note_sample("entry",c.public)
	c.projected=Rect2(.73,.2,.14,.33)
	c.public.erase("five_day")
	archive.capture()
	if native_async: check(archive._readback_pending.size()==1 and archive.frames.is_empty(),"request reserves one channel without fabricating an early frame")
	for repeat in 32: archive.capture()
	await settle_pending()
	check(archive.frames.entry.size()==1,"in-flight channel cannot queue duplicate frames")
	check(archive.frames.entry[0].targets.group_0==original and archive.frames.entry[0].beat=="D4-01","delayed readback keeps the person's bounds and story beat at exposure time")
	check(archive.frames.entry[0].image.get_data()==reference.get_data(),"stored resized optical frame equals the exact original native pixels")
	check(archive.frames.entry[0].story_day==2 and archive.frames.entry[0].story_clock=="08:01" and archive.frames.entry[0].total==1.1,"original frame day/clock/request time are retained")
	archive.capture(); await process_frame
	check(archive.frames.entry.size()==1,"same source sample does not create another history frame")
	# Leave the live monitor 0.65 s after a real recording. A later frame
	# must not make that stale sub-second image eligible for the archive.
	c.public.total_time=1.75; c.optical_samples.entry=1.75
	archive.note_sample("entry",c.public)
	c.public.total_time=2.16
	archive.capture(); await settle_pending()
	check(archive.frames.entry.size()==1,"closing live never commits the last sub-second frame with no stamp")
	c.public.total_time=2.2; c.optical_samples.entry=2.2; archive.capture()
	var held_job=archive._readback_pending.get("entry",{}).get("job")
	archive.clear(); c.active=false
	for frame in 10: await process_frame
	check(archive.frames.is_empty() and archive.sample_at.is_empty(),"clear invalidates late native completion without resurrecting history")
	if native_async: check(archive.discarded>=1,"retained native callback is explicitly rejected after clear")
	held_job=null
	c.active=true; await sample(3.3)
	c.public.total_time=4.4; c.optical_samples.entry=4.4; archive.capture()
	held_job=archive._readback_pending.get("entry",{}).get("job")
	var old=c.optical_views.entry; c.optical_views.erase("entry"); c.optical_samples.erase("entry"); archive.remove_channel("entry"); old.free()
	c.optical_views.entry=viewport_fixture(); c.optical_samples.entry=5.5; c.public.total_time=5.5
	await RenderingServer.frame_post_draw; await settle_pending()
	check(archive.frames.has("entry") and archive.frames.entry.size()==1 and archive.frames.entry[0].total==5.5,"remove/reinstall of the same channel rejects the previous request")
	if native_async: check(archive.discarded>=2,"same-key reinstall rejects an older retained request token")
	held_job=null
	archive.clear()
	for index in 61: await sample(10.0+index*1.01)
	check(archive.frames.entry.size()==60,"real GPU samples retain the original sixty-frame rolling limit")
	check(archive.frames.entry[0].total>10 and archive.frames.entry[-1].total>archive.frames.entry[0].total,"rolling history stays chronological and evicts its oldest real sample")
	archive.selected=8; await sample(72.0)
	check(archive.selected==7,"rolling eviction shifts the selected original historical frame by one")
	c.public.total_time=74; c.public.clock=134; c.optical_samples.entry=74
	archive.note_sample("entry",c.public)
	archive.capture()
	c.public.total_time=99; c.public.day=3; c.public.clock=780; c.paused=true
	await settle_pending()
	var last_frame=archive.frames.entry[-1]
	check(last_frame.total==74 and last_frame.story_day==2 and last_frame.story_clock=="08:02","late completion retains the request's story day and clock")
	c.paused=false; var count=archive.frames.entry.size(); var submitted=archive.submitted
	c.public.online=false; c.public.total_time=100; c.optical_samples.entry=100; archive.capture(); await process_frame
	check(archive.frames.entry.size()==count and archive.submitted==submitted,"offline cameras keep existing history without requesting new images")
	c.public.online=true; c.public.channels.entry=false; archive.capture(); await process_frame
	check(archive.submitted==submitted,"per-channel outage also prevents new requests")
	c.public.channels.entry=true
	# An unsupported single-channel texture must switch to the original readback.
	c.public.channels.entry=false; var unusual=UnsupportedView.new(); var grey=Image.create_empty(64,48,false,Image.FORMAT_L8); grey.fill(Color(.4,.4,.4))
	unusual.texture=ImageTexture.create_from_image(grey); c.optical_views.unsupported=unusual; c.optical_samples.unsupported=110; c.public.total_time=110
	archive.capture(); await settle_pending(); await RenderingServer.frame_post_draw
	check(archive.frames.has("unsupported") and archive.synchronous>0,"unsupported native format falls back to original synchronous capture")
	var grey_reference=unusual.texture.get_image(); grey_reference.resize(320,180,Image.INTERPOLATE_BILINEAR)
	check(archive.frames.unsupported[0].image.get_data()==grey_reference.get_data(),"unsupported-format fallback preserves the original optical pixels")
	c.optical_views.erase("unsupported"); c.optical_samples.erase("unsupported"); archive.remove_channel("unsupported"); c.public.channels.entry=true; c.paused=true
	var panel=VBoxContainer.new(); root.add_child(panel); var feed=TextureRect.new(); panel.add_child(feed); archive.build(panel,feed)
	archive.selected=3; archive.refresh()
	check("第 2 天 08:01" in archive.caption.text,"replay shows the original story clock after midnight")
	check(feed.texture is ImageTexture and archive.shown_image==archive.frames.entry[3].image,"native replay displays the selected frozen real frame")
	var image=archive.shown; archive.refresh()
	check(archive.shown==image,"unchanged replay frame reuses its existing texture")
	archive.selected=-1; archive.refresh()
	check(feed.texture==c.optical_views.entry.get_texture(),"return to live restores the original viewport texture")
	archive.clear(); check(feed.texture==null and not archive.slider.editable,"clear resets live/replay controls and releases displayed history")
	# Removing a still-live archive from the tree must cancel old tickets too.
	c.paused=false; c.public.total_time=120; c.optical_samples.entry=120; archive.capture()
	held_job=archive._readback_pending.get("entry",{}).get("job")
	root.remove_child(archive)
	check(not RenderingServer.frame_post_draw.is_connected(archive.capture),"exiting the scene disconnects the native capture callback")
	c.active=false
	for frame in 10: await process_frame
	check(archive._readback_pending.is_empty() and archive.sample_at.get("entry",-1)!=120 if native_async else archive._readback_pending.is_empty(),"tree exit invalidates pending native delivery on a still-live archive")
	held_job=null
	if not native_async: check(archive.synchronous>0 and archive.submitted==0,"non-RD renderer retains the original synchronous capture fallback")
	var result={"checks":checks,"failures":failures,"renderer":RenderingServer.get_current_rendering_method(),"submitted":archive.submitted,"completed":archive.completed,"discarded":archive.discarded,"synchronous":archive.synchronous,"scope":"Production archive methods with development-only counters on native GPU viewport pixels. Covers bounded/duplicate requests, exact resized pixels, request timestamps, clear, channel removal/reinstall, sixty real samples, selected eviction, outage, replay/live and native renderer fallback. Availability is a fixture facade; not actual game policy, network or performance certification."}
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(result,"\t")); print("OPTICAL_ARCHIVE_QA ",JSON.stringify(result))
	c.active=false; archive.clear(); for frame in 10: await process_frame
	for view in c.optical_views.values():
		if view is Node: view.free()
	archive.free(); panel.free(); quit(0 if failures.is_empty() else 1)

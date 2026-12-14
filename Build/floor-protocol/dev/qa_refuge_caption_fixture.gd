extends SceneTree
## Exact approved cue selection and actual Label layout in independent viewports.
## 44px is an accessibility stress case; production uses 22px.
const Radio=preload("res://scripts/campaign/five_day_refuge_radio.gd")
const Media=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast.gd")
var checks=0
var failures=[]
var cases=[]
var output="res://qa/oct8-refuge-caption-fixture.json"
func _initialize(): run.call_deferred()
func check(ok: bool,title: String):
	checks+=1
	if not ok: failures.append(title)
	print("REFUGE_CAPTION ","PASS " if ok else "FAIL ",title)
func frames():
	for i in 3: await process_frame
func run():
	if not OS.get_environment("FLOOR_PROTOCOL_CAPTION_RESULT").is_empty(): output=OS.get_environment("FLOOR_PROTOCOL_CAPTION_RESULT")
	var codes=Media.codes()
	for pair in [["wire","night"],["correction","correction"]]:
		var cues=Media.manifest().clips[pair[1]].cues
		check(Radio.subtitle_sentence(pair[0],0,codes).is_empty(),"opening silence has no premature phrase: "+pair[0])
		for i in cues.size():
			var cue=cues[i]; var midpoint=(float(cue[0])+float(cue[1]))*.5
			check(Radio.subtitle_sentence(pair[0],midpoint,codes)==str(cue[2]),"exact original cue at speech midpoint: %s/%d"%[pair[0],i+1])
			check(Radio.subtitle_sentence(pair[0],float(cue[0]),codes)==str(cue[2]),"exact cue begins at supplied onset: %s/%d"%[pair[0],i+1])
			check(Radio.subtitle_sentence(pair[0],float(cue[1])-.00001,codes)==str(cue[2]),"complete phrase stays until supplied boundary: %s/%d"%[pair[0],i+1])
			if i+1<cues.size() and absf(float(cue[1])-float(cues[i+1][0]))<.000001:
				check(Radio.subtitle_sentence(pair[0],float(cues[i+1][0]),codes)==str(cues[i+1][2]),"shared boundary switches once: %s/%d"%[pair[0],i+1])
		check(Radio.subtitle_sentence(pair[0],Media.duration(pair[1]),codes).is_empty(),"tail after last spoken phrase is clear: "+pair[0])
	for spec in [[819,512,22],[1280,800,22],[819,512,44],[1280,800,44]]:
		var view=SubViewport.new(); view.name="RadioCaption_%d_%d"%[spec[0],spec[2]]; view.size=Vector2i(spec[0],spec[1]); view.disable_3d=true; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
		var background=ColorRect.new(); background.color=Color("23332c"); background.size=Vector2(spec[0],spec[1]); view.add_child(background)
		var strip=preload("res://scripts/campaign/refuge_signal.gd").new()
		strip.install(view)
		var label=strip.words
		label.add_theme_font_size_override("font_size",spec[2])
		var name="%dx%d-font%d"%[spec[0],spec[1],spec[2]]; var rows=[]; var worst={}; var worst_height=0.0
		for kind in ["wire","correction"]:
			var clip="night" if kind=="wire" else "correction"
			for cue in Media.manifest().clips[clip].cues:
				var text=Radio.subtitle_sentence(kind,(float(cue[0])+float(cue[1]))*.5,codes)
				strip.listen(kind,codes,text,.42); await frames()
				check(strip.visible and label.get_line_count()==label.get_visible_line_count(),"every subtitle line remains visible: "+name+" / "+text)
				check(Rect2(Vector2.ZERO,view.size).encloses(strip.get_rect()) and Rect2(Vector2.ZERO,strip.size).encloses(label.get_rect()) and strip.source.get_rect().end.x<strip.size.x-88,"caption bounds fit actual viewport: "+name+" / "+text)
				var metadata=strip.source.text=="楼内有线" and strip.clock==Film.wire_time(codes) if kind=="wire" else codes.frequency in strip.source.text and codes.update in strip.source.text and strip.clock==Film.correction_time(codes)
				check(label.text==text and metadata,"source, channel, time and whole original phrase preserved: "+name+" / "+text)
				rows.append({"kind":kind,"cue":cue,"size":[label.size.x,label.size.y],"lines":label.get_line_count(),"visible_lines":label.get_visible_line_count(),"bottom":label.position.y+label.size.y})
				if label.size.y>worst_height: worst={"kind":kind,"text":text}; worst_height=label.size.y
		strip.listen(worst.kind,codes,worst.text,.48); await frames()
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			var path=output.get_basename()+"-"+name+".png"
			check(view.get_texture().get_image().save_png(path)==OK,"actual subtitle viewport saved: "+name)
		cases.append({"viewport":[spec[0],spec[1]],"font_size":spec[2],"rows":rows,"largest_height":worst_height})
		strip.listen("wire",codes,"",.58)
		check(not strip.visible,"silent gap leaves no speaker plate")
		view.queue_free(); await process_frame
	var result={"checks":checks,"failures":failures,"cases":cases,"engine":Engine.get_version_info(),"scope":"Exact supplied cue and actual Label/SubViewport layout fixture; shared clocks, receipt ownership, audibility and main-world listening need separate native route validation"}
	var f=FileAccess.open(output,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(result,"\t")); f.close()
	else: check(false,"result file opens: "+output)
	print("REFUGE_CAPTION_RESULT checks=",checks," failures=",failures.size()," output=",output)
	quit(0 if failures.is_empty() else 1)

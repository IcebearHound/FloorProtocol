extends SceneTree
## Exercise the two real album writers without a viewport or a player save.
const Camera=preload("res://scripts/campaign/phone_camera.gd")
const Services=preload("res://scripts/campaign/phone_services.gd")
const Print=preload("res://scripts/campaign/repair_exposure.gd")
var checks=0
var failures=0

class Booth extends Node3D:
	var c
	var game
	var handbook
	var boot_generation=1
	var public={"day":3,"evidence_album":"print-test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]}
	var sensor=Camera.new()
	var panel=Control.new()
	func _ready():
		c=self
		handbook={"phone":self}
		game={"local_player":self,"sound":self}
		var sheet=Control.new()
		add_child(sheet); sheet.add_child(panel)
		sensor.phone=self; add_child(sensor)
	func prepare_camera(_chapter): return sensor
	func story_time(): return "21:00" if public.day==3 else "07:00"
	func effect(_key,_gain,_pitch): pass

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize(): run.call_deferred()

func run():
	var folder=DirAccess.create_temp("print-record")
	var phone=Booth.new(); root.add_child(phone)
	var camera=phone.sensor
	var service=Services.new(); service.c=phone; root.add_child(service)
	service.album=folder.get_current_dir()
	var image=Image.create(120,72,false,Image.FORMAT_RGB8)
	image.fill(Color.BLUE)
	phone.position=Vector3(1,2,3)
	service.queue_photo(image,[Print.REAR],Print.REAR)
	var receipt=service.negatives.front().printout
	check(receipt.developing and camera.photos.is_empty() and is_instance_valid(service.photo(Print.REAR)),"immediate preview before confirmation")
	phone.public.day=4; phone.position=Vector3.ZERO
	camera.storage() # An immediate press of G joins the queued print.
	check(not receipt.developing and receipt.warning.is_empty() and camera.photos.size()==1,"camera sees complete print")
	var photo=camera.photos.front()
	check(photo.day==3 and photo.time=="21:00" and photo.position==[1.,2.,3.] and photo.lens==Print.LABELS[Print.REAR],"shutter position, day, time and label")
	check(camera.delete_photo(photo.file) and not FileAccess.file_exists(camera.album+"/"+photo.file) and is_instance_valid(service.photo(Print.REAR)),"deletion keeps independent evidence")
	check(camera.store_picture(image,"前置",true,1.5,[7])=="" and camera.photos.front().frame==[7] and camera.photos.front().thermal and camera.photos.front().zoom==1.5,"normal shutter still records metadata")
	# Force the name collision that a shutter and a print in the same
	# millisecond can produce. Only this fixture's private album is used.
	var original=camera.photos.front()
	var twin=original.duplicate(true)
	var red=image.duplicate()
	red.fill(Color.RED)
	check(camera.store_print(twin,red.save_png_to_buffer())=="" and camera.photos.size()==2 and twin.file!=original.file,"a colliding print gets its own name")
	check(Image.load_from_file(camera.album.path_join(original.file)).get_pixel(0,0)==Color.BLUE and Image.load_from_file(camera.album.path_join(twin.file)).get_pixel(0,0)==Color.RED,"the two files keep their own pixels")
	check(camera.delete_photo(twin.file) and camera.selected==original.file and FileAccess.file_exists(camera.album.path_join(original.file)),"deleting the print preserves the original")

	var old_album=camera.album
	service.queue_photo(image,[Print.GARAGE],Print.GARAGE)
	phone.public.evidence_album+="-next"
	check(not camera.delete_photo(original.file),"a save switch rejects the old album's pending deletion")
	camera.storage()
	var saved=JSON.parse_string(FileAccess.get_file_as_string(old_album+"/album.json"))
	check(saved is Array and saved.size()==2 and saved.front().lens==Print.LABELS[Print.GARAGE] and camera.photos.is_empty(),"new album never receives previous print")
	camera.photos.resize(60)
	image.fill(Color.RED)
	service.queue_photo(image,[Print.REAR],Print.REAR)
	receipt=service.negatives.front().printout
	service.collect_photos(true)
	check(camera.photos.size()==60 and receipt.warning.contains("已满") and Image.load_from_file(service.photos[Print.REAR].path).get_pixel(0,0)==Color.RED,"full roll preserves evidence and reports it")
	camera.photos.clear()

	service.queue_photo(image,[Print.GARAGE],Print.GARAGE)
	var last_album=camera.album
	camera.free() # The sensor may leave the tree before the services node.
	check(service.negatives.is_empty() and FileAccess.file_exists(last_album+"/album.json"),"camera teardown commits the pending print")
	service.free(); phone.free()
	print("PRINT_ROLL ",checks," checks ",failures," failures")
	quit(0 if not failures else 1)

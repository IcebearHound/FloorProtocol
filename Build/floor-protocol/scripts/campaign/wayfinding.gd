extends RefCounted
## One set of stencils, from the street signs down to the phone and the dial.
## White masks keep the artwork legible on paper, glass and the cyanotype.
const PATHS={
	"motors":"M3 12l3-6q.5-1 2-1h8q1.5 0 2 1l3 6v7h-3v-2H6v2H3zM3 12h18M6 14.5h2M16 14.5h2",
	"home":"M2 11 12 3l10 8M5 10v11h5v-7h4v7h5V10",
	"apartment":"M3 21h18M5 20V4h14v16M9 8h1m4 0h1M9 12h1m4 0h1M10 21v-5h4v5",
	"old_house":"M2 11 12 3l10 8M5 10v11h14V10M9 12l6 6m0-6-6 6",
	"park":"M12 21v-9m-4 9h8M7 16a5 5 0 0 1-1-9 6.2 6.2 0 0 1 12 0 5 5 0 0 1-1 9M12 15l4-4",
	"tools":"M14 4a6 6 0 0 0-6 8l-5 5a2.8 2.8 0 0 0 4 4l5-5a6 6 0 0 0 8-7l-4 4-5-5z",
	"water":"M12 2Q4 12 5 15a7 7 0 0 0 14 0Q20 12 12 2ZM9 14q0 3 3 3",
	"guard":"M12 2 4 5v7q0 6 8 10 8-4 8-10V5zM8 11l3 3 5-6",
	"medical":"M9 3h6v6h6v6h-6v6H9v-6H3V9h6z",
	"fuel":"M2 21h13M4 20V4q0-1 1-1h7q1 0 1 1v16M5 10h7m2 2h1q2 0 2 3v1a2 2 0 0 0 4 0V8l-4-4m2 3v3h2",
	"meal":"M4 3v6q0 3 4 3t4-3V3M8 3v18M20 21V3q-5 2-5 11h5",
	"laundry":"M4 3h16v18H4zM5 8h14M8 5.5h1M16 14a4 4 0 1 1-8 0 4 4 0 0 1 8 0",
	"shop":"M3 10l2-7h14l2 7q-2 4-6 1-3 3-6 0-4 3-6-1M5 13v8h14v-8M10 21v-5h4v5",
	"pizza":"M3 5q9-5 18 0l-9 17zM5 9q7-4 14 0M10 11h.3m3.6 2h.3",
	"parcel":"M3 7l9-5 9 5v10l-9 5-9-5zM3 7l9 5 9-5m-9 5v10M8 4l9 5v4",
	"camp":"M12 5 2 20h20zM10 2l2 3 2-3M8 20l4-7 4 7",
	"bus":"M5 18V6q0-3 3-3h8q3 0 3 3v12zM5 7h14M5 13h14M8 16h.1M16 16h.1M7 19v2m10-2v2",
	"metro":"M5 14V7q0-4 7-4t7 4v7q0 3-3 3H8q-3 0-3-3ZM6 11h12M12 4v7M8 14h.2m7.6 0h.2M8 17l-4 5m12-5 4 5M7 20h10",
	"gate":"M3 21V7h18v14M7 21V8m10 13V8M2 4h20M12 20V12m-3 3 3-3 3 3",
	"payment":"M2 5h20v14H2zM2 10h20M6 15h3",
	"ladder":"M6 2v20M18 2v20M6 5h12M6 10h12M6 15h12M6 20h12",
	"stairs":"M3 20h6v-5h6v-5h6V5M4 12l7-8M5 4h6v6",
	"hatch":"M2 15h20v5H2zM4 14 16 3M11 4l2-2M12 17.5h1",
	"lift":"M4 21V3h16v18zM8.5 15V8m-2 2 2-2 2 2m5-2v7m-2-2 2 2 2-2",
	"power":"M14 2 4 14h7l-1 8L20 10h-7z",
	"bed":"M3 5v15m0-4h18v4m0-5v-3q0-2-3-2h-6v6M9 11a2 2 0 1 1-4 0 2 2 0 0 1 4 0",
	"phone":"M4 4l4-1 3 6-3 2q2 4 5 5l2-3 6 3-1 4Q16 24 8 16 0 8 4 4Z",
	"cctv":"M3 9 6 3l15 5-3 7zM18 9l-2 5M4 21v-6m0 3h5l3-6",
	"sensor":"M3 12h4l3-8 4 16 3-8h4",
	"alarm":"M3 20h18M6 17v-5a6 6 0 0 1 12 0v5zM12 2v1M3 4l2 2m16-2-2 2M10 14v-2q0-2 2-2",
	"robot":"M4 8h16v11H4zM12 8V3m-1 0h2M8 12v2m8-2v2M2 12v3m20-3v3",
	"dog":"M12 12c-4 0-9 8-5 9l5-1 5 1c4-1-1-9-5-9zM4 9v2M9 4v3m6-3v3m5 2v2",
	"person":"M16 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0M4 21q0-7 8-7t8 7",
	"register":"M8 5H4v16h16V5h-4M8 3h8v5H8zM8 14l3 3 5-6",
	"archive":"M3 5h7l2 3h9v12H3zM8 13h8m-8 3h5",
	"lock":"M5 11h14v10H5zm3 0V7a4 4 0 0 1 8 0v4m-4 4v2",
	"no_entry":"M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M6 12h12",
	"door":"M3 21h18M6 21V3h12v18M14 12h.5",
	"window":"M3 4h18v16H3zM12 4v16M3 11h18",
	"garage":"M2 9l10-6 10 6M4 10h16v11H4zM8 14h8m-8 3h8",
	"pin":"M12 22S4 15 4 10a8 8 0 0 1 16 0q0 5-8 12ZM15 10a3 3 0 1 1-6 0 3 3 0 1 1 6 0",
	"flag":"M5 22V4q4-3 8 0t7 0v10q-4 3-7 0t-8 0",
	"locate":"M20 12a8 8 0 1 1-16 0 8 8 0 0 1 16 0M12 1v6m0 10v6M1 12h6m10 0h6",
	"layers":"M2 8l10-5 10 5-10 5zM2 12l10 5 10-5M2 16l10 5 10-5",
	"search":"M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0M15 15l6 6",
	"fit":"M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6",
	"plus":"M4 12h16M12 4v16", "minus":"M4 12h16",
	"north":"M12 2 4 21l8-5 8 5zM12 3v13",
	"steps":"M4 12C3 10 2 5 5 3c3-2 5 1 5 4l-1 5zM5 15h4v1a2 2 0 0 1-4 0zM15 16l-1-4c0-4 3-7 5-5s2 6 1 9zM15 19h4v1a2 2 0 0 1-4 0z",
	"route":"M8 19a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0m0 0h9a3.5 3.5 0 0 0 0-7H7a3.5 3.5 0 0 1 0-7h13m-3-3 3 3-3 3",
	"arrow":"M2 12h19M13 4l8 8-8 8",
	"radio":"M4 9h16v12H4zM5 9l13-6M8 13h1M8 17h1M18 15a3 3 0 1 1-6 0 3 3 0 1 1 6 0"
}
const GATES={"G-N":"北门","G-E":"东门","G-S":"南门","G-W":"西门"}
const SHAFTS={"access_H_down":"西侧检修井","access_N_down":"北侧检修井","access_P_down":"中心检修井"}
const SITES={
	"ArcMotors":"motors",
	"A01":"apartment","A02":"home","A04":"old_house","A05":"park","A07":"power","A08":"water","A09":"guard",
	"B01":"medical","B02":"fuel","B03":"meal","B04":"laundry","B05":"shop","B06":"pizza","B07":"parcel",
	"B08":"park","B09":"camp","bus_stop":"bus","BoardingHouse":"dog","PottingHouse":"park"
}
const TARGETS={
	"arc_advisor":"motors",
	"records":"guard","parcel_desk":"parcel","hospital_pharmacy":"medical","home_door":"home","transport":"bus",
	"diner":"meal","gas":"fuel","trailers":"camp","pet_keeper":"dog","journal":"archive","phone":"phone",
	"gas_service":"fuel","diner_service":"meal","laundry_service":"laundry","civic_park":"park","civic_water":"water",
	"civic_abandoned":"old_house","civic_security":"guard","hospital_reception":"medical","pump_control":"water",
	"five_gate_breaker":"power","five_gate_crank":"tools","five_gate_rubbing":"archive","five_gate_metro_near":"metro","five_repair_worker":"tools","five_repair_crate":"tools",
	"five_board_latch":"lock","five_board_release":"lock","five_frame_shutter":"garage","five_garage_release":"garage",
	"five_aunt":"person","five_patient":"medical","five_medical_phone":"phone","five_visit_carbon":"medical","five_visit_relay":"phone","five_kitchen_charge":"power",
	"five_alley_panel":"power","five_alley_gate":"gate","five_shop_safe":"route",
	"five_shop_register":"register","five_shop_window":"search","five_fuel_bay":"search",
	"five_camp_gate":"gate","five_camp_track":"gate","five_delivered_parcel":"parcel","five_extra_pickup":"parcel",
	"power_home":"power","spider_dock":"robot","five_fixed_alarm":"alarm","five_camera_console":"cctv",
	"five_evac_train":"metro","five_evac_inside":"metro","five_evac_phone":"phone","five_evac_medic":"medical",
	"five_evac_bridge":"route","five_evac_steps":"stairs","five_hatch":"hatch",
	"reception":"register","campaign_manifest":"register","dossier":"archive","campaign_service":"tools",
	"facility_dense":"archive","facility_hub":"cctv","emf":"sensor",
	"rescue":"person","campaign_neighbor":"person","supply_campaign":"parcel","exit":"lift","transfer_lift":"lift","charge":"power",
	"relay_pump":"water","valve":"water","medical_station":"medical","safe_meal_table":"meal",
	"morning_log":"lock","alarm":"phone","compound_gate":"gate","garage_front":"garage","pipe":"radio","sleep":"bed",
	"safe_room_left":"door","safe_room_right":"door","pizza_entry_0":"pizza","pizza_entry_1":"pizza"
}
const PREFIXES={
	"arc_bay_":"motors",
	"loose_fuse_":"power","loose_tapes_":"radio",
	"pin:":"pin","bed_":"bed","safe_bed_":"bed","door_":"door","camera_":"cctv","person_":"person","metro_":"metro","five_board_":"window",
	"five_fuel_":"fuel","five_clinic_":"medical","five_parcel_":"parcel","five_laundry_":"laundry","five_pizza_":"pizza",
	"five_hatch_":"lock","five_alarm_":"alarm","tape_":"radio","order_":"archive","supply_":"power",
	"five_medical_":"medical","five_care_":"medical","five_frame_":"door","five_camp_":"camp","five_shop_":"shop",
	"five_gate_":"gate","five_bypass_":"power","compound_G-":"gate","lift_":"lift","sewer_storage_":"tools",
	"access_":"ladder","civic_work_hospital_":"medical","civic_work_diner_":"meal","civic_work_laundry_":"laundry",
	"civic_work_abandoned_":"old_house","civic_work_water_":"water","civic_work_gas_":"fuel","civic_work_park_":"park","civic_work_security_":"guard",
	"npc_":"apartment","apartment_":"apartment","job_sorting_":"parcel","job_repair_":"tools","water_":"water"
}
static var masks={}

static func symbol(key: String) -> String:
	if key.begins_with("House"): key=key.get_slice(":",1)
	if TARGETS.has(key): return TARGETS[key]
	if PATHS.has(key): return key
	for prefix in PREFIXES:
		if key.begins_with(prefix): return PREFIXES[prefix]
	return "flag"

static func ink(key: String) -> Color:
	match key:
		"park","camp","medical","motors": return Color("29695e")
		"meal","shop","pizza","fuel","laundry","parcel": return Color("985539")
		"gate","bus","metro","stairs","ladder","lift": return Color("345e85")
		_: return Color("33494e")

static func icon(kind: String) -> Texture2D:
	if not masks.has(kind):
		var svg='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="white" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>'%PATHS[kind]
		var image=Image.new()
		if image.load_svg_from_string(svg)!=OK: return null
		image.generate_mipmaps()
		masks[kind]=ImageTexture.create_from_image(image)
	return masks[kind]

static func stamp(canvas: CanvasItem,at: Vector2,kind: String,side: float,color: Color):
	canvas.draw_texture_rect(icon(kind),Rect2((at-Vector2.ONE*side*.5).round(),Vector2.ONE*side),false,color)

static func decorate(button: Button,kind: String,width: int=20):
	button.icon=icon(kind)
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",width)
	button.add_theme_constant_override("h_separation",6)

static func image(parent: Control,kind: String,side: int,tint: Color) -> TextureRect:
	var mark=TextureRect.new()
	mark.texture=icon(kind); mark.modulate=tint
	mark.custom_minimum_size=Vector2(side,side)
	mark.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(mark)
	return mark

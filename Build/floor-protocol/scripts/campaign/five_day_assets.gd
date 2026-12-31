extends RefCounted
## Indexed local and original authored assets. Anchors/collision belong to world.
const DEFINITIONS={
	"replacement_glass":{"scene":"res://assets/five-day/indexed_originals/replacement_glass.tscn","source":"Existing huaiyin_v6/assets/house/House.fbx::Glass_005; exact actual side-window pane clipping with original vertices/UVs; dev/extract_original_replacement_glass.gd; uses production house_window shader"},
	"fixed_strap":{"scene":"res://assets/five-day/authored/fixed_strap.tscn","source":"Original folded woven band and steel buckle; dev/build_fixed_strap.gd; replaces the unrelated canvas only for the inventory strap"},
	"evac_shallow_water":{"scene":"res://assets/five-day/authored/evac_shallow_water.tscn","source":"Original metre-scale shallow maintenance water plane and translucent material; reuses courtyard water material when available"},
	"glass_footsteps_audio":{"audio":"res://assets/five-day/authored/glass-footsteps.wav","source":"Original synthetic footsteps and restrained glass crunch; dev/build_five_day_glass_foley.py"},
	"hatch_grip":{"scene":"res://assets/five-day/authored/hatch_grip.tscn","source":"Original hollow curled hand model; dev/build_five_day_care_models.gd"},
	"injury_forearm":{"scene":"res://assets/five-day/authored/injury_forearm.tscn","source":"Original first-person forearm, sleeve and wound; dev/build_five_day_care_models.gd"},
	"forearm_dressing":{"scene":"res://assets/five-day/authored/forearm_dressing.tscn","source":"Original six-wrap cuff and sealed pad; binds actual victim forearm"},
	"hatch_trapped_animation":{"scene":"res://assets/five-day/authored/hatch_trapped_animation.tscn","source":"Original rig-relative crouched trapped-arm clip; actor_motion revision 8"},
	"bandage_patient_animation":{"scene":"res://assets/five-day/authored/bandage_patient_animation.tscn","source":"Original rig-relative steady patient clip; actor_motion revision 8"},
	"bandage_helper_animation":{"scene":"res://assets/five-day/authored/bandage_helper_animation.tscn","source":"Original rig-relative caregiver winding clip; actor_motion revision 8"},
	"injured_guard_animation":{"scene":"res://assets/five-day/authored/injured_guard_animation.tscn","source":"Original rig-relative protected forearm idle; actor_motion revision 8"},
	"evac_callback_phone":{"scene":"res://assets/five-day/authored/platform_phone.scn","source":"Original station extension, keypad, bakelite handset and coiled lead; dev/build_platform_phone.gd"},
	"evac_receiver_desk":{"library":"office/desk2_weathered","source":"assets/library/manifest.json; fitted for the original v6 platform verification booth"},
	"evac_water_step":{"audio":"res://assets/five-day/evac-water-step.ogg","source":"Library/RESOURCE_FILES.csv: JDSherbert Footstep Foley SFX Pack FREE / Mono ogg / Footstep (Water - 1).ogg"},
	"evac_wrong_branch_voice":{"audio":"res://assets/five-day/authored/wrong-branch.wav","source":"Original exact-script Mandarin synthesis / original procedural foley; speech-plan.json, dev/build_five_day_audio.py, dev/build_five_day_speech.ps1"},
	"evac_drip_audio":{"audio":"res://assets/five-day/authored/evac-drips.wav","source":"Original exact-script Mandarin synthesis / original procedural foley; speech-plan.json, dev/build_five_day_audio.py, dev/build_five_day_speech.ps1"},
	"hatch_final_pin":{"scene":"res://assets/five-day/authored/hatch_final_pin.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"medical_flashlight":{"library":"exploration/Flashlight","source":"Library index + assets/library/manifest.json; fixed at clean medical surface"},
	"medical_blanket":{"scene":"res://assets/five-day/authored/medical_blanket.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"wired_speaker":{"scene":"res://assets/five-day/wired-speaker.glb","source":"Library/AssetPack/Scene/PSX Computer asset pack/glb/speaker.glb; RESOURCE_FILES.csv indexed one-mesh wired speaker"},
	"refuge_stop_mount":{"scene":"res://assets/five-day/authored/refuge_stop_mount.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"hatch_brace_pipe":{"library":"urban/pipe","source":"Existing indexed assets/library/urban/pipe.glb; reviewed in qa/five-day-hatch-bar-sources.png and fitted as optional metal brace"},
	"guide_carriage":{"scene":"res://assets/five-day/authored/guide_carriage.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"well_toolbox":{"scene":"res://assets/five-day/house-toolbox-0.glb","source":"Library/AssetPack/Scene/House/Models/House.fbx::Toolbox, original Toolbox.png material; exported from existing huaiyin-map-v6 import"},
	"well_nearfield_voice":{"audio":"res://assets/five-day/authored/well-call.wav","source":"Original exact-script Mandarin synthesis / original procedural foley; speech-plan.json, dev/build_five_day_audio.py, dev/build_five_day_speech.ps1"},
	"well_cough_audio":{"audio":"res://assets/five-day/authored/well-cough.wav","source":"Original exact-script Mandarin synthesis / original procedural foley; speech-plan.json, dev/build_five_day_audio.py, dev/build_five_day_speech.ps1"},
	"bypass_module":{"scene":"res://assets/five-day/authored/bypass_module.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"maintenance_plate":{"scene":"res://assets/five-day/authored/maintenance_plate.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"fixed_alarm":{"scene":"res://assets/five-day/alarm-beacon.tscn","source":"User supplied OIP-C.webp (lit state); cylindrical beacon with source-photo UV regions and shader-derived dark state","height":.21,"diameter":.18},
	"spiderbot_wreck_shell":{"scene":"res://assets/five-day/authored/spiderbot_wreck_shell.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"spiderbot_motor_audio":{"audio":"res://assets/five-day/authored/motor-fault.wav","source":"Original exact-script Mandarin synthesis / original procedural foley; speech-plan.json, dev/build_five_day_audio.py, dev/build_five_day_speech.ps1"},
	"community_vest":{"scene":"res://assets/five-day/authored/community_vest.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"visitor_clipboard":{"scene":"res://assets/five-day/authored/visitor_clipboard.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"chicken_blood":{"scene":"res://assets/five-day/authored/chicken_blood.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"loose_feathers":{"scene":"res://assets/five-day/authored/loose_feathers.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"inner_door_latch":{"scene":"res://assets/five-day/authored/inner_door_latch.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"garage_inner_stop":{"scene":"res://assets/five-day/authored/garage_inner_stop.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"frame_bolt":{"scene":"res://assets/five-day/bolt.glb","source":"Library/AssetPack/Scene/StreetSigns/FBX/Bolt.fbx; TheLoafbrr (README attribution)"},
	"garage_lock_cover":{"scene":"res://assets/five-day/authored/garage_lock_cover.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"pizza":{"scene":"res://assets/five-day/pizza.glb","source":"Library/AssetPack/Mini Market/Comida low poly/Comida low poly.dae::Plane (Pizza.png material)"},
	"lighting_module":{"scene":"res://assets/five-day/authored/lighting_module.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"repair_cover":{"scene":"res://assets/five-day/authored/repair_cover.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"smile_animation":{"scene":"res://assets/five-day/authored/smile_animation.tscn","source":"Original procedural lip deformation / indexed chicken with authored injury movement; dev/build_five_day_motion_assets.gd"},
	"trolley":{"scene":"res://assets/five-day/authored/trolley.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"power_tester":{"scene":"res://assets/five-day/authored/power_tester.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"isolation_grid":{"scene":"res://assets/five-day/metal_gate.scn","source":"Library/AssetPack/Scene/URBAN/Walls & Fences/metal_fence/gate.glb"},
	"canvas":{"scene":"res://assets/five-day/authored/canvas.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"window_board":{"scene":"res://assets/five-day/pallet_plank.glb","source":"Library/AssetPack/Scene/- Classic 64 Asset Pack 0.6/Wood/Wood_Pallet.blend::Pallet.002 loose board; CC0"},
	"door_splinter":{"scene":"res://assets/five-day/door_splinter.glb","source":"RetroWeaponsPack/FX/Meshes/Wallhit_Debris.fbx::Debris01 + Classic64/Wood/Materials/woodchips_01.jpg; source shard scaled for wood impact"},
	"transparent_bag":{"scene":"res://assets/five-day/authored/transparent_bag.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"insulated_box":{"scene":"res://assets/five-day/authored/insulated_box.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"chicken":{"scene":"res://assets/five-day/chicken.scn","source":"Library/AssetPack/character/stylooanimalassetpack/glb/chichen.glb","review":"qa/five-day-asset-candidates.png","height":.43},
	"medical_kit":{"factory":"res://scripts/campaign/field_clinic.gd","source":"Original Huaiyin clinic stock / clinic_badges and clinic_linen","review":"dev/qa_field_clinic.gd","height":.26},
	"sealed_dressing":{"factory":"res://scripts/campaign/field_clinic.gd","source":"Original Huaiyin clinic stock / clinic_badges and clinic_linen","review":"dev/qa_field_clinic.gd","height":.12},
	"radio":{"library":"devices/radio","source":"Library/AssetPack/Object/radio/radio.obj + radio_hires.png","height":.862066},
	"spiderbot":{"library":"neighborhood/spiderbot","source":"Library/AssetPack/character/LowPoly_SpiderBot_Rzenn.fbx","height":.26},
	"train":{"library":"metro/train","source":"Existing Metro_PSX model and metro layout","height":3.6},
	"wheelchair":{"scene":"res://assets/five-day/wheel_chair.scn","source":"Library/AssetPack/Scene/Hospital_assets/hospital.blend::Wheel_chair; extracted from existing hospital.glb","review":"qa/five-day-hospital-lobby.png"},
	"portable_power":{"scene":"res://assets/five-day/authored/portable_power.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"door_wedge":{"scene":"res://assets/five-day/authored/door_wedge.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"router":{"scene":"res://assets/five-day/authored/router.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"pliers":{"scene":"res://assets/five-day/authored/pliers.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"blue_folder":{"scene":"res://assets/five-day/authored/blue_folder.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"bypass_indicator":{"scene":"res://assets/five-day/authored/bypass_indicator.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"hatch_lock":{"scene":"res://assets/five-day/authored/hatch_lock.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"hatch_lock_corroded":{"scene":"res://assets/five-day/authored/hatch_lock_corroded.tscn","source":"Original model authored in dev/build_missing_five_day_models.gd; measured metre-scale low-poly geometry"},
	"blood_chicken_animation":{"scene":"res://assets/five-day/authored/blood_chicken_animation.tscn","source":"Original headless fowl, talons, mantle and gait; campaign/flight_feathers.gd and five_day_chicken_motion.gd"},
	"broadcast_live_voice":{"audio":"res://assets/five-day/broadcast-v19/main-live.ogg","source":"1.3× pitch-preserving edit of the supplied main.wav, shared with main_godot.ogv"},
	"broadcast_voice":{"audio":"res://assets/five-day/broadcast-v19/main.wav","source":"User-approved Build/broadcast-video-v19/main.wav; exact supplied PCM, not regenerated"},
	"broadcast_test_tone":{"audio":"res://assets/five-day/authored/broadcast-test-tone.wav","source":"Original exact-script Mandarin synthesis / original procedural foley; speech-plan.json, dev/build_five_day_audio.py, dev/build_five_day_speech.ps1"},
	"siege_mouth_animation":{"scene":"res://assets/five-day/authored/siege_mouth_animation.tscn","source":"Original procedural lip deformation / indexed chicken with authored injury movement; dev/build_five_day_motion_assets.gd"},
	"safe07_arrival":{"video":"res://assets/five-day/arrival/safe07.ogv","source":"Original onboard film: Tools/game/passenger-film; carriage PA, printed captions and foley"},
	"broadcast_video_master":{"video":"res://assets/five-day/broadcast-v19/main_godot.ogv","source":"v19 main_tv_4x3_subtitled.mp4 at 1.3× without blackout frames; legacy saves retain their original recording"},
	"false_broadcast_video":{"video":"res://assets/five-day/broadcast-v19/night_godot.ogv","source":"User-approved Build/broadcast-video-v19/night_godot.ogv; wired speaker audio and record playback"},
	"correction_broadcast_video":{"video":"res://assets/five-day/broadcast-v19/correction_godot.ogv","source":"User-approved Build/broadcast-video-v19/correction_godot.ogv; independent radio audio and record playback"},
	"morning_broadcast_video":{"video":"res://assets/five-day/broadcast-v19/morning_godot.ogv","source":"User-approved Build/broadcast-video-v19/morning_godot.ogv; morning radio audio and record playback"}
}

static func instantiate(key: String) -> Node3D:
	var definition=DEFINITIONS.get(key,{})
	if definition.has("factory"):
		return preload("res://scripts/campaign/field_clinic.gd").kit() if key=="medical_kit" else preload("res://scripts/campaign/field_clinic.gd").packet()
	if definition.has("audio"):
		var audio=AudioStreamPlayer3D.new(); audio.name=key; audio.stream=load(definition.audio); audio.set_meta("asset_key",key); return audio
	if key=="spiderbot":
		var body=preload("res://scripts/campaign/service_walker.gd").portable(preload("res://scripts/asset_library.gd").new())
		body.add_to_group("travelling_prop")
		return body
	if definition.has("library"):
		var prop=preload("res://scripts/asset_library.gd").new().instantiate(definition.library)
		if key in ["medical_flashlight","radio","hatch_brace_pipe"]:
			prop.add_to_group("travelling_prop")
		return prop
	var path=str(definition.get("scene",""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var model=load(path).instantiate()
		if key in ["portable_power","insulated_box","pliers","door_wedge","power_tester","bypass_module","well_toolbox",
				"fixed_alarm","canvas","fixed_strap","lighting_module","blue_folder","visitor_clipboard","medical_blanket",
				"trolley","wheelchair","pizza","transparent_bag","router","replacement_glass","repair_cover","community_vest"]:
			model.add_to_group("travelling_prop")
		if key=="portable_power":
			preload("res://scripts/campaign/workshop_metal.gd").fit(model)
		elif key=="insulated_box":
			preload("res://scripts/campaign/post_carton.gd").insulate(model)
		elif key in ["pliers","door_wedge","power_tester","fixed_strap"]:
			preload("res://scripts/campaign/bench_tools.gd").dress(key,model)
		elif key=="bypass_module":
			preload("res://scripts/campaign/service_fittings.gd").dress(key,model)
		return model
	if definition.has("video") and FileAccess.file_exists(definition.video):
		var media=Marker3D.new(); media.name=key; media.set_meta("video_asset",definition.video); return media
	var placeholder=Marker3D.new(); placeholder.name="Empty_"+key
	placeholder.set_meta("missing_asset",key); placeholder.set_meta("reason",definition.get("reason","尚未检索到对应资产"))
	return placeholder

static func missing() -> Array:
	var keys=[]
	var library=preload("res://scripts/asset_library.gd").new()
	for key in DEFINITIONS:
		var entry=DEFINITIONS[key]; var available=false
		if entry.has("library"):
			var source=library.manifest.get("map_replacements",{}).get(entry.library,entry.library)
			available=library.manifest.models.has(source) and ResourceLoader.exists(str(library.manifest.models.get(source,"")))
		else:
			for kind in ["scene","audio","video","factory"]:
				var path=str(entry.get(kind,""))
				if not path.is_empty() and ResourceLoader.exists(path): available=true; break
		if not available: keys.append(key)
	return keys

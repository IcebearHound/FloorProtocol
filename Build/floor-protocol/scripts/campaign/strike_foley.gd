extends RefCounted
## Relative to the attacker's own contact animation, never a global clock.
## A hand on a sleeve, a film of water and a set of jaws have different
## envelopes even if they reach the camera on the same frame.
const SOURCES=["guywire","ratchet","gulp","silk","vacuum","hush","other","rail","receiver","bolt","motor","carbon","pinhole"]
const CUES={
	"wrist":[[0.,"attack_breath",-15.,.81],[.17,"attack_grab",-16.,1.21],[.47,"sleeve_swish",-18.,.74]],
	"visitor":[[0.,"lung_throat",-14.,1.05],[.19,"lung_teeth",-16.,1.11],[.47,"cloth",-21.,.89]],
	"alley":[[0.,"strike_guywire",-15.,1.04],[.18,"lung_shutter",-15.,.92],[.53,"attack_breath",-17.,1.34]],
	"receipt":[[0.,"lung_parcel",-14.,1.54],[.19,"scanner",-18.,.68],[.38,"lung_teeth",-17.,1.24]],
	"umbrella":[[0.,"strike_silk",-13.,.91],[.14,"lung_throat",-18.,.78],[.48,"lung_spit",-19.,.95]],
	"bell_keeper":[[0.,"bell",-18.,1.13],[.14,"strike_gulp",-14.,1.25],[.44,"rain_tap",-20.,.91]],
	"drain":[[0.,"strike_gulp",-13.,.94],[.19,"lung_spit",-17.,.81],[.51,"lung_drip",-23.,.78]],
	"mist":[[0.,"strike_vacuum",-13.,1.07],[.19,"lung_chest",-16.,.81],[.5,"lung_spit",-19.,1.08]],
	"procession":[[0.,"strike_hush",-13.,1.02],[.18,"lung_teeth",-17.,.97],[.37,"attack_breath",-18.,.71]],
	"hatch":[[0.,"strike_ratchet",-13.,1.13],[.39,"step_metal",-19.,1.31],[.92,"lung_teeth",-17.,.9]],
	"brute":[[0.,"strike_bolt",-13.,.96],[.19,"attack_grab",-17.,.73],[.382,"lung_teeth",-15.,.77]],
	"watcher":[[0.,"strike_motor",-15.,1.16],[.18,"lung_shutter",-14.,.84],[.382,"lung_filament",-16.,1.26]],
	"listener":[[0.,"strike_receiver",-16.,.91],[.17,"lung_teeth",-18.,1.42],[.382,"lung_draw",-20.,1.37]],
	"stalker":[[0.,"strike_carbon",-14.,.94],[.11,"lung_drag",-20.,1.63],[.382,"lung_parcel",-19.,1.33]],
	"borrower":[[0.,"strike_other",-15.,.86],[.21,"attack_grab",-18.,1.15],[.42,"attack_breath",-17.,.72]],
	"gaze":[[0.,"strike_pinhole",-13.,1.],[.205,"attack_grab",-18.,.72],[.424,"lung_shutter",-18.,1.29],[.632,"lung_draw",-21.,1.56]],
	"platform":[[0.,"strike_rail",-13.,.95],[.23,"lung_throat",-19.,.71],[.49,"step_metal",-18.,.88]],
	"camp":[[0.,"lung_throat",-14.,.69],[.11,"strike_hush",-18.,1.38],[.37,"attack_hit",-17.,.93]]
}

static func advance(sound,kind: String,last: float,t: float):
	for cue in CUES.get(kind,CUES.visitor):
		if last<cue[0] and t>=cue[0] and t<cue[0]+.35:
			sound.effect(cue[1],cue[2],cue[3])

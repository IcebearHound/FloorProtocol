extends RefCounted
## Broadcast into the car speaker using the same positional voice and history
## path as the other residents. The sound follows a moving car, not a floor.
const Pace=preload("res://scripts/dialogue/dialogue_pace.gd")
const NAME="轿厢对讲"
const INTRO="喂？我是老周。七楼那盏灯，昨晚我就把灯泡卸了。"
const LOOK="你上去帮我瞧瞧。什么东西，在那儿亮啊？"
const MIRROR="你背后那人是谁啊？……哎，别回头。看镜子。"
const AGAIN="老周下班了。我替他，送你下去。"
const TAKES={
	INTRO:preload("res://assets/fieldwork/lift_zhou.wav"),
	LOOK:preload("res://assets/fieldwork/lift_upstairs.wav"),
	MIRROR:preload("res://assets/fieldwork/lift_mirror.wav"),
	AGAIN:preload("res://assets/fieldwork/lift_listen.wav"),
}

static func connect_line(c,id: int,s: Dictionary):
	if s.has("intercom"): return
	var rows=[INTRO,LOOK]
	if s.floor==6 and s.phase in ["opening","idle"]:
		rows=[AGAIN] if c.model.has_fact("lift_reflection") else [MIRROR]
	var delay=.26
	for line in rows:
		c.model.record_dialogue(NAME,line,id,"lift_control","device","lift_control")
		delay+=maxf(.001*Pace.caption_ms(line.length(),TAKES[line].get_length()),TAKES[line].get_length()/Pace.SPEECH_RATE)
	s["intercom"]=delay
	c.model.data.revision=int(c.model.data.get("revision",0))+1
	c.public=c.model.public_view()
	c.sync_state()

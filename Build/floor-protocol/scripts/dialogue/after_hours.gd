extends RefCounted
## Cut together by speaker, not by task. The shop voices keep their timbre
## between trial and receipt. Never assign a private call by text alone.
const DIRECTORY="res://assets/after_hours/"
const EastSignal=preload("res://scripts/campaign/east_signal.gd")
const BROKEN_CALL="喂？我是社区……喂？（电流声盖过了人声，通话中断）"
const LOAN_READY="设备都在这儿，单子对一下。封窗的木条也装好了。"
const TAKES={
	"社区值班员":{BROKEN_CALL:["porch_breakup.wav",4.9]},
	"驿站员":{LOAN_READY:["desk01.wav",4.08]},
	"社区广播":{
		EastSignal.ADDRESS:[EastSignal.ORDER_FILE,8.39],
		# A recording in an older notebook must still match its transcript.
		"全体注意！所有人立即返回小区，从东侧折叠门进入。重复一遍，所有人立即返回小区！":["east_call.wav",7.86]
	},
	"加油站店长":{
		"哎！醒醒！看我这儿！":["bay00.wav",1.6],
		"下午一点，有个开出租的来补胎，是喊过这么一声。":["bay02.wav",4.08],
		"可那都过去一个钟头了。他一直在那儿喝茶呢。":["bay03.wav",3.6],
		"我敲了半天玻璃，你都没理我。":["bay04.wav",2.48],
		"刚才喊「来个人」的……是你啊。":["bay05.wav",2.835]
	},
	"玩家":{
		"店长，刚才有人喊「这儿漏了，来个人」。人呢？":["bay01.wav",3.76]
	},
	"许店长":{
		"电池装好了，你按一下。":["shop01.wav",2.16504],
		"别照我眼睛。对，就这个。":["shop02.wav",2.17],
		"什么时候买的？":["shop03.wav",1.78],
		"今天就卖了你这一支。":["shop04.wav",1.64],
		"我问他话，他怎么一直盯着你？":["shop05.wav",2.16],
		"认得回去的路吧？这个拿着。":["shop06.wav",2.01]
	},
	"披萨店主":{
		"坐。汽水都倒好了，碰一个吧。":["pie01.wav",3.87337],
		"……她以前就爱坐窗边。":["pie02.wav",1.90983],
		"开业那天，你们这桌最热闹。":["pie03.wav",3.06862],
		"托着底，烫。":["pie04.wav",1.79183],
		"喂？……你说谁进去了？":["pie05.wav",2.71458]
	},
	"店外顾客？":{
		"老板，手电坏的，给我换一个。":["buyer01.wav",2.50787],
		"刚才啊。你出来看嘛。":["buyer02.wav",1.8335]
	},
	"张阿姨？":{
		"东西给我。":["aunt01.wav",1.01925]
	}
}

static func get_cut(actor: String,words: String) -> Dictionary:
	var track=TAKES.get(actor,{}).get(words)
	if not track: return {}
	return {"file":track[0],"name":actor,"text":words,"seconds":track[1],"after_hours":true}

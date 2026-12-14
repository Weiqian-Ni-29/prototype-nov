extends RefCounted

const COMPANION_LINES = {
	"frost_archer": "冷库里没有食物，她仍按时来交班。",
	"storm_caller": "他修好了街灯，却找不到付电费的人。",
	"wind_runner": "她认得所有屋顶，唯独不认得新画的边界。",
	"stone_guard": "闸门下有他的掌印，比城里的告示还旧。",
	"ironforge": "他替别人磨钥匙，从不问门还在不在。",
	"granite": "棋盘上少了一枚子。他仍替它留着位置。",
	"mistleaf": "花盆里有最后一撮土，种子还没答应发芽。",
	"willow": "他每天补同一张网，等不需要票的潮水。",
	"ashhorn": "油灯已经空了。他说只是拿在手里暖和。",
	"oathguard": "他背得出所有条例，今天第一次忘了查证。",
	"highdrake": "他失去名字那天，邻居仍喊他下楼吃饭。",
	"cloudscale": "她解得开所有绳结，除了系在手腕上的那根。",
	"longroad": "他每晚量水位。墙上最早的线已在水下。",
	"fieldmedic": "她的出院单没有盖章，病人自己走了出去。",
	"siltguard": "他的巡夜路线绕开了一间没有门牌的屋子。",
	"seasons": "梅姨把配给粥盛成两碗，不问来的人叫什么。",
	"earth_god": "他修过城里最早的路，不记得路外有什么。",
	"sky_god": "他说东边还有天亮。没有人肯把地图借给他。",
	"snowforge": "她把剪断的铁环重新焊上，留了一道能开的缝。",
	"cen": "她听见水里有人叫名字，始终没答应。",
	"lorne": "洛恩背过退件袋，肩上的旧伤和你的很像。",
	"eve": "伊芙将空白病历折成纸船，放在窗口。",
	"grit": "砾牙记得海上的灯，亮的时候不会响钟。",
	"ember": "弥烬守着最后一点炭，不肯烧掉孩子的木马。",
	"tide": "澄汐划过东岸。她说那里的清晨不用签字。",
}
const ENDINGS = {
	"renew": {
		"title": "明天照常",
		"scene": "harvest_renew",
		"speaker": "旁白",
		"portrait": "",
		"summary": "城灯重新亮起，账单翻到了尚未出生的人名下。",
		"text": "你在续借单上按下手印。医院的窗先亮了，粥锅重新冒出热气。\n钟把这笔暖意记在了尚未出生的人名下。\n阿墨翻到下一页：到期日，还是明天。\n纸背慢慢浮出第二枚手印。你没有碰过那里。"
	},
	"silence": {
		"title": "余夜",
		"scene": "harvest_silence",
		"speaker": "旁白",
		"portrait": "",
		"summary": "借光停了。余下的夜，要由活下来的人自己走完。",
		"text": "你把回执送进钟心。借来的灯逐街熄灭。\n老石卸下续借齿轮，你把去高处的路画在旧账背面。\n水没有退，失去的日子也没有回来。有人借着一炉炭，煮开了不在配给表上的第一壶水。\n街外响了两下敲门声。这一次，没有人先问名字。"
	},
	"dawn": {
		"title": "天亮以后",
		"scene": "harvest_dawn",
		"speaker": "小满",
		"portrait": "xiaoman",
		"summary": "引航灯亮起，接应的船靠岸。天光从东岸来。",
		"text": "钟停了，引航灯朝海面转过去。东岸的船烧着自己的油，靠上没有检票口的码头。\n有人没能等到这一刻。小满把多出的那张船票放在灯下。\n海平线慢慢亮了。不是钟借来的光。\n‘这次不用交钱。’\n你摸到邮袋最里层。还有一张回执，没有寄件人。"
	},
	"undelivered": {
		"title": "未投递",
		"scene": "harvest_undelivered",
		"speaker": "旁白",
		"portrait": "",
		"summary": "回执留在退件架上，借光钟仍照常记账。",
		"text": "拒收回执没能抵达钟心。它被放回退件架，封口仍在。\n下一声钟响时，账房照常添了一行欠款。\n那一栏没有名字。纸背的手印，却和你的一样。"
	}
}

var run: RefCounted

func _init(expedition: RefCounted) -> void:
	run = expedition

func character_records(id: String) -> Array[Dictionary]:
	if id == "hero":
		return [{"body": "你没有有效的名字。邮袋里装着拒收回执，肩上的旧伤记得来路。"}]
	if run.actor(id).get("joined", false) or run.data.story.get(id, {}).get("met", false):
		return [{"body": COMPANION_LINES[id]}]
	return []

func main_ending() -> Dictionary:
	if run.data.status == "won":
		return ENDINGS.get(run.data.get("journey", {}).get("ending", ""), ENDINGS.silence).duplicate()
	# Defeat and voluntary abandonment both leave the refusal undelivered.
	# Keep the mechanical failure reason in the run record, outside the epilogue.
	return ENDINGS.undelivered.duplicate()

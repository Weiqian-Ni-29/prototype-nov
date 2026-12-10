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
	"renew": {"title": "明天照常", "scene": "harvest_night", "speaker": "旁白", "portrait": "", "text": "钟又走了一格。街灯亮起，人们把碗伸向窗口。\n你收好了空白续借单。纸背上，有人替尚未出生的人按了手印。\n远处的海没有回答。"},
	"silence": {"title": "余夜", "scene": "harvest_night", "speaker": "旁白", "portrait": "", "text": "拒收回执落进钟心，借来的灯一盏盏熄灭。已经失去的日子没有回来。\n人们摸索着走出屋门，第一次不知道下一声钟在什么时候。\n东边有一点微光。还很远，路要自己找。"},
	"dawn": {"title": "天亮以后", "scene": "harvest_dawn", "speaker": "小满", "portrait": "xiaoman", "text": "钟停了，引航灯朝海面转过去。东岸的船烧着自己的油，靠上没有检票口的码头。\n有人没能等到这一刻。小满把多出的那张船票放在灯下。\n海平线慢慢亮了。不是钟借来的光。\n‘这次不用交钱。’\n你摸到邮袋最里层。还有一张回执，没有寄件人。"},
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
	return {"title": "灯路未尽", "scene": "harvest_night", "speaker": "旁白", "portrait": "",
		"text": run.data.flags.get("failure_reason", "你的回执还没有送到。钟声从远处传来。")}

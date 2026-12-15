extends RefCounted

const Catalog = preload("res://scripts/domain/catalog.gd")
const Relics = preload("res://scripts/domain/relic_catalog.gd")

const CHAPTER_LENGTH := 8
const MARKS_PER_CHAPTER := 3
const STOPS := 4 * CHAPTER_LENGTH - 2
const LONG_STOPS := 22
const LEGACY_STOPS := 14
# The first three districts gain a junction and an approach to the beacon.
# The cloud district gains two stops before the final encounter.
const EXTRA := [
	["sluice", "tide_chain"],
	["suspension", "spring"],
	["hoist", "smelter_row"],
	["air_post", "proof_press"],
]
const OUTPOSTS := [
	["dry_dock", "salt_flat"], ["veil_bridge", "water_mill"],
	["bellows", "gold_run"], ["wind_post", "meridian"],
]
# Each district has two patrols and an elite. At a named outpost the player
# can seek a particular opponent without rerolling an ordinary encounter.
const PATROLS := [
	["dock_crab", "tide_scout", "anchor_elite"],
	["moss_doctor", "cliff_runner", "orchid_elite"],
	["coal_beetle", "brass_clerk", "founder_elite"],
	["star_reader", "cloud_hound", "eclipse_elite"],
]
const OUTCOMES := {"patrol": ["rest", "battle", "elite"], "haven": ["chest", "shop", "battle"]}

const FINAL = "war_camp"
const STAKES = ["低赌注", "中赌注", "高赌注"]
const SCALES = [0.6, 1.0, 1.6]
const POOLS = [
	{"rest": 35, "event": 30, "chest": 20, "shop": 15},
	{"battle": 35, "chest": 25, "shop": 20, "event": 20},
	{"elite": 40, "battle": 30, "chest": 30},
]
const LABELS = {"battle": "战斗", "elite": "精英战斗", "chest": "宝箱", "shop": "商店",
	"rest": "休整", "event": "事件", "boss": "关口之战", "story": "小满 · 支线", "ending": "最后的抉择"}
const BATTLES = ["battle", "elite", "boss"]

const CHAPTERS = [
	["valley", "kiln", "ford", "woods"],
	["ridge", "belltower", "quarry", "reedbed"],
	["camp", "aqueduct", "breach", "burial_road"],
]
const DEFAULT_MAP = "chapters"
const DISTRICTS = [
	{"name": "退潮船坞", "art": "mud", "landmarks": ["旧邮埠", "鲸口闸", "守潮灯塔"],
		"roads": ["market", "woods"], "chapter": "第一章", "sky": "晚潮"},
	{"name": "悬瀑疗城", "art": "canopy", "landmarks": ["缆车站", "双肺温室", "崖边电台"],
		"roads": ["reedbed", "salvage"], "chapter": "第二章", "sky": "山雨"},
	{"name": "悬秤矿都", "art": "scale", "landmarks": ["运煤天桥", "天平议堂", "烽灯台"],
		"roads": ["breach", "foundry"], "chapter": "第三章", "sky": "灰烬"},
	{"name": "云上钟心", "art": "clock", "landmarks": ["盖章台", "借光钟"],
		"roads": [], "chapter": "终章", "sky": "星风"},
]
# Never insert new stops into an existing save. Its step numbers seed battles.
static func span(journey: Dictionary = {}) -> int:
	match journey.get("route", []).size():
		LEGACY_STOPS: return 4
		LONG_STOPS: return 6
		_: return CHAPTER_LENGTH

static func chapter_tail(index: int, width: int) -> Array:
	if index == 3:
		var approach: Array = [] if width == 4 else EXTRA[3]
		if width == CHAPTER_LENGTH:
			approach = approach + OUTPOSTS[3]
		return approach + [FINAL, "clock_core"]
	var boss: String = ["gate", "hospital", "council"][index]
	if width == 4:
		return [boss, INTERLUDES[index]]
	var road := [EXTRA[index][0], boss, EXTRA[index][1]]
	if width == CHAPTER_LENGTH:
		road.push_front(OUTPOSTS[index][0])
		road.append(OUTPOSTS[index][1])
	return road + [INTERLUDES[index]]

static func chapter_index(step: int, journey: Dictionary = {}) -> int:
	return floori(float(step) / span(journey))

static func district(step: int, journey: Dictionary = {}) -> Dictionary:
	return DISTRICTS[chapter_index(step, journey)]

# Each district occupies three bits. Keep souvenirs separate from story evidence
# and the route so saves with shorter chapters use the same landmark indices.
static func atlas_marks(journey: Dictionary, chapter: int) -> int:
	if chapter < 0 or chapter >= DISTRICTS.size():
		return 0
	return (int(journey.get("atlas_marks", 0)) >> (chapter * MARKS_PER_CHAPTER)) & ((1 << MARKS_PER_CHAPTER) - 1)

static func collect_atlas_mark(run: RefCounted, chapter: int, index: int) -> bool:
	var data: Dictionary = run.data
	if data.get("status") != "exploring" or not data.has("journey") or index < 0 or index >= MARKS_PER_CHAPTER:
		return false
	var journey: Dictionary = data.journey
	if chapter != chapter_index(int(journey.step), journey) or (atlas_marks(journey, chapter) & (1 << index)) != 0:
		return false
	var previous := data.duplicate(true)
	journey.atlas_marks = int(journey.get("atlas_marks", 0)) | (1 << (chapter * MARKS_PER_CHAPTER + index))
	return _checkpoint(run, previous).ok

static func scene_path(step: int, journey: Dictionary = {}) -> String:
	return "res://assets/atlas/%s.png" % district(step, journey).art

static func at_fork(step: int, journey: Dictionary = {}) -> bool:
	return step % span(journey) == 0 and chapter_index(step, journey) < 3

static func crosses_chapter(step: int, journey: Dictionary) -> bool:
	return (step + 1) % span(journey) == 0 and step + 1 < journey.route.size()

# Retain the three single-map layouts for save compatibility.

const MAPS = {
	"old_port": {"title": "砂港旧街", "hint": "穿过夜市，沿途多商店",
		"roads": [["woods", "market"], ["dispensary", "belltower"], ["burial_road", "pawnshop"]]},
	"tide": {"title": "潮汐水道", "hint": "随潮入港，沿途多休整",
		"roads": [["ford", "boathouse"], ["reedbed", "salvage"], ["aqueduct", "moorings"]]},
	"kiln": {"title": "赤炉高架", "hint": "翻越炉区，沿途多宝箱",
		"roads": [["kiln", "coal_lift"], ["tram", "quarry"], ["breach", "foundry"]]},
}
# Map labels are place names; the story title and actual result stay hidden until arrival.
const STATIONS = {
	"dry_dock": ["干船台", "patrol"], "salt_flat": ["拾潮滩", "haven"],
	"veil_bridge": ["听瀑桥", "patrol"], "water_mill": ["水轮坊", "haven"],
	"bellows": ["风箱栈", "patrol"], "gold_run": ["流金渠", "haven"],
	"wind_post": ["风邮廊", "patrol"], "meridian": ["子午环", "haven"],
	"sluice": ["退潮泵房", "event"], "tide_chain": ["沉链埠", "chest"],
	"suspension": ["悬索药亭", "shop"], "spring": ["雾泉阶", "rest"],
	"hoist": ["天车台", "elite"], "smelter_row": ["回火巷", "shop"],
	"air_post": ["云下驿", "rest"], "proof_press": ["校印台", "chest"],
	"woods": ["门牌巷", "event"], "market": ["夜灯市", "shop"],
	"dispensary": ["旧药铺", "shop"], "belltower": ["听钟楼", "rest"],
	"burial_road": ["退件路", "chest"], "pawnshop": ["过期当铺", "shop"],
	"ford": ["无名渡口", "event"], "boathouse": ["船篷下", "rest"],
	"reedbed": ["盐水走廊", "rest"], "salvage": ["打捞台", "chest"],
	"aqueduct": ["告示渠", "shop"], "moorings": ["避风锚地", "rest"],
	"kiln": ["封存窑", "chest"], "coal_lift": ["运煤梯", "elite"],
	"tram": ["运矿车站", "shop"], "quarry": ["药箱库", "chest"],
	"breach": ["欠条内库", "chest"], "foundry": ["铸印厂", "elite"],
}
const SIGNPOSTS = {
	"patrol": "可歇脚，或向守卫递上战帖", "haven": "可取补给、赶集或迎战",
	"event": "低、中赌注更易触发事件", "shop": "低、中赌注更易遇见商店",
	"rest": "低赌注更易找到休整处", "chest": "各档赌注更易找到宝箱",
	"elite": "高赌注更易遭遇精英",
}
const BOSSES = {"gate": "laoguan", "hospital": "doctor_su", "council": "councillor_wen", FINAL: "war_god"}
const INTERLUDES = ["girl_lamp", "girl_berth", "girl_reply"]
const SPEAKERS = {
	"valley": ["阿墨", "amo"], "ridge": ["燕姐", "yan"], "camp": ["老石", "laoshi"],
	"gate": ["老关", "laoguan"], "hospital": ["苏医生", "doctor_su"],
	"council": ["闻议员", "councillor_wen"], FINAL: ["盖章人", "stamper"],
	"girl_lamp": ["小满", "xiaoman"], "girl_berth": ["小满", "xiaoman"], "girl_reply": ["小满", "xiaoman"],
}
const EVIDENCE = {
	"lamp": ["引航灯", "灯罩里刻着一个被划掉的班次。小满说，灯还认得海。"],
	"berth": ["空白船票", "燕姐划掉了货主的名字。背面只写着：能坐下就上船。"],
	"reply": ["东岸回信", "三短，一长。那边问的不是姓名，是这里还有多少人。"],
}
const ENCOUNTERS = {
	"dry_dock": ["搁浅的远洋轮", "harvest_night", "旧船离海已有十年，船底还在滴水。每当有人喊出船名，铆钉便睁开眼睛，沿着龙骨爬来。", ["靠着龙骨歇脚", "迎战铆壳蟹", "挑战沉锚督工"]],
	"salt_flat": ["海把信退了回来", "harvest_night", "孩子们在潮沟里拾贝，拾出一封装着盐的信。滩头的巡哨正收走所有写着东岸的信封。", ["收下漂来的木箱", "逛潮滩小市", "迎战潮汐巡哨"]],
	"veil_bridge": ["声音穿过了水帘", "harvest_night", "从桥心能听见瀑布背后的点名声。有人替每个空床号答了一声到，最后一声像极了你。", ["在水帘旁歇脚", "迎战苔衣药使", "挑战兰庭监院"]],
	"water_mill": ["磨不碎的春天", "harvest_night", "水轮每转一周，药碾里就掉出一枚春天的种子。崖上的信使只准把它们送进上层病房。", ["取走轮下的药箱", "逛水磨药集", "迎战飞涧脚夫"]],
	"bellows": ["借一口风", "harvest_night", "矿工把下工的哨声藏进风箱。拉开木柄，火星就拼出一张早已作废的休班表。", ["在背风处歇脚", "迎战煤芯甲虫", "挑战赤炉铸师"]],
	"gold_run": ["一条发亮的河", "harvest_night", "金水沿石槽流过棚户区。孩子把一枚齿轮伸进槽里，取出来的时候，轮齿间夹着一行工钱。", ["捞起铜封箱", "逛炉边夜集", "迎战黄铜账吏"]],
	"wind_post": ["写给自己的回信", "harvest_night", "廊柱间晾着一排纸鸢。你一松手，风就替你读出了信尾的日期，那是从未到来的明天。", ["倚着廊柱歇脚", "迎战读星客", "挑战蚀日司辰"]],
	"meridian": ["正午一线", "harvest_night", "铜环转到正午，桥面落下一道细细的影子。影子里有人在卖最后一分钟，收摊前只够你做一件事。", ["拾起星盘匣", "逛日影小集", "迎战踏云犬"]],
	"sluice": ["潮水退了一尺", "harvest_night", "泵房里有两把水尺。看守每天锯短一把，好让账面上的潮水永远没过门槛。", ["等水退下去", "互换两把水尺", "潜入泵井"]],
	"tide_chain": ["沉链上的红线", "harvest_night", "绞盘收起一截锚链，铁环上系着细红线。每隔七环，就挂着一只寄给岸上的铜盒。", ["替人系紧红线", "收下漂来的盒子", "转动整架绞盘"]],
	"suspension": ["悬在半空的药", "harvest_night", "药亭的吊篮卡在两崖之间。有人在下面轻敲碗沿，掌柜听一声，便往篮里添一包药。", ["替他听一会儿", "从亭里配药", "踏上摇晃的缆索"]],
	"spring": ["雾里的脚印", "harvest_night", "出院的人沿热泉下山，湿脚印很快蒸干。石阶边，有人用粉笔替他们把路一笔笔续上。", ["泡一泡脚", "补齐粉笔印", "翻过封泉的栅栏"]],
	"hoist": ["吊起半条街", "harvest_night", "天车吊着一座旧铺子，柜台上的秤砣还在晃。工头说，下一趟才轮到铺子里的人。", ["退到檐下", "替店主看秤", "拦住巡查队"]],
	"smelter_row": ["余火不卖", "harvest_night", "炉工把小小的火种装进饭盒，递给下夜班的人。巷尾有人摆摊，拿旧铜模换一顿热饭。", ["围着火盒歇脚", "挑一枚铜模", "掀开红热的炉盖"]],
	"air_post": ["云下的末班邮车", "harvest_night", "车厢空了。窗台上摞着未寄出的家书，每封都把明天写成了回家的日子。", ["在车里睡一会儿", "分拣家书", "爬上车顶找邮袋"]],
	"proof_press": ["缺了一角的印", "harvest_night", "试印纸上缺了一小块，正好能塞进你的拒收回执。台下的齿轮却还在咬着纸角。", ["慢慢抽回纸页", "查看废印匣", "抢下整卷存根"]],
	"market": ["赊一盏灯", "harvest_night", "摊主收下半张欠条，剪成一对灯花。‘一朵照路，一朵留给回来的人。’", ["替他剪灯花", "问一问灯价", "挑走最亮的灯"]],
	"dispensary": ["迟到的药", "harvest_night", "药柜最底下一格标着‘昨日’。抽屉里，几张处方还带着病人的体温。", ["把抽屉推回去", "照方抓药", "取下整只药柜"]],
	"pawnshop": ["取赎无期", "harvest_night", "有人当掉了明早第一缕光。掌柜每夜都把窗擦一遍，怕交货时落下灰。", ["递上抹布", "翻看当票", "撬开锁窗的钉子"]],
	"boathouse": ["轮到你睡", "harvest_night", "船篷下吊着一排空网。守夜人打了个哈欠，把最干的那张让给你。", ["躺一会儿", "替他值一班", "查看水下的网"]],
	"salvage": ["沉底的病历", "harvest_night", "吊钩拉起一箱浸透的病历。海水只洗掉了欠款，名字还在。", ["晾干纸页", "核对床号", "再放一次钩"]],
	"moorings": ["逆风的锚", "harvest_night", "船都朝着岸，只有一条缆绳向海面绷紧。那头有人轻轻拉了两下。", ["在背风处等", "回拉两下", "解开缆绳"]],
	"coal_lift": ["空车上行", "harvest_night", "升降梯里只有一双黑脚印。楼顶的巡查员还在清点人数。", ["等下一趟", "跟着脚印走", "直上巡查台"]],
	"tram": ["末班之后", "harvest_night", "车站的小窗还开着。售票人把找零的钱一枚枚叠起来，数自己错过的日出。", ["扶住钱摞", "买一张站票", "跳上运矿车"]],
	"foundry": ["还热的名字", "harvest_night", "每一枚新印都得先在水里冷透。有人把手伸进水里，捞自己的名字。", ["递上一把钳子", "翻查印模", "拉下停炉闸"]],
	"valley": ["账上没有你", "harvest_night", "阿墨把账簿翻到空白页。你的手指却沾上了墨。‘别问他们把名字收去了哪里。’", ["沿墙根走", "跟着旧墨迹", "翻进封存室"]],
	"kiln": ["明日的炉灰", "harvest_night", "炉子熄了二十七天，灰却还是热的。领炭的队伍没有尽头。", ["等队伍散去", "拾起封条", "打开炉门"]],
	"ford": ["无名渡口", "harvest_night", "检票口挂着半只铃。没有名字的人，走过去时它也会响。", ["绕过检票口", "摸一摸铃", "涉水过闸"]],
	"woods": ["被抹掉的门牌", "harvest_night", "门牌空了，屋里仍摆着两副碗筷。敲门的人知道屋主姓什么。", ["留下一块饼", "推开虚掩的门", "翻过后院墙"]],
	"ridge": ["棺船还有位置", "harvest_night", "燕姐把船篷压低。‘货有单子，人也要有？’水下传来第二声桨响。", ["沿码头走", "查看船底", "登上封存船"]],
	"belltower": ["第二声钟", "harvest_night", "钟还没响，病房里的人已伸出了手。有人听见的是昨天。", ["守在门外", "摸进值班室", "追上钟声"]],
	"quarry": ["替谁签收", "harvest_night", "药箱只剩空格。签收的人死了，明天的药费还在往他名下添。", ["收好空药瓶", "核对签收簿", "搬开封箱"]],
	"reedbed": ["盐水走廊", "harvest_night", "走廊尽头有潮声。病人说那是海，护士说窗外没有海。", ["坐下歇息", "沿湿脚印走", "撬开排水门"]],
	"camp": ["不肯停的齿轮", "harvest_night", "老石用布裹住手。‘自动续借，是我加的。’布底下有个小小的齿印。", ["等他包扎完", "接过旧零件", "钻进钟底"]],
	"aqueduct": ["默认同意", "harvest_night", "墙上的告示只剩半句：逾期未答复者——。后半句已经有人替你写好。", ["沿水渠绕行", "揭下一层告示", "穿过盖印厅"]],
	"breach": ["未出生的欠条", "harvest_night", "一叠欠条没有姓名，只有预留的日期。最上面那张，还没有到明天。", ["合上抽屉", "留下一张存根", "推开内库门"]],
	"burial_road": ["退件路", "harvest_night", "邮袋里全是拒收回执。你的旧伤，恰好压在背带磨破的位置。", ["拾起背带", "整理回执", "追上空邮车"]],
	"gate": ["第一关 · 守门的人", "harvest_night", "老关挡在闸前，手里攥着一只黄手套。‘门开了，小禾回来找谁？’闸后有人在敲。", ["让他放下闸钥匙"]],
	"hospital": ["第二关 · 不准出院", "harvest_night", "苏医生把病房钥匙藏进袖口。‘外面救不了他们。’床头的借光单，已经比病历厚。", ["打开病房的门"]],
	"council": ["第三关 · 最后一票", "harvest_night", "闻议员摆好三把空椅子。‘等秩序回来，再问他们愿不愿意。’表决灯一盏接一盏亮起。", ["收回空椅子的票"]],
	"girl_lamp": ["支线 · 少一个灯芯", "harvest_night", "小满抱着不亮的引航灯。外套大了两号。‘他们撤掉的是值夜的人，又不是海。’", ["修灯，放弃休整", "休息，恢复18生命"]],
	"girl_berth": ["支线 · 空出来的船", "harvest_night", "小满给燕姐看那盏灯。船上的箱子很值钱，坐人的地方却不多。", ["卸货，留出船位", "留货，获得12灯铢"]],
	"girl_reply": ["支线 · 海那边的回答", "harvest_night", "东边闪了三短一长。小满没敢眨眼。桥下的守卫正在剪断灯线。", ["守灯，迎战精英", "先去钟心"]],
	FINAL: ["终章 · 盖章人", "harvest_night", "盖章人递来一张空白续借单。印章落下的声音，与你胸口的旧伤一齐跳动。", ["拦下最后一枚印"]],
	"clock_core": ["钟心 · 明日欠收", "harvest_night", "印章碎了，钟仍在走。你带来的拒收回执，终于有了投递口。远处那盏灯还在等。", ["再借一个明天", "投递回执，停钟", "停钟，点亮引航灯"]],
}

static func node_id(data: Dictionary) -> String:
	return data.journey.route[int(data.journey.step)]

static func good_ending_ready(data: Dictionary) -> bool:
	var side: Dictionary = data.journey.get("side", {})
	return side.get("lamp", false) and side.get("berth", false) and side.get("reply", false)

static func evidence(data: Dictionary) -> Array:
	var found := []
	for key in EVIDENCE:
		if data.journey.get("side", {}).get(key, false):
			found.append(EVIDENCE[key])
	return found

static func map_id(journey: Dictionary) -> String:
	return journey.get("map_id", "old_port")

static func can_advance(data: Dictionary, step: int) -> bool:
	return data.status == "exploring" and step == int(data.journey.step) and step < data.journey.route.size() - 1 \
		and current(data).get("settled", false) and not data.has("pending_victory") and not data.has("pending_story_rewards")

static func roads(journey: Dictionary, chapter: int) -> Array:
	if map_id(journey) == DEFAULT_MAP:
		return DISTRICTS[chapter].roads
	var pair: Array = MAPS[map_id(journey)].roads[chapter]
	if not journey.has("map_id"):
		# Replace the new stop with the legacy one without swapping the two pins.
		var original: String = journey.route[chapter * span(journey) + 1]
		if original not in pair:
			return [pair[0], original] if pair[0] in CHAPTERS[chapter] else [original, pair[1]]
	return pair

static func begin(run: RefCounted, selected_map: String = DEFAULT_MAP) -> void:
	assert(selected_map == DEFAULT_MAP or MAPS.has(selected_map))
	var seed_key := str(int(run.data.seed))
	var roller := _roller(seed_key, "route")
	var route := []
	for index in CHAPTERS.size():
		var chapter: Array = CHAPTERS[index]
		# The seed marks a suggested road until the player confirms a destination.
		route.append(chapter[0])
		route.append(roads({"map_id": selected_map}, index)[roller.randi_range(0, 1)])
		route.append_array(chapter_tail(index, CHAPTER_LENGTH))
	route.append_array(chapter_tail(3, CHAPTER_LENGTH))
	run.data.journey = {"seed": seed_key, "map_id": selected_map, "route": route, "step": 0, "history": [],
		"side": {"lamp": false, "berth": false, "reply": false}, "ending": ""}
	run.data.pending_battle = {}
	run.data.erase("pending_arrival")
	run.close_battle_shop()
	run.data.erase("pending_victory")
	if run.data.status == "exploring":
		run.retreat_party(run.data.start)
		if run.actor("hero").hp <= 0 and not run.check_global_failure():
			run.actor("hero").hp = 1

static func encounter(data: Dictionary) -> Dictionary:
	var id := node_id(data)
	var story: Array = ENCOUNTERS[id]
	var choices := []
	var scripted := BOSSES.has(id) or id in INTERLUDES or id == "clock_core"
	var outcomes: Array = OUTCOMES.get(STATIONS[id][1], []) if STATIONS.has(id) else []
	for i in story[3].size():
		var reason := ""
		if id == "girl_berth" and i == 0 and not data.journey.side.lamp:
			reason = "需要先修好引航灯"
		if id == "girl_reply" and i == 0 and not data.journey.side.berth:
			reason = "需要引航灯与公共船位"
		if id == "clock_core" and i == 2 and not good_ending_ready(data):
			reason = "需要引航灯、空白船票与东岸回信"
		var label: String = story[3][i]
		if not outcomes.is_empty():
			label += "    ·    " + LABELS[outcomes[i]]
		choices.append({"label": label, "stakes": 1 if scripted else i,
			"scripted": scripted or not outcomes.is_empty(), "disabled": not reason.is_empty(), "reason": reason})
	var text: String = story[2]
	if id == "girl_berth" and not data.journey.side.lamp:
		text = "小满还在修那盏旧灯。燕姐等不到出海的信号，船上的箱子越堆越高。"
	elif id == "girl_reply" and not data.journey.side.berth:
		text = "小满望着海。灯与船还没备齐，零星闪光无法核成回信。桥下有人在剪断灯线。"
	var speaker: Array = SPEAKERS.get(id, ["", ""])
	var scene := scene_path(int(data.journey.step), data.journey)
	return {"title": story[0], "scene": scene, "text": text, "choices": choices,
		"speaker": speaker[0], "portrait": speaker[1]}

static func current(data: Dictionary) -> Dictionary:
	var journey: Dictionary = data.get("journey", {})
	var history: Array = journey.get("history", [])
	var step: int = int(journey.get("step", -1))
	return history[step] if step >= 0 and step < history.size() else {}

static func choose(run: RefCounted, step: int, index: int) -> Dictionary:
	var data: Dictionary = run.data
	if data.status != "exploring" or step != int(data.journey.step) or not current(data).is_empty() 			or data.has("pending_story_rewards"):
		return run.fail("这一段旅途已经选定。")
	var choices: Array = encounter(data).choices
	if index < 0 or index >= choices.size() or choices[index].disabled:
		return run.fail("这个选项不可用。")
	var previous := data.duplicate(true)
	var choice: Dictionary = choices[index]
	var stakes: int = choice.stakes
	var roller := _roller(data.journey.seed, "result:%d:%d" % [step, index])
	var id := node_id(data)
	var bias: String = STATIONS[id][1] if STATIONS.has(id) else ""
	var kind: String
	if OUTCOMES.has(bias):
		kind = OUTCOMES[bias][index]
	else:
		kind = "boss" if BOSSES.has(id) else "ending" if id == "clock_core" else "story" if id in INTERLUDES else _draw(stakes, roller, bias)
	if id == "girl_reply" and index == 0:
		kind = "elite"
	var entry := {"choice": index, "kind": kind, "settled": false, "text": "",
		"hp_before": int(run.actor("hero").hp), "coins_before": int(data.lamp_coins)}
	data.journey.history.append(entry)
	var cell: String = run.actor("hero").position
	match kind:
		"battle", "elite", "boss":
			data.pending_battle = {"position": cell, "origin": cell, "ambush": false, "npc": "", "journey_step": step}
		"shop":
			run.open_battle_shop()
		"story", "ending":
			_resolve_story(run, id, index)
		_:
			_resolve(run, kind, roller, stakes)
	return _checkpoint(run, previous)

static func advance(run: RefCounted, step: int, destination: String = "") -> Dictionary:
	var data: Dictionary = run.data
	if not can_advance(data, step):
		return run.fail("请先结算这一段旅途。")
	if at_fork(step, data.journey):
		if destination not in roads(data.journey, chapter_index(step, data.journey)):
			return run.fail("请在地图上选择一处可达的下一站。")
	elif not destination.is_empty():
		return run.fail("这里没有岔路。")
	var previous := data.duplicate(true)
	if not destination.is_empty():
		data.journey.route[step + 1] = destination
	data.journey.step = step + 1
	return _checkpoint(run, previous)

static func abandon(run: RefCounted) -> Dictionary:
	var data: Dictionary = run.data
	var previous := data.duplicate(true)
	run.close_battle_shop()
	data.pending_battle = {}
	data.erase("pending_story_rewards")
	data.status = "failed"
	data.flags.failure_reason = "你主动结束了本次远征。"
	var entry := current(data)
	if not entry.is_empty() and not entry.settled:
		settle(run, data.flags.failure_reason)
	return _checkpoint(run, previous)

static func close_shop(run: RefCounted) -> Dictionary:
	if not shop_active(run.data) or run.data.has("pending_story_rewards") or run.data.has("pending_pack"):
		return run.fail("请先完成当前交易。")
	var previous: Dictionary = run.data.duplicate(true)
	run.close_battle_shop()
	settle(run, "商贩收起货箱。")
	return _checkpoint(run, previous)

static func shop_active(data: Dictionary) -> bool:
	var entry := current(data)
	return data.status == "exploring" and entry.get("kind") == "shop" and not entry.get("settled", false)

static func shop_key(data: Dictionary, cell: String) -> String:
	return "journey:%d" % int(data.journey.step) if data.has("journey") else cell

static func battle_enemies(data: Dictionary, pending: Dictionary) -> Array:
	if not pending.has("journey_step"):
		return data.tiles[pending.position].enemies
	var kind: String = current(data).get("kind", "")
	if node_id(data) == "girl_reply" and kind == "elite":
		return ["furnace_elite", "canal", "archer"]
	if kind not in BATTLES:
		return []
	if kind == "boss":
		return [BOSSES[node_id(data)]]
	var groups := [["hunter_elite", "spider", "archer"], ["furnace_elite", "furnace", "apothecary"]] 		if kind == "elite" else [["boar", "swarm", "archer"], ["archer", "canal", "apothecary"], ["furnace", "spider", "lurker"]]
	var roller := _roller(data.journey.seed, "enemies:%d" % int(pending.journey_step))
	if span(data.journey) == CHAPTER_LENGTH:
		var region := chapter_index(int(pending.journey_step), data.journey)
		var roster: Array = PATROLS[region]
		var place: int = OUTPOSTS[region].find(node_id(data))
		if place >= 0 or roller.randi_range(0, 3) != 0:
			var lead: int = 2 if kind == "elite" else place if place >= 0 else roller.randi_range(0, 1)
			var escort: String = ["canal", "apothecary", "furnace", "swarm"][region]
			return [roster[lead], roster[1 if lead == 0 else 0], roster[1] if lead == 2 else escort]
	return groups[roller.randi_range(0, groups.size() - 1)]

static func scale(data: Dictionary, amount: int) -> int:
	return _scaled(amount, encounter(data).choices[int(current(data).choice)].stakes)

static func settle(run: RefCounted, message: String) -> void:
	var data: Dictionary = run.data
	var entry := current(data)
	if data.status == "exploring" and node_id(data) == "gate" and not data.relic_seen.has("life_seed"):
		var relic := _grant_relic(run, "journey:milestone:3", "life_seed")
		if not relic.is_empty():
			message += "\n获得遗器「生命之种」。"
	entry.text = message
	entry.hp_change = int(run.actor("hero").hp) - int(entry.hp_before)
	entry.coins_change = int(data.lamp_coins) - int(entry.coins_before)
	entry.settled = true
	run.note(message)

static func battle_resolution(run: RefCounted, result: String, opponent: String) -> String:
	var id := node_id(run.data)
	if result == "defeat":
		return run.data.flags.failure_reason
	if result == "retreat":
		return "你带小满撤下桥。灯线断了，海上的回答没有传完。" if id == "girl_reply" else "你负伤脱身，绕过了封锁。"
	if id == "girl_reply":
		run.data.journey.side.reply = true
		return "灯线保住了。东岸回答：船烧自己的油，不收名字。小满把信号抄在衣袖上。"
	return {
		"gate": "老关松开手。黄手套里没有手。你没有替他许诺小禾会回来。",
		"hospital": "苏医生让开门。第一张出院单，签的不是她的名字。",
		"council": "空椅子的灯灭了。闻议员第一次等别人回答。",
		FINAL: "印章裂开，里面没有齿轮。钟心还在等一份没有被代签的答复。",
	}.get(id, "击退了%s。前面暂时能走。" % opponent)

static func _resolve_story(run: RefCounted, id: String, choice: int) -> void:
	var message := ""
	var side: Dictionary = run.data.journey.side
	match id:
		"girl_lamp":
			if choice == 0:
				side.lamp = true
				message = "你把休息的时间留给灯芯。灯亮时，小满用手挡住了朝城里的一面。获得「引航灯」。"
			else:
				run.actor("hero").hp = mini(run.actor("hero").hp_max, run.actor("hero").hp + 18)
				message = "你在灯下睡了一会儿。醒来时，小满还在拆那根旧灯芯。"
		"girl_berth":
			if choice == 0:
				side.berth = true
				message = "箱子留在岸上。燕姐把船票翻到空白的一面：‘这面给人坐。’获得「空白船票」。"
			else:
				run.data.lamp_coins += 12
				message = "货主留下十二枚灯铢。船吃水更深了。小满把想说的话咽了回去。"
		"girl_reply":
			message = "你把钟心的方向告诉小满。她点点头，仍看着海。那边的闪光没有等到完整回答。"
		"clock_core":
			run.data.journey.ending = ["renew", "silence", "dawn"][choice]
			run.data.status = "won"
			message = ["你续借了明天。下一页上，已经印好了空白的签名。", "拒收回执落进钟心。二十七天不会回来，接下来的黑夜终于不再记账。", "钟停了。小满把引航灯转向海面。这一次，没有人在灯后收钱。"][choice]
	settle(run, message)

static func valid(data: Dictionary) -> bool:
	var journey: Variant = data.get("journey")
	if not journey is Dictionary or not journey.get("seed") is String or not journey.seed.is_valid_int() \
			or (journey.get("map_id", "old_port") != DEFAULT_MAP and not MAPS.has(journey.get("map_id", "old_port"))) \
			or not journey.get("route") is Array or journey.route.size() not in [STOPS, LONG_STOPS, LEGACY_STOPS] \
			or not _integer(journey.get("step"), 0, journey.route.size() - 1) or not journey.get("history") is Array \
			or not journey.get("side") is Dictionary or journey.get("ending") not in ["", "renew", "silence", "dawn"]:
		return false
	for key in EVIDENCE:
		if not journey.side.get(key) is bool:
			return false
	var width := span(journey)
	for i in CHAPTERS.size():
		var allowed: Array = DISTRICTS[i].roads if map_id(journey) == DEFAULT_MAP else MAPS[map_id(journey)].roads[i]
		if not journey.has("map_id"):
			allowed = allowed + CHAPTERS[i].slice(1)
		var start := i * width
		if journey.route[start] != CHAPTERS[i][0] or journey.route[start + 1] not in allowed \
				or journey.route.slice(start + 2, start + width) != chapter_tail(i, width):
			return false
	if journey.route.slice(3 * width) != chapter_tail(3, width):
		return false

	var step: int = int(journey.step)
	var reached := chapter_index(step, journey) + 1
	if not _integer(journey.get("atlas_marks", 0), 0, (1 << (reached * MARKS_PER_CHAPTER)) - 1):
		return false
	if journey.history.size() not in [step, step + 1]:
		return false
	var earned := {"lamp": false, "berth": false, "reply": false}
	for i in journey.history.size():
		var id: String = journey.route[i]
		var entry: Variant = journey.history[i]
		if not entry is Dictionary or not _integer(entry.get("choice"), 0, ENCOUNTERS[id][3].size() - 1) \
				or not LABELS.has(entry.get("kind")) or not entry.get("settled") is bool or not entry.get("text") is String \
				or not _integer(entry.get("hp_before"), 0, 2147483647) or not _integer(entry.get("coins_before"), 0, 2147483647):
			return false
		if entry.settled and (not _integer(entry.get("hp_change"), -2147483647, 2147483647) \
				or not _integer(entry.get("coins_change"), -2147483647, 2147483647)):
			return false
		if BOSSES.has(id):
			if entry.kind != "boss":
				return false
		elif id in INTERLUDES:
			var expected := "elite" if id == "girl_reply" and int(entry.choice) == 0 else "story"
			if entry.kind != expected:
				return false
			if int(entry.choice) == 0:
				if id == "girl_lamp":
					earned.lamp = entry.settled
				elif id == "girl_berth":
					if not earned.lamp:
						return false
					earned.berth = entry.settled
				elif id == "girl_reply":
					if not earned.berth or entry.get("battle_result", "") not in ["", "victory", "retreat", "defeat"]:
						return false
					earned.reply = entry.settled and entry.get("battle_result") == "victory"
		elif id == "clock_core":
			if entry.kind != "ending" or not entry.settled or journey.ending != ["renew", "silence", "dawn"][int(entry.choice)] \
					or (entry.choice == 2 and not earned.reply) or data.status != "won":
				return false
		elif STATIONS.has(id) and OUTCOMES.has(STATIONS[id][1]):
			if entry.kind != OUTCOMES[STATIONS[id][1]][int(entry.choice)]:
				return false
		elif not POOLS[int(entry.choice)].has(entry.kind):
			return false
		if not entry.settled and (i != step or data.status != "exploring" or entry.kind not in BATTLES + ["shop"]):
			return false
		if i < step and not entry.settled:
			return false
	for key in EVIDENCE:
		if journey.side[key] != earned[key]:
			return false
	if (not journey.ending.is_empty()) != (journey.history.size() == journey.route.size()):
		return false
	var active := current(data)
	var awaiting_battle: bool = not active.get("settled", true) and active.get("kind") in BATTLES
	if awaiting_battle != (not data.pending_battle.is_empty()):
		return false
	if awaiting_battle and (data.pending_battle.get("journey_step") != step \
			or data.pending_battle.position != data.actors.hero.position or data.pending_battle.npc != ""):
		return false
	if shop_active(data) != data.has("battle_shop"):
		return false
	if data.status == "won" and not journey.history.is_empty() and (step != journey.route.size() - 1 or not active.get("settled", false)):
		return false
	return not data.has("pending_victory") or (active.get("settled", false) and active.get("kind") in BATTLES)

static func _resolve(run: RefCounted, kind: String, roller: RandomNumberGenerator, stakes: int) -> void:
	var data: Dictionary = run.data
	var hero: Dictionary = run.actor("hero")
	var message := ""
	match kind:
		"rest":
			var restoration := _scaled(roundi(hero.hp_max * 0.25), stakes)
			hero.hp = mini(int(hero.hp_max), int(hero.hp) + restoration)
			message = "你在废弃的候灯室坐下。墙上的钟没有指针。"
		"chest":
			data.lamp_coins += _scaled(roller.randi_range(7, 11), stakes)
			message = "封存箱里有一袋灯铢。封条上的日期是明天。"
			var source := "journey:chest:%d" % int(data.journey.step)
			var relic := _grant_relic(run, source, run.relic_offer(source, Relics.DATA.keys(), 0.25 * SCALES[stakes]))
			if not relic.is_empty():
				message += " 箱底还有「%s」。" % Relics.DATA[relic].name
		"event":
			message = _event(run, roller, stakes)
	settle(run, message)

static func _event(run: RefCounted, roller: RandomNumberGenerator, stakes: int) -> String:
	var data: Dictionary = run.data
	var hero: Dictionary = run.actor("hero")
	match roller.randi_range(0, 3):
		0:
			var allies := Catalog.COMPANIONS.keys().filter(func(id): return not run.actor(id).joined and run.actor(id).hp > 0)
			allies.sort()
			if not allies.is_empty():
				var id: String = allies[roller.randi_range(0, allies.size() - 1)]
				var companion: Dictionary = run.actor(id)
				companion.position = hero.position
				var result: Dictionary = run.join_companion(id, "hero")
				run.add_companion_card(id)
				data.item_revision += 1
				var message := "你在封锁线外遇见%s。对方也不愿再等下一次钟响。" % companion.name
				if not result.relic.is_empty():
					_dismiss_intro(data, result.relic)
					message += " 你还获得了遗器「%s」。" % Relics.DATA[result.relic].name
				return message
		1:
			hero.hp = maxi(0, int(hero.hp) - _scaled(roundi(hero.hp_max * 0.16), stakes))
			if hero.hp == 0:
				data.status = "failed"
				data.flags.failure_reason = "闸水漫过台阶，你没能等到下一盏灯。"
				return data.flags.failure_reason
			return "过闸时铁栏坠落，擦伤了你的胳膊。"
		2:
			data.lamp_coins = maxi(0, int(data.lamp_coins) - _scaled(5, stakes))
			return "钱袋落水，几枚灯铢沉了下去。"
	data.lamp_coins += _scaled(5, stakes)
	return "你替一位老人递回退件。他把车钱塞进你手里。"

static func _grant_relic(run: RefCounted, source: String, offer: String) -> String:
	var relic: String = run.claim_relic_reward(source, offer, "hero", run.actor("hero").position)
	_dismiss_intro(run.data, relic)
	return relic

static func _dismiss_intro(data: Dictionary, id: String) -> void:
	data.relic_intros = data.relic_intros.filter(func(entry): return entry.id != id)

static func _draw(stakes: int, roller: RandomNumberGenerator, bias: String = "") -> String:
	var pool: Dictionary = POOLS[stakes]
	# Extra weight only when that encounter is possible at the chosen stake.
	var roll := roller.randi_range(1, 150 if pool.has(bias) else 100)
	if roll > 100:
		return bias
	for kind in pool:
		roll -= int(pool[kind])
		if roll <= 0:
			return kind
	assert(false, "Journey stake weights must sum to 100.")
	return "event"

static func _scaled(base: int, stakes: int) -> int:
	return roundi(base * SCALES[stakes])

static func _roller(seed_key: String, source: String) -> RandomNumberGenerator:
	var roller := RandomNumberGenerator.new()
	roller.seed = hash("journey:%s:%s" % [seed_key, source])
	return roller

static func _checkpoint(run: RefCounted, previous: Dictionary) -> Dictionary:
	var saved: Dictionary = run.save_game()
	if not saved.ok:
		run.data = previous
	else:
		run.changed.emit()
	return saved

static func _integer(value: Variant, lowest: int, highest: int) -> bool:
	return (value is int or value is float) and value >= lowest and value <= highest and value == floor(value)

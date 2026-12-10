extends RefCounted

const ManorQuestState = preload("res://persistence/manor_quest_state.gd")
const SPEAKER := "Радомир"
const INTRO := "Горан сказал, что ты надёжный человек. Я не ищу охотника за головами. Я ищу дочь."
const CASE_QUESTIONS := [
	{"slot": &"upper_right", "text": "Расскажи о ней.", "next": &"lord_heir", "remember": &"heir"},
	{"slot": &"lower_right", "text": "Чего ты ждёшь от меня?", "next": &"lord_request", "remember": &"request"},
	{"slot": &"left", "text": "Ещё вопросы", "next": &"lord_more_questions"},
]
const LINES := {
	&"lord_intro": {
		"text": INTRO,
		"choices": [
			{"slot": &"left", "text": "Разузнать", "next": &"lord_questions"},
			{"slot": &"upper_right", "text": "Покажи дорогу.", "next": &"lord_authorize"},
			{"slot": &"lower_right", "text": "Вернусь позже."},
		],
	},
	&"lord_questions": {"text": INTRO, "choices": CASE_QUESTIONS},
	&"lord_more_questions": {
		"text": INTRO,
		"choices": [
			{"slot": &"upper_right", "text": "Что мне заплатят?", "next": &"lord_pay", "remember": &"pay"},
			{"slot": &"lower_right", "text": "Другие вопросы", "next": &"lord_questions"},
			{"slot": &"left", "text": "Назад", "next": &"lord_intro"},
		],
	},
	&"lord_heir": {
		"text": "Мира хотела вернуть нашему дому доброе имя. Она нашла старую реликвию. После той ночи усадьба опустела. Я уверен, что она всё ещё там.",
		"show_choices": &"lord_more_questions",
	},
	&"lord_request": {
		"text": "Если то существо — Мира, верни её. В часовне хранились записи о старых обрядах. Ищи их, прежде чем решишь, как поступить.",
		"show_choices": &"lord_more_questions",
	},
	&"lord_pay": {
		"text": "За возвращение Миры — пятнадцать золотых и зелье. Если останется только избавить деревню от угрозы, получишь пять.",
		"show_choices": &"lord_more_questions",
	},
	&"lord_authorize": {
		"text": "Иди через бор. У развилки увидишь старую каменную стену. Я распоряжусь открыть проход. Запомни: я прошу спасти её.",
		"choices": [
			{"slot": &"upper_right", "text": "Я понял.", "action": &"authorize_manor"},
		],
	},
	&"lord_active": {
		"text": "В часовне могут быть ответы. Пожалуйста, не оставляй Миру там.",
		"choices": [
			{"slot": &"lower_right", "text": "Продолжу поиски."},
		],
	},
	&"lord_bribed": {
		"text": "Я узнал о твоей договорённости с Савелием. Нам больше не о чем говорить.",
		"choices": [
			{"slot": &"lower_right", "text": "Уйти."},
		],
	},
	&"lord_need_heir": {
		"text": "Ты видел Миру? Мне важно знать, что она может говорить и узнаёт людей.",
		"choices": [
			{"slot": &"lower_right", "text": "Вернусь в часовню."},
		],
	},
	&"lord_rescued": {
		"text": "Значит, она вернулась. Я уже не надеялся услышать эту новость. Вот обещанная плата.",
		"choices": [
			{"slot": &"upper_right", "text": "Принять награду.", "next": &"lord_complete_rescued", "action": &"claim_rescue_reward"},
			{"slot": &"lower_right", "text": "Вернусь позже."},
		],
	},
	&"lord_defeated": {
		"text": "Я надеялся на другой исход. Но деревня больше не под угрозой. Я выполню обещание.",
		"choices": [
			{"slot": &"upper_right", "text": "Принять пять золотых.", "next": &"lord_complete_defeated", "action": &"claim_defeat_reward"},
			{"slot": &"lower_right", "text": "Вернусь позже."},
		],
	},
	&"lord_complete_rescued": {
		"text": "Мира понемногу приходит в себя. Спасибо, что дал нашему дому ещё один шанс.",
		"choices": [
			{"slot": &"lower_right", "text": "До свидания."},
		],
	},
	&"lord_complete_defeated": {
		"text": "Я распоряжусь закрыть усадьбу. Оставь меня, пожалуйста.",
		"choices": [
			{"slot": &"lower_right", "text": "Уйти."},
		],
	},
	&"reward_no_space": {
		"speaker": "Награда",
		"text": "Награда пока не помещается в инвентарь. Освободи место и вернись. Ничего не было выдано.",
		"choices": [
			{"slot": &"lower_right", "text": "Понятно."},
		],
	},
	&"reward_save_error": {
		"speaker": "Награда",
		"text": "Не удалось сохранить результат. Награда не выдана. Попробуй ещё раз.",
		"choices": [
			{"slot": &"lower_right", "text": "Понятно."},
		],
	},
}


static func entry(quest: Dictionary) -> StringName:
	match quest.outcome:
		ManorQuestState.BRIBED:
			return &"lord_bribed"
		ManorQuestState.RESCUED:
			if quest.stage == ManorQuestState.COMPLETED:
				return &"lord_complete_rescued"
			if quest.stage == ManorQuestState.REPORT:
				return &"lord_rescued" if quest.heir_spoken else &"lord_need_heir"
		ManorQuestState.DEFEATED:
			if quest.stage == ManorQuestState.COMPLETED:
				return &"lord_complete_defeated"
			if quest.stage == ManorQuestState.REPORT:
				return &"lord_defeated"
	return &"lord_active" if ManorQuestState.has_permission(quest.stage) else &"lord_intro"

extends RefCounted

const ManorQuestState = preload("res://persistence/manor_quest_state.gd")
const SPEAKER := "Горан, управляющий"
const INTRO := "Ты уже помог деревне. Есть ещё одно дело, но здесь одного меча мало."
const CONTINUATION_NOTICE := "Поговорите с Радомиром. Его дом отмечен на мини-карте."
const LINES := {
	&"board": {
		"text": "У старого поместья снова слышали колокол. Управляющий Горан просит найти человека, способного разобраться в происходящем.",
		"choices": [
			{"slot": &"lower_right", "text": "Закрыть"},
		],
	},
	&"steward_intro": {
		"text": INTRO,
		"choices": [
			{"slot": &"left", "text": "Разузнать", "next": &"steward_questions"},
			{"slot": &"upper_right", "text": "Возьмусь.", "next": &"steward_accept"},
			{"slot": &"lower_right", "text": "Пока нет."},
		],
	},
	&"steward_questions": {
		"text": INTRO,
		"choices": [
			{"slot": &"upper_right", "text": "Что случилось?", "next": &"steward_case", "remember": &"manor_case"},
			{"slot": &"lower_right", "text": "Что за поместье?", "next": &"steward_place", "remember": &"manor_place"},
			{"slot": &"left", "text": "Назад", "next": &"steward_intro"},
		],
	},
	&"steward_case": {
		"text": "Люди обходят старую усадьбу стороной. Хозяин запрещает охотникам туда идти. Сначала поговори с ним.",
		"show_choices": &"steward_questions",
	},
	&"steward_place": {
		"text": "За Сосновым бором есть старая тропа. Радомир знает, куда она ведёт.",
		"show_choices": &"steward_questions",
	},
	&"steward_accept": {
		"text": "Найди Радомира. Он остановился в деревне. Скажи, что я тебя прислал.",
		"choices": [
			{"slot": &"upper_right", "text": "Пойду.", "action": &"accept_manor_quest"},
		],
	},
	&"steward_active": {
		"text": "Радомир расскажет больше. Не торопись с выводами.",
		"choices": [
			{"slot": &"lower_right", "text": "Понятно."},
		],
	},
	&"steward_bribed": {
		"text": "Мне сказали, ты отказался от дела. Жаль. Я рассчитывал, что ты доведёшь его до конца.",
		"choices": [
			{"slot": &"lower_right", "text": "Уйти."},
		],
	},
	&"steward_rescued": {
		"text": "Колокольный звон прекратился. Люди снова смогут ходить по старой тропе.",
		"choices": [
			{"slot": &"lower_right", "text": "Рад слышать."},
		],
	},
	&"steward_defeated": {
		"text": "Угроза миновала, но Радомиру теперь нелегко. Надеюсь, деревня успокоится.",
		"choices": [
			{"slot": &"lower_right", "text": "Понятно."},
		],
	},
}


static func entry(quest: Dictionary) -> StringName:
	match quest.outcome:
		ManorQuestState.RESCUED:
			return &"steward_rescued"
		ManorQuestState.DEFEATED:
			return &"steward_defeated"
		ManorQuestState.BRIBED:
			return &"steward_bribed"
	return &"steward_intro" if quest.stage == ManorQuestState.AVAILABLE else &"steward_active"

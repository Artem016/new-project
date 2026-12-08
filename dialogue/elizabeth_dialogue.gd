extends RefCounted

const START := &"greeting"
const SPEAKER := "Девочка"
const LINES := {
	&"greeting": {
		"speaker": "Девочка",
		"text": "Здравствуйте… А вы кто?",
		"choices": [
			{"slot": &"upper_right", "text": "Я путешественник, а ты?", "next": &"introduction"},
			{"slot": &"lower_right", "text": "Не твоё дело.", "next": &"apology"},
		],
	},
	&"introduction": {
		"speaker": "Элизабет",
		"text": "Меня зовут Элизабет.",
		"next": &"request",
	},
	&"apology": {
		"speaker": "Девочка",
		"text": "Извините, что спросила. Это было бестактно.",
		"next": &"request",
	},
	&"request": {
		"text": "Вы могли бы принести мою куклу? Я забыла её в Сосновом бору.",
		"choices": [
			{"slot": &"left", "text": "Разузнать", "next": &"questions"},
			{"slot": &"upper_right", "text": "Да, хорошо.", "next": &"accepted"},
			{"slot": &"lower_right", "text": "Ничего не обещаю.", "next": &"uncertain"},
		],
	},
	&"questions": {
		"text": "Что вы хотите узнать?",
		"choices": [
			{"slot": &"left", "text": "Назад", "next": &"request"},
			{"slot": &"upper_right", "text": "Почему ты её забыла?", "next": &"why", "remember": &"why"},
			{"slot": &"lower_right", "text": "Где именно её искать?", "next": &"where", "remember": &"where"},
		],
	},
	&"why": {
		"text": "Мы с родителями очень спешили уехать оттуда.",
		"show_choices": &"questions",
	},
	&"where": {
		"text": "В самом дальнем доме. Он стоит у края бора.",
		"show_choices": &"questions",
	},
	&"accepted": {
		"text": "Спасибо большое! Буду ждать.",
		"complete": true,
	},
	&"uncertain": {
		"text": "Буду благодарна, если она всё-таки попадётся вам на глаза.",
		"complete": true,
	},
	&"waiting": {
		"text": "Моя кукла осталась в самом дальнем доме в бору.",
	},
	&"found": {
		"text": "Вы вернулись! Вы нашли мою куклу?",
		"choices": [
			{"slot": &"upper_right", "text": "Да, вот твоя кукла.", "next": &"thanks", "action": &"return_doll"},
			{"slot": &"lower_right", "text": "Поговорим позже.", "next": &"later"},
		],
	},
	&"thanks": {
		"text": "Моя кукла! Спасибо большое, что вернули её. Вот, возьмите зелье здоровья.",
		"complete": true,
	},
	&"later": {
		"text": "Хорошо. Я буду здесь.",
	},
	&"returned": {
		"text": "Я так рада, что моя кукла снова со мной!",
	},
}

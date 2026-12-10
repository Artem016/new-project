extends RefCounted

const SPEAKER := "Савелий"
const OFFER := "Мы оба понимаем, что у этой усадьбы нет будущего. Я предложу тебе более простое дело: вернись в деревню и оставь её в покое."
const QUESTIONS := [
	{"slot": &"upper_right", "text": "Зачем тебе это?", "next": &"rival_motive", "remember": &"motive"},
	{"slot": &"lower_right", "text": "Сколько?", "next": &"rival_pay", "remember": &"pay"},
	{"slot": &"left", "text": "Назад", "next": &"rival_intro"},
]
const LINES := {
	&"diary": {
		"text": "Запись Миры. Савелий снова прислал предложение уступить усадьбу. Я отказалась. Сегодня попробую открыть реликвию в часовне. Если что-то пойдёт не так, пусть отец не винит себя.",
		"choices": [
			{"slot": &"lower_right", "text": "Закрыть", "action": &"read_diary"},
		],
	},
	&"inscription": {
		"text": "На камне изображены три печати. Надпись гласит: когда проклятая форма ослабевает, можно пробудить одну печать. Три пробуждённые печати разорвут чары. Если обычная игровая победа наступит раньше, спасти наследницу не удастся.",
		"choices": [
			{"slot": &"lower_right", "text": "Запомнить", "action": &"read_inscription"},
		],
	},
	&"rival_intro": {
		"speaker": SPEAKER,
		"text": OFFER,
		"choices": [
			{"slot": &"left", "text": "Разузнать", "next": &"rival_questions"},
			{"slot": &"upper_right", "text": "Согласен.", "next": &"rival_confirm"},
			{"slot": &"lower_right", "text": "Нет. Я закончу поручение.", "next": &"rival_reject"},
		],
	},
	&"rival_questions": {"text": OFFER, "choices": QUESTIONS},
	&"rival_motive": {
		"text": "Земля пропадает. Радомир держится за прошлое, а я могу вернуть сюда людей. Но пока он надеется, сделка невозможна.",
		"show_choices": &"rival_questions",
	},
	&"rival_pay": {
		"text": "Восемь золотых сейчас. Никаких обещаний на потом. Ты прекращаешь расследование.",
		"show_choices": &"rival_questions",
	},
	&"rival_confirm": {
		"speaker": "Подтверждение сделки",
		"text": "Принять 8 золотых и окончательно отказаться от спасения Миры? Задание завершится, награду Радомира получить будет нельзя.",
		"choices": [
			{"slot": &"upper_right", "text": "Принять подкуп.", "next": &"rival_after", "action": &"accept_manor_bribe"},
			{"slot": &"lower_right", "text": "Передумал.", "next": &"rival_intro"},
		],
	},
	&"rival_reject": {
		"text": "Что ж. Надеюсь, твоё решение не принесёт деревне новых бед.",
		"choices": [
			{"slot": &"upper_right", "text": "Прощай.", "action": &"reject_manor_bribe"},
			{"slot": &"lower_right", "text": "Мне нужно подумать."},
		],
	},
	&"rival_after": {
		"speaker": SPEAKER,
		"text": "Мы договорились. Усадьба больше не твоё дело.",
		"choices": [
			{"slot": &"lower_right", "text": "Уйти."},
		],
	},
	&"rival_refused": {
		"text": "Ты уже сделал выбор. Больше мне нечего предложить.",
		"choices": [
			{"slot": &"lower_right", "text": "Уйти."},
		],
	},
	&"reward_save_error": {
		"speaker": "Предложение Савелия",
		"text": "Не удалось сохранить результат. Награда не выдана. Попробуй ещё раз.",
		"choices": [
			{"slot": &"lower_right", "text": "Понятно."},
		],
	},
	&"reward_no_space": {
		"speaker": "Предложение Савелия",
		"text": "Награда пока не помещается в инвентарь. Освободи место и вернись. Ничего не было выдано.",
		"choices": [
			{"slot": &"lower_right", "text": "Понятно."},
		],
	},
}

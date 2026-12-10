extends RefCounted

const INSTRUCTIONS := "Отразите атаку на красном знаке и активируйте ближайшую печать (E). Три печати снимут проклятие. Обычная победа не спасёт Миру."
const LINES := {
	&"chapel_entry": {
		"text": INSTRUCTIONS,
		"choices": [
			{"slot": &"upper_right", "text": "Войти и дождаться ночи.", "action": &"start_manor_encounter"},
			{"slot": &"lower_right", "text": "Уйти пока."},
		],
	},
	&"heir_intro": {
		"text": "Колокол стих? Я помню только свет в часовне. Где мой отец?",
		"choices": [
			{"slot": &"upper_right", "text": "Он ждёт тебя.", "next": &"heir_reply"},
			{"slot": &"lower_right", "text": "Ты в безопасности.", "next": &"heir_reply"},
		],
	},
	&"heir_reply": {
		"text": "Спасибо. Я немного отдохну здесь, потом вернусь к нему. Скажи, что я жива.",
		"choices": [
			{"slot": &"lower_right", "text": "Скажу.", "action": &"speak_to_mira"},
		],
	},
	&"heir_repeat": {
		"text": "Передай отцу, что со мной всё в порядке.",
		"choices": [
			{"slot": &"lower_right", "text": "Хорошо."},
		],
	},
}

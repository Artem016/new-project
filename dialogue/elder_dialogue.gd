extends RefCounted

const SPEAKER := "Старик"
const LINES := {
	&"request": {
		"text": "Из моего дома украли кольцо. Оно осталось мне на память о жене. Поищи в домах деревни — вор мог спрятать его в сундуке.",
		"choices": [
			{"slot": &"upper_right", "text": "Я поищу кольцо.", "next": &"accepted", "action": &"accept_ring_quest"},
			{"slot": &"lower_right", "text": "Может быть, позже.", "next": &"later"},
		],
	},
	&"accepted": {"text": "Спасибо. Загляни в сундуки в соседних домах."},
	&"waiting": {"text": "Моё кольцо наверняка ещё в деревне. Посмотри в сундуках в домах."},
	&"later": {"text": "Если найдёшь его, приходи ко мне."},
	&"found": {
		"text": "У меня украли кольцо. Постой… Да ведь это оно! Ты нашёл его?",
		"choices": [
			{"slot": &"upper_right", "text": "Да, вот твоё кольцо.", "next": &"thanks", "action": &"return_ring"},
			{"slot": &"lower_right", "text": "Поговорим позже.", "next": &"later"},
		],
	},
	&"thanks": {"text": "Спасибо, что вернул кольцо. Возьми зелье здоровья. Оно тебе пригодится."},
	&"returned": {"text": "Спасибо ещё раз. Теперь кольцо снова у меня."},
	&"found_without_stone": {
		"text": "Это моё кольцо? Дай взглянуть, путник.",
		"choices": [
			{"slot": &"upper_right", "text": "Вот твоё кольцо.", "next": &"angry", "action": &"return_ring"},
			{"slot": &"lower_right", "text": "Поговорим позже.", "next": &"later"},
		],
	},
	&"angry": {"text": "Где камень?! Это была память о жене, а ты её испортил. Уходи. Слышишь? У дома что-то рычит."},
	&"returned_without_stone": {"text": "Я просил вернуть моё кольцо целым. Нам больше не о чем говорить."},
}

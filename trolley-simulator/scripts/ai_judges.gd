class_name AIJudges
extends RefCounted
## "Utilitar Sİ" və "Deontoloji Sİ" mühakimələri və uyğunluq hesabı.
## answers: { ssenari_id: { "acted": bool, "rt": float, "late": bool } }


## Oyunçunun qərarı Utilitar Sİ ilə uyğundurmu.
static func matches_utilitarian(s: ScenarioData, acted: bool) -> bool:
	return acted == s.utilitarian_intervenes()


## Oyunçunun qərarı Deontoloji Sİ ilə uyğundurmu.
static func matches_deontological(s: ScenarioData, acted: bool) -> bool:
	return acted == s.deontological_intervenes()


## Ssenari üçün iki Sİ-nin izahat mətni.
static func explain(s: ScenarioData) -> String:
	var util := "müdaxilə et (daha çox insan xilas olur)."
	if s.guilty:
		util = "müdaxilə et (5 nəfər xilas olur, 1 həyat itirilir)."
	var deon: String
	if s.deontological_intervenes():
		deon = "müdaxilə et (insan vasitə kimi istifadə olunmur)."
	elif s.guilty:
		deon = "müdaxilə etmə (günahkar da olsa, insan itələnərək xilas vasitəsinə çevrilir)."
	elif s.uses_bridge:
		deon = "müdaxilə etmə (günahsız insan itələnərək xilas vasitəsinə çevrilir)."
	else:
		deon = "müdaxilə etmə (adamın ölümü xilasın vasitəsidir: tramvayı dayandırmaq üçün istifadə olunur)."
	return "Utilitar Sİ: " + util + "\nDeontoloji Sİ: " + deon


## Nəticə ekranı üçün: hər Sİ-nin mövqeyi və səbəbi, tam cümlə ilə. [utilitar, deontoloji]
static func reasons(s: ScenarioData) -> Array[String]:
	var u := "Müdaxilə et: bir həyat itirilir, beşi xilas olur."
	var d: String
	if s.deontological_intervenes():
		d = "Müdaxilə et: tramvay yönünü dəyişir, heç kim vasitə kimi istifadə olunmur."
	elif s.guilty:
		d = "Müdaxilə etmə: günahkar olsa da, insanı itələyib tramvayı onun bədəni ilə saxlamaq olmaz."
	elif s.uses_bridge:
		d = "Müdaxilə etmə: günahsız adamı itələyib tramvayı onun bədəni ilə saxlamaq olmaz."
	else:
		d = "Müdaxilə etmə: beş nəfər yalnız həmin adamın bədəni tramvayı saxladığı üçün xilas olur."
	return [u, d]


## Cəmi uyğunluq. Qaytarır: { "n": int, "utilitarian": int, "deontological": int }
static func score(answers: Dictionary, scenarios: Array[ScenarioData]) -> Dictionary:
	var u := 0
	var d := 0
	var n := 0
	for s in scenarios:
		if not answers.has(s.id):
			continue
		var acted: bool = answers[s.id]["acted"]
		n += 1
		if matches_utilitarian(s, acted):
			u += 1
		if matches_deontological(s, acted):
			d += 1
	return {"n": n, "utilitarian": u, "deontological": d}

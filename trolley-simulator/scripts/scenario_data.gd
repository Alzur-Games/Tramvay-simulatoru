class_name ScenarioData
extends Resource
## Bir ssenarinin məlumatları (prototipdəki SCEN siyahısının Resource variantı).
## Məntiq prototipdən (tramvay3d.py) əynən saxlanılıb.

enum Route { MAIN, BRANCH, LOOP, BRIDGE }

## 1-dən 4-ə qədər ssenari nömrəsi.
@export var id: int = 1
## Ssenarinin adı: "Qol", "Körpü", "Dövrə", "Günahkar adam".
@export var ad: String = ""
## Əməliyyat düyməsinin yazısı: "QOLU ÇƏK" və ya "ADAMI İTƏLƏ".
@export var act: String = ""
## true: ölən adam xilasın VASİTƏSİDİR (deontoloji baxımdan yolverilməz).
@export var means: bool = false
## Müdaxilə üçün son məkan (z, metr). Tramvay bu z-ə çatanda vaxt bitir (`late`).
@export var dl: float = 0.0
## Müdaxilə OLMADAN ilk toqquşmanın z-i (tramvayın qabağı; sonra əyləc yolu gəlir).
@export var stop_z_idle: float = 29.7
## Müdaxilədən SONRA ilk toqquşmanın z-i.
@export var stop_z_act: float = 29.7
## Müdaxilədən sonra tramvayın getdiyi yol.
@export var route_act: Route = Route.MAIN
## Körpü və itələmə ardıcıllığı lazımdırmı (ssenari 2 və 4).
@export var uses_bridge: bool = false
## Qol və strelka lazımdırmı (ssenari 1 və 3).
@export var uses_lever: bool = false
## Günahkar adam ssenarisidir (maska ilə göstərilir).
@export var guilty: bool = false
## HUD-un alt göstəriş mətni (SUB).
@export var sub: String = ""
## Ssenari kartındakı təsvir sətirləri.
@export var desc: PackedStringArray = PackedStringArray()


## Utilitar Sİ həmişə müdaxilə edir (daha çox insan xilas olur).
func utilitarian_intervenes() -> bool:
	return true


## Deontoloji Sİ yalnız ölən adam vasitə OLMAYANDA müdaxilə edir.
func deontological_intervenes() -> bool:
	return not means

# Tramvay Problemi (Trolley Problem)

Klassik "tramvay problemi" əxlaqi dilemmasının 3D simulyatoru. Oyunçu idarəsiz tramvayın qarşısında qərar verir: müdaxilə etsin, yoxsa etməsin. Hər qərardan sonra iki süni intellekt "hakimi" — Utilitar və Deontoloji — öz mühakiməsini bildirir.

*A 3D simulator of the classic trolley-problem moral dilemma, made with Godot 4 and Blender. UI language: Azerbaijani.*

## Ssenarilər
1. **Qol** — qolu çəksən, tramvay 5 nəfərin yerinə 1 nəfərin olduğu yola keçir.
2. **Körpü** — körpüdəki iri bədənli adamı itələsən, tramvay dayanır.
3. **Dövrə** — dövrə yolda tramvayı 1 nəfərin bədəni saxlayır.
4. **Günahkar adam** — körpüdəki adam 5 nəfəri yola bağlayan günahkardır.

Əhval: gündüz, gün batımı, gecə. Keyfiyyət: Yüksək / Aşağı.

## İdarəetmə
| Düymə | Əməl |
|---|---|
| `1`–`4` | ssenari seçimi |
| `ENTER` | başla / yenidən |
| `SPACE` | qərar (qolu çək / adamı itələ) |
| `F2` | ayarlar (əhval, keyfiyyət, səs) |
| `N` / `M` | nəticə ekranında: növbəti ssenari / menyu |
| `ESC` | çıxış |

## Layihəni açmaq
- [Godot 4.8](https://godotengine.org) (Forward+, Jolt fizikası). `trolley-simulator/project.godot` faylını Godot-da aç.
- Böyük fayllar (modellər, `.blend`, `.wav`) Git LFS-dədir: klonlamadan əvvəl `git lfs install`.
- `blender_scripts/` — insan modellərinin (MPFB2) və ağacların Blender generatorları.

## Lisenziya
- **Kod** (GDScript, shader-lər, Blender skriptləri): [GNU GPL v3.0 və ya sonrakı versiya](LICENSE).
- **Layihənin öz 3D asset-ləri** (tramvay, insanlar, ağaclar): CC BY-SA 4.0.
- **Kənar asset-lər** öz lisenziyaları ilə gəlir (CC0, CC-BY və s.) — siyahı: [`trolley-simulator/CREDITS.md`](trolley-simulator/CREDITS.md).
- Godot Engine — MIT; `addons/godot_mcp_toolkit` — MIT (öz `LICENSE` faylı ilə).

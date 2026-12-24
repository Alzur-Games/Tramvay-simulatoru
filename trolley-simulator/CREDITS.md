# CREDITS

## Kod
- Lisenziya: GNU GPL v3.0 və ya sonrakı versiya (repo kökündəki `LICENSE`).
- Oyun məntiqi ilkin prototipdən (Python/Ursina) götürülmüş ideyalara əsaslanır və tamamilə Godot 4 / GDScript-də yenidən yazılıb. Ursina istifadə olunmur.

## Şrift
- `assets/fonts/font.ttf` (DejaVu Sans, Azərbaycan hərfləri üçün; DejaVu / Bitstream Vera lisenziyası).

- `assets/fonts/overpass.ttf` (Overpass, müəlliflər Delve Withrington, Dave Bailey, Thomas Jockin; SIL Open Font License 1.1).

## 3D asset-lər və teksturalar
- Layihənin öz modelləri (tramvay, insanlar, ağaclar) və onların teksturları: CC BY-SA 4.0. Kənar modellər aşağıda öz lisenziyaları ilə.
- Svetofor (`assets/models/signal_real.glb`): svetofor modeli, müəllif Badboy17Aiden, Sketchfab (UID `19a176596eb94d5e832cd12083a1cd4c`), lisenziya CC-BY (Creative Commons Attribution). Dəyişikliklər: linzalar 3 ayrı materiala bölünüb, gövdədən emissive çıxarılıb, tək mesh kimi birləşdirilib, origin dirək dibinə köçürülüb.

- Tramvay (`assets/models/tram_real_head.glb`, `tram_real_mid.glb`, `tram_real_tail.glb`): layihənin öz modelidir, `tranvay.png` paftası əsasında Blender-də sıfırdan yaradılıb (3 gövdə hissəsi, 30 m, kənar mənbə yoxdur).
- Ağaclar (`assets/models/tree_real_a.glb` çinar, `tree_real_b.glb` sərv, `tree_real_c.glb` cökə): layihənin öz modelləri, Blender-də prosedural yaradılıb (yarpaq və qabıq teksturları da prosedural çəkilib; generator `blender_scripts/tree_gen2.py`), kənar mənbə yoxdur.
- İnsanlar (`assets/models/people/V0..V12.glb`, `HEAVY.glb`, `HEAVY_GUILTY.glb`): bədən MPFB2 (MakeHuman for Blender, MakeHuman baza modeli və hədəfləri CC0) ilə yaradılıb; geyim, saç, göz, aksesuar və bütün teksturlar layihənin öz generatoru ilə (`blender_scripts/mpfb_gen.py`, parametrlər `blender_scripts/mpfb_people.py`) layihə müəllifinin xarakter paftaları (`pafta_insan/*.png`) əsasında qurulub; skelet və animasiyalar layihənin əvvəlki `person.glb` modelindəndir. `person_real.glb` (əvvəlki öz modelimiz) ehtiyat kimi qalır.

Poly Haven (https://polyhaven.com), hamısı CC0 (public domain, atribusiya tələb olunmur, minnətdarlıq üçün qeyd olunur):
- Küçə lampası (`lamp_real.glb`): `street_lamp_01`, müəllif Josh Dean. Dəyişikliklər: ampulə emissive, şüşə şəffaflığı bişirilib.
- Skamya (`bench_real.glb`): `modular_street_seating`, müəllif Stuart Attenborrow. Dəyişikliklər: bir skamya hissələrdən yığılıb, tək mesh.
- Zibil qabı (`bin_real.glb`): `metal_trash_can`, müəllif GurJas Studios. Dəyişikliklər: qabıq, tutacaq, qapaq birləşdirilib.
- Kondisioner (`aircon_real.glb`): `exterior_aircon_unit`, müəllif Monsta3D.
- Fasad modulları (`facade_door_a.glb`, `facade_door_b.glb`, `facade_shop.glb`): `modular_urban_apartments_facade`, müəllif James Ray Cock. Dəyişikliklər: divar, qapı/pəncərə və trim modulları tək meshə birləşdirilib, arxasına tünd lobbi səthi əlavə edilib.
- Səth teksturaları (`assets/textures/`): `cobblestone_pavement` (Charlotte Baglioni, yol), `rectangular_paving` (Dimitrios Savva, səki), `painted_plaster_wall` (Amal Kumar, suvaq), `roof_slates_02` (Rob Tuytel, dam), `gravel_floor_02` (Jenelle van Heerden, Dimitrios Savva, ballast). Dəyişikliklər: 1K–2K ölçü, normal + roughness + hündürlük bir faylda birləşdirilib.
- Səma (`sky_day.hdr`, `sky_sunset.hdr`): `kloofendal_48d_partly_cloudy_puresky`, `kloppenheim_06_puresky` (Greg Zaal, Jarod Guest). Dəyişikliklər: yalnız yuxarı yarımkürə, günəşin parlaqlığı məhdudlaşdırılıb.

## Alətlər
- Godot Engine (MIT), Blender (GPL).

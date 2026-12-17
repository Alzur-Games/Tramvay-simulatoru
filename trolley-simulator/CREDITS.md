# CREDITS

## Kod
- Oyun məntiqi ilkin prototipdən (Python/Ursina) götürülmüş ideyalara əsaslanır və tamamilə Godot 4 / GDScript-də yenidən yazılıb. Ursina istifadə olunmur.

## Səslər (`audio/`)
Mənbələr və lisenziyalar `audio/README.txt` faylında göstərilib
(Mixkit, BigSoundBank, OpenGameArt, BudgetPixel). Yekun buraxılışdan əvvəl hər faylın lisenziyası təsdiqlənəcək.
- Qadın qışqırığı (`audio/scream_f.ogg`, 2026-12-17): layihə müəllifinin öz səs yazısı (`scream.ogg`), layihə ilə birlikdə yayılır. Səviyyə kişi `scream.wav`-a uyğunlaşdırılıb (səsli hissənin RMS-i -16.7 dBFS), sükut kəsilib, qısa fade-in/out, mono.

## Şrift
- `assets/fonts/font.ttf` (DejaVu Sans, Azərbaycan hərfləri üçün; DejaVu / Bitstream Vera lisenziyası).

## 3D asset-lər və teksturalar
- Blender-də prosedural yaradılır; kənar mənbə istifadə olunduqca bura əlavə ediləcək.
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

## Alətlər
- Godot Engine (MIT), Blender (GPL).

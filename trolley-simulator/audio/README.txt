SƏS FAYLLARI (bu qovluğa qoy)

Fayl adı = hadisə adı. Format: .wav, .ogg (tövsiyə) və ya .mp3.
Eyni hadisə üçün bir neçə variant qoya bilərsən (scream.wav, scream2.wav, scream3.wav ...),
hər dəfə təsadüfi biri seçilir. Fayl yoxdursa həmin səs çalınmır.

  roll     relsdə tramvay hərəkəti. Fasiləsiz təkrarlanır (5-20 san. uğultu/relsdə gedən tramvay)
  horn     tramvay siqnalı / zəngi (qısa, 1-3 san.)
  scream   kişi qışqırığı (1-3 san.; bir neçə variant ola bilər)
  scream_f qadın qışqırığı (qadın modelləri vurulanda; fayl yoxdursa kişi səsi çalınır). Mənbə: CREDITS.md
  crunch   toqquşma / sümük çatı "xırç" (qısa; uzun fayl 1,5 saniyədən sonra kəsilir)
  lever    qolun çəkilməsi (istəyə bağlı, qısa metal klik)

Pulsuz mənbələr:
  Mixkit (lisenziya: Mixkit License, atribusiya lazım deyil)
    Tramvay:  https://mixkit.co/free-sound-effects/tram/
    Qatar siqnalı ("Distant train horn"): https://mixkit.co/free-sound-effects/train/
    Qışqırıq: https://mixkit.co/free-sound-effects/scream/  (həmçinin /hurt/ və /voices/)
  BigSoundBank (CC0): tramvay https://bigsoundbank.com/tram-interior-1-s3525.html
                      sümük https://bigsoundbank.com/bones-cracking-s0596.html
  OpenGameArt (lisenziyanı səhifədə yoxla):
    https://opengameart.org/content/deep-bone-crackbreak-sfx   (CC0)
    https://opengameart.org/content/fleshy-bone-breaksnap-sfx
  BudgetPixel (atribusiya lazım deyil): "Tram Bell Ding", "Sharp Bone Snap"
    https://budgetpixel.com/sfx/tram-bell-ding-b5e4e802
    https://budgetpixel.com/sfx/sharp-bone-snap-a320c593

Mixkit .mp3 verir. Oyun mp3-ü oxuya bilməsə, .wav/.ogg-ə çevir (məsələn Audacity ilə).

LAYİHƏNİN ÖZ SƏSLƏRİ
  lever.wav  Bu layihə üçün sıfırdan sintez edilib (xarici qeyd/nümunə istifadə olunmayıb): iki qısa "klik-klak",
             hər biri süzülmüş səs-küy partlayışı + 4 qeyri-harmonik sürətlə sönən sinus tonu (1850/2960/4380/6100 Hz).
             44,1 kHz, mono, 16-bit, 0,22 s. Generator: scripts/gen_lever_wav.gd (deterministik; eyni nəticəni təkrar verir).
             Müəllif hüququ: layihə müəllifinə məxsusdur; lisenziya CC0 (heç bir atribusiya tələb olunmur).

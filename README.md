# Tramvay Simulatoru — Tramvay Problemi (Trolley Problem Simulator)

[![Son versiya](https://img.shields.io/github/v/release/Alzur-Games/Tramvay-simulatoru?label=versiya&color=f5c800)](https://github.com/Alzur-Games/Tramvay-simulatoru/releases/latest)
[![Endirmələr](https://img.shields.io/github/downloads/Alzur-Games/Tramvay-simulatoru/total?label=endirm%C9%99l%C9%99r&color=1b1d20)](https://github.com/Alzur-Games/Tramvay-simulatoru/releases)
[![Lisenziya: GPL-3.0](https://img.shields.io/badge/lisenziya-GPL--3.0-blue)](LICENSE)
[![Godot 4](https://img.shields.io/badge/Godot-4-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org)
![Windows | Linux](https://img.shields.io/badge/platforma-Windows%20%7C%20Linux-555)

**Sayt:** [alzur-games.github.io/Tramvay-simulatoru](https://alzur-games.github.io/Tramvay-simulatoru/) · **English:** [Trolley Problem Simulator](https://alzur-games.github.io/Tramvay-simulatoru/en/) · **Endir:** [Releases](https://github.com/Alzur-Games/Tramvay-simulatoru/releases/latest) · [itch.io](https://alzur-games.itch.io/trolley-problem-simulator)

**Tramvay simulatoru** — klassik "tramvay problemi" əxlaqi dilemmasının pulsuz 3D simulyatoru (tramvay problemi oyunu). Oyunçu idarəsiz tramvayın qarşısında qərar verir: müdaxilə etsin, yoxsa etməsin. Hər qərardan sonra iki süni intellekt "hakimi" — Utilitar və Deontoloji — öz mühakiməsini bildirir. Windows və Linux üçün pulsuzdur, mənbə kodu açıqdır.

> **English:** *Tramvay Problemi* is a free, open-source **3D trolley problem simulator** game for Windows and Linux, made with Godot 4 and Blender. A runaway trolley is heading towards five people — will you pull the lever? Four classic scenarios (Lever, Footbridge, Loop, Guilty man), three times of day, and two AI judges (Utilitarian and Deontological) who evaluate your decision. In-game language: Azerbaijani. → [English page](https://alzur-games.github.io/Tramvay-simulatoru/en/) · [itch.io](https://alzur-games.itch.io/trolley-problem-simulator)

![Ana ekran — gün batımı](docs/screenshots/01-menyu-gun-batimi.jpg)

## Endir və oyna
[Releases](https://github.com/Alzur-Games/Tramvay-simulatoru/releases/latest) səhifəsindən öz sisteminə uyğun faylı endir (GitHub yavaş yükləyirsə: [itch.io](https://alzur-games.itch.io/trolley-problem-simulator) — itch tətbiqi ilə avtomatik yeniləmə). İki versiya var:

- **Standart** — ayrıca (xarici) NVIDIA / AMD videokartı olan kompüterlər üçün, bütün effektlərlə.
- **Yüngül** — yalnız prosessora daxili videokart (Intel UHD / Iris, AMD Radeon Graphics) olan və ya zəif kompüterlər üçün: sadələşdirilmiş qrafika (OpenGL), rəvan işləyir.

| Versiya | Sistem | Fayl | Quraşdırma |
|---|---|---|---|
| Standart | Windows 10/11 | `TramvayProblemi-v1.3.0-windows-setup.exe` | İşə sal və addımları izlə. Start menyusunda və iş masasında qısayol yaranır; "Proqramlar" siyahısından silinir. |
| Standart | Ubuntu / Mint / Debian | `tramvay-problemi_1.3.0_amd64.deb` | İki klik, və ya terminal (aşağıda) |
| Standart | Arch / CachyOS / Manjaro | `tramvay-problemi-1.3.0-1-x86_64.pkg.tar.zst` | Terminal (aşağıda) |
| Standart | Digər Linux | `TramvayProblemi-v1.3.0-linux-x86_64.tar.gz` | Aç və `./install.sh` (root lazım deyil). Silmək: `~/.local/share/tramvay-problemi/uninstall.sh --uninstall` |
| Yüngül | Windows 10/11 | `TramvayProblemi-v1.3.0-windows-yungul-setup.exe` | Standart kimi |
| Yüngül | Linux | `TramvayProblemi-v1.3.0-linux-x86_64-yungul.tar.gz` | Aç və `./install.sh` |
| — | Windows (portativ) | `TramvayProblemi-v1.3.0-windows-x86_64.zip`, `…-yungul.zip` | Quraşdırmadan: aç və `TramvayProblemi.exe`-ni işə sal. |

**Arch / CachyOS / Manjaro:**
```bash
curl -LO https://github.com/Alzur-Games/Tramvay-simulatoru/releases/latest/download/tramvay-problemi-1.3.0-1-x86_64.pkg.tar.zst
sudo pacman -U tramvay-problemi-1.3.0-1-x86_64.pkg.tar.zst
```

**Ubuntu / Mint / Debian:**
```bash
wget https://github.com/Alzur-Games/Tramvay-simulatoru/releases/latest/download/tramvay-problemi_1.3.0_amd64.deb
sudo apt install ./tramvay-problemi_1.3.0_amd64.deb
```

Sistem tələbləri: 64-bit Windows 10+ və ya Linux. Standart: Vulkan və ya DirectX 12 dəstəkli videokart. Yüngül: OpenGL 3.3 dəstəkli istənilən videokart. Oyun ekrana sığan pəncərədə açılır (`F11` — tam ekran); `F2` ayarları, `F3` diaqnostika panelini (FPS, videokart) açır.

## Ssenarilər
1. **Qol** — qolu çəksən, tramvay 5 nəfərin yerinə 1 nəfərin olduğu yola keçir.
2. **Körpü** — körpüdəki iri bədənli adamı itələsən, tramvay dayanır.
3. **Dövrə** — dövrə yolda tramvayı 1 nəfərin bədəni saxlayır.
4. **Günahkar adam** — körpüdəki adam 5 nəfəri yola bağlayan günahkardır.

Əhval: gündüz, gün batımı, gecə. Keyfiyyət: Yüksək / Aşağı.

## Görüntülər

### Üç vaxt: gündüz, gün batımı, gecə (ssenari 1 — Qol)
| Gündüz | Gün batımı | Gecə |
|---|---|---|
| ![Qol — gündüz](docs/screenshots/10-qol-gunduz.jpg) | ![Qol — gün batımı](docs/screenshots/11-qol-gun-batimi.jpg) | ![Qol — gecə](docs/screenshots/12-qol-gece.jpg) |

### Ssenarilər
| 2. Körpü — körpüdən birinci şəxs | 2. Körpü — nəticə |
|---|---|
| ![Körpü](docs/screenshots/20-korpu-gun-batimi.jpg) | ![Körpü — nəticə](docs/screenshots/21-korpu-netice-gunduz.jpg) |

| 3. Dövrə — gecə | 3. Dövrə — nəticə və Sİ hakimləri |
|---|---|
| ![Dövrə — gecə](docs/screenshots/31-dovre-gece.jpg) | ![Dövrə — nəticə](docs/screenshots/30-dovre-netice-gunduz.jpg) |

| 4. Günahkar adam — gecə | 4. Günahkar adam — nəticə |
|---|---|
| ![Günahkar adam — gecə](docs/screenshots/40-gunahkar-gece.jpg) | ![Günahkar adam — nəticə](docs/screenshots/41-gunahkar-netice-gun-batimi.jpg) |

### Menyu və ayarlar
| Ana ekran — gündüz | Ana ekran — gecə | Ayarlar |
|---|---|---|
| ![Menyu — gündüz](docs/screenshots/02-menyu-gunduz.jpg) | ![Menyu — gecə](docs/screenshots/03-menyu-gece.jpg) | ![Ayarlar](docs/screenshots/04-ayarlar.jpg) |

## İdarəetmə
| Düymə | Əməl |
|---|---|
| `1`–`4` | ssenari seçimi |
| `ENTER` | başla / yenidən |
| `SPACE` | qərar (qolu çək / adamı itələ) |
| `F2` | ayarlar (əhval, keyfiyyət, ekran, səs) |
| `F11` / `Alt+Enter` | tam ekran ↔ pəncərə |
| `F3` | diaqnostika paneli (FPS, videokart, qrafika rejimi, ekran) |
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

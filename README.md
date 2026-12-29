# Fairy Village — 3D Peri Köyü (Godot 4)

Pixie Hollow esintili, pastel tonlu bir 3D peri köyü kurma oyunu.
Godot 4.7 ve GDScript ile yapıldı.

📽️ **Sunum:** [sunum/Peri_Koyu_Oyun_Sunumu.pdf](sunum/Peri_Koyu_Oyun_Sunumu.pdf)

## Çalıştırma
1. Godot 4.7'yi aç → **Import** → bu klasördeki `project.godot` dosyasını seç.
2. **F5** ile oyunu başlat (ana sahne: `scenes/main.tscn`).

## Kontroller
| Tuş | Eylem |
|---|---|
| W A S D | Hareket (kameranın baktığı yöne göre) |
| Fare | Kamerayı döndür |
| Space / Ctrl (veya C) | Yüksel / alçal |
| B | İnşa menüsünü aç/kapat |
| E | Yakındaki periyle konuş / toz ver / hediye al |
| F3 (basılı tut) | Test: zamanı hızlı ilerlet |
| F4 | Test: yağmuru başlat / durdur |
| Sol tık | Binayı yerleştir |
| Sağ tık | Yerleştirmeyi iptal et |
| Esc | Fareyi serbest bırak (tıklayınca geri yakalanır) |

## MVP içeriği (Aşama 1)
- Düz yeşil arazide süzülen peri: yerçekimi yok, kanatlar çırpar, ışık saçar
- Perinin arkasında ışık tozu izi (GPUParticles3D, hıza göre yoğunlaşır)
- SpringArm3D ile 3. şahıs kamera: yumuşak takip eder, duvarlardan geçmez
- 10 kümede toplam 30 ışık tozu: yere yakın, her biri 5 toz, 30 sn sonra yeniden belirir
- Mıknatıs: peri ~4.5 m yaklaşınca toz ona doğru süzülür
- Peri boşta kalınca yüzünü kameraya döner; oyun yüz yüze başlar
- Açılış: pembe perdeden yumuşak geçiş ve "Peri Köyüne Hoş Geldin!" yazısı
- Çiçek tarlaları, minik mantarlar, kelebekler, yaşlı ağaçtan düşen pembe yapraklar
- HUD'da toz sayacı ve kısa bildirimler
- **Köylü periler:** her mantar eve rastgele isim ve renkte bir peri taşınır, evinin
  çevresinde süzülür; yaklaşınca sana döner, el sallar ve konuşur
- **Bilge Peri Lila:** yaşlı ağacın yanında durur, güncel görevi anlatır
- **Görevler:** 8 adımlık görev zinciri (sağ üstte), her biri toz ödülü verir;
  tamamlanınca peri el sallar ve pırıltı saçar
- **Perini Yarat:** oyun başında dönen 3D önizlemeyle isim, saç modeli (topuz, iki topuz,
  at kuyruğu, uzun) ve rengi, elbise (klasik, kabarık tütü, yaprak) ve rengi, kanat biçimi
  (kelebek, yusufçuk, yuvarlak) ve rengi, göz rengi ve aksesuar (taç, saç çiçeği, fiyonk)
  seçilir; "Rastgele" ile karışık bir peri. Köylüler de rastgele modellerle gelir.
- **Peri yetenekleri:** Perini Yarat'tan sonra seçilir ve oynanışı değiştirir —
  Işık (2× mıknatıs), Bahçe (ucuz bahçe, 2× çiçek), Rüzgâr (%40 hızlı uçuş),
  Tamirci (tüm binalar %20 ucuz). Kanatlar yeteneğin rengini alır.
- **Dilekler ve kalpler:** köylülerin de yeteneği var; ara sıra dilek tutarlar
  (başlarında **!**): yakınlarına bina, toz getirme ya da komşuya selam iletme.
  Dilek gerçekleşince kalp kazanırlar (en çok 5). Mutlu periler zamanla toz
  biriktirir (**★**); E ile alırsın.
- **Gün/gece döngüsü:** bir gün 8 dakika (şafak, gündüz, altın saat, alacakaranlık,
  gece). Gece yıldızlar ve ateş böcekleri çıkar, fenerler ve pencereler parlar,
  köylüler evlerine girip uyur; ışık tozları iki kat değerlidir.
- **Hava durumu:** ara sıra hafif yağmur yağar; gündüz dinerse gökkuşağı çıkar ve
  15 değerinde gökkuşağı tozları düşer (gökkuşağı solunca kaybolurlar).
- **Köy mutluluğu:** köylülerin kalpleri, peri sayısı, bahçeler ve fenerlerden 0-100
  puan (bekleyen dilekler biraz düşürür). Seviyeler: Sakin → Neşeli → Mutlu →
  Çok Mutlu → Masalsı; her yeni seviye toz ödülü verir. Köy mutlulaştıkça çevrede
  900'e kadar çiçek açar, kelebekler çoğalır, ışıklar parlar, ışık zerreleri artar.
- **Yetenek seviyeleri (1-5):** yeteneğe uygun işler XP verir (ışık: toz toplamak,
  bahçe: bahçe kurmak/sulamak, rüzgâr: halka yarışı, tamirci: inşa; herkes: dilek).
  Her seviye yeteneğin etkisini artırır (ör. ışık mıknatısı 3 kata, tamirci indirimi %40'a).
- **Halka Yarışı:** yaşlı ağacın yanındaki pembe halkadan geç; 60 saniyede 12 altın
  halkanın hepsinden geçmeye çalış. Hızlı bitirene daha çok toz, rekor kırana bonus.
- **Bahçe Sulama:** bir çiçek bahçesinde E'ye bas, damla çiçeğe gelince Space.
  Sulanan bahçe o gün köyün mutluluğunu artırır; her bahçe günde bir kez sulanır.
- **Bölgeler:** köyün kenarındaki tabelalar yolu gösterir. İlk girişte büyük başlık çıkar.
  - *Şelale Vadisi* (kuzey): pastel kayalık yar, şelale, nilüferli gölet, sis.
  - *Fısıltı Ormanı* (batı): uzun ağaçlar, geceleri parlayan dev mantarlar, sporlar.
  - *Kristal Mağara* (doğu): kristallerle aydınlanan, içine uçulabilen mağara.
- **Gizli ışık tozu yuvaları (5):** her biri 40 toz, bir kez bulunur; üstlerinden
  yükselen soluk pırıltılar ipucu verir. Peri haritanın kenarından dışarı uçamaz.
- İnşa menüsü: Mantar Ev (50), Çiçek Bahçesi (30), Işık Feneri (70)
- Her yeni binanın çevresinde çiçekler ve küçük ağaçlar filizlenir
- Golden hour gökyüzü, sis, glow, havada uçuşan ışık zerreleri, toon shading

## Dosya yapısı
```
scenes/
  main.tscn                 Her şeyi bir araya getiren ana sahne
  player/fairy.tscn|.gd     Oyuncu perisi: hareket, kamera, toz izi
  player/fairy_model.tscn   Ortak peri görünümü (renkler, kanat, el sallama)
  npc/villager.tscn|.gd     Köylü peri ve rehber Lila
  world/terrain.tscn        Zemin, yaşlı ağaç, dere, tepeler
  world/environment.tscn    Gökyüzü, güneş/ay, sis, uçuşan zerreler
  world/day_night.gd        Gün döngüsü, yıldızlar, ateş böcekleri, gece ışıkları
  world/elder_tree.gd       Kapılı, pencereli yaşlı çiçek ağacı
  buildings/*.tscn          Binalar (görselleri "Model" düğümü altında)
  ui/hud.tscn|.gd           Toz sayacı ve bildirimler
  ui/build_menu.tscn|.gd    İnşa menüsü
  ui/character_creator.gd   Perini Yarat ekranı (3D önizleme + görünüm seçenekleri)
  ui/talent_picker.tscn|.gd Perini Yarat'tan sonraki yetenek seçim ekranı
scripts/
  game_manager.gd           Autoload: toz bakiyesi, bina tanımları, sayaçlar, input map
  quest_manager.gd          Autoload (Quests): görev zinciri ve ödüller
  villager_manager.gd       Yeni mantar evlere peri taşır
  weather.gd                Yağmur, gökkuşağı ve gökkuşağı tozları
  village_mood.gd           Köy mutluluğu puanı, seviyeler ve ödüller
  ring_race.gd              Halka yarışı mini oyunu
  watering_game.gd          Bahçe sulama ritim oyunu
  region_tracker.gd         Bölge keşfi, tabelalar, bölge dışındaki gizli yuvalar
  dust_nest.gd              Gizli ışık tozu yuvası
scenes/world/regions/       waterfall.gd, forest.gd, crystal_cave.gd
  pixie_dust.gd             Toplanabilir ışık tozu (görselini kendisi kurar, mıknatıslı)
  dust_spawner.gd           Tozları kümeler halinde serpiştirir
  world_decor.gd            Çiçek tarlaları, çimen, ağaçlar, mantarlar, kelebekler
  mesh_kit.gd               Primitiflerden model üreten kütüphane (çiçek, ağaç, taş, boru)
  building_placer.gd        Hayalet önizleme, yerleştirme, bitki filizlendirme
assets/                     materials / particles / sounds (şimdilik boş)
```

## Genişletme notları
- **Yeni bina:** sahneyi `scenes/buildings/` içine ekle (görselleri `Model` adlı bir
  Node3D altına koy), sonra `game_manager.gd` içindeki `BUILDINGS` sözlüğüne bir satır
  ekle. Menü ve yerleştirme kendiliğinden çalışır.
- **Input aksiyonları** `game_manager.gd` içinde kodla tanımlanıyor. Editörde
  Project Settings > Input Map'te aynı isimle tanımlanırsa oradaki ayar geçerli olur.
- **Fizik katmanları:** 1 = world, 2 = player. Işık tozu sadece 2. katmanı algılar.

## Sıradaki adımlar (Aşama 1'in kalanı)
- Ahşap köprü (40 toz) ve dere üzerine yerleştirme
- Yuvarlak tepeli, gerçek yükseklikli arazi (HeightMap / Terrain3D)
- Cel-shading shader'ı ve outline
- Ambiyans sesleri ve masal müziği

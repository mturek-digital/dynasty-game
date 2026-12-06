# Projekt: Kostkowe Królestwo (roboczy tytuł)

## Wizja gry
- Średniowieczna wioska w górach, która rozrasta się w królestwo, a potem toczy wojny.
- Widok izometryczny, styl voxel: wszystko zbudowane z kostek.
- Inspiracje: The Settlers 2 (drogi, flagi, tragarze), Manor Lords (domy), Knights and Merchants (formacje wojska).
- Cel: wydanie na Steam (Windows + macOS).

## Zasady stylu (nie zmieniać bez zgody)
- 1 kostka = 10 cm, jeden kolor na kostkę.
- Człowiek ma ok. 18 kostek wysokości (1,8 m).
- Każdy obiekt (drzewo, dom, katapulta) jest generowany skryptem z listy kostek (`Dictionary` Vector3i -> Color), nie modelowany ręcznie.
- Rysujemy tylko ściany kostek stykające się z powietrzem (`scripts/voxel_builder.gd`).
- Postacie nie są cięte na kostki w każdej klatce: to modele z kostkowym wyglądem (na razie z prostopadłościanów w kodzie, docelowo modele 3D ze szkieletem).

## Technologia
- Silnik: Godot 4.7 (GDScript). Komputer: MacBook Air (Apple Silicon).
- Godot jest w `/Applications/Godot.app`.
- Skrypty łączymy przez `preload(...)`, bez `class_name` (żeby testy działały bez edytora).

## Struktura
- `main.tscn` + `scripts/main.gd` – buduje scenę, pętla `simulate(delta)` (używana też przez testy)
- `scripts/voxel_builder.gd` – kostki -> siatka 3D
- `scripts/world_gen.gd` – teren, góry, ścieżka, kałuże, chata, świerki, kłody, paleta
- `scripts/logistics.gd`, `scripts/carrier.gd` – drogi, flagi, towary, tragarze
- `scripts/sheep.gd` – owce
- `scripts/stonemason.gd`, `scripts/farmer.gd`, `scripts/producer.gd`, `scripts/rock.gd` – gospodarka
- `tests/buildings_preview.gd` – zrzut z gotowymi budynkami gospodarki
- `tests/storage_preview.gd` – zrzut magazynu w przekroju z towarami
- `tests/battle_preview.gd` – zrzut bitwy o obóz bandytów
- `scripts/building.gd`, `scripts/buildings_gen.gd`, `scripts/sawyer.gd`, `scripts/construction.gdshader` – budynki
- `scripts/villager.gd`, `scripts/forester.gd`, `scripts/tree.gd`, `scripts/woodcutter.gd`, `scripts/storage.gd`, `scripts/camera_rig.gd`
- `tests/run_tests.gd` – testy automatyczne
- `tests/screenshot.gd` – zrzut ekranu bez otwierania edytora

## Koncepty (folder `concept/`) – cel wyglądu
- `cel_wygladu.png`, `cel_wygladu_2.png`, `scena_plac_wioski.png` – docelowy wygląd sceny
- `postac_drwal.png` – arkusz postaci (4 widoki); według niego zbudowany `villager.gd`
- `budynek_chata_drwala.png`, `budynek_tartak.png` – pierwsze budynki do stawiania
- `scena_tartak_rynek.png`, `scena_tablica_zadan.png`, `scena_brama_handel.png` – kolejne etapy (tartak, rynek, misje, handel)
- `wizja_krolestwo.png`, `wizja_krolestwo_2.png` – wizja końcowa (zamek, mury, port)
- `wladca_pieszo.png`, `wladca_konno.png` – władca (E1); `osada_poziom1_obozowisko.png`, `osada_poziom2_wies.png`, `osada_poziom3_miasto.png` – rozwój osady
- `budynki_nowe.png` – kaplica, kościół, targ, mennica, ratusz, karczma, stajnia, szkoła (E2); `dom_3_poziomy.png` – rozbudowa domu
- Pomiar względem konceptu (cel): jasność ~102, kontrast ~44, trawa ~RGB(87,103,29). Ostatni pomiar gry: 100 / 34 / (95,122,21).

## Testy (uruchamiaj po każdej zmianie)
```
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s res://tests/run_tests.gd
```
Każda nowa mechanika dostaje własny test.

Podgląd postaci (arkusz 4 widoków): `godot --path . -s res://tests/character_preview.gd -- plik.png`
Zrzut sceny: `godot --path . -s res://tests/screenshot.gd -- <sekundy> <zoom> plik.png [follow]`

## Ważne techniczne
- Kolejność wierzchołków ścian w `voxel_builder.gd` jest dobrana tak, żeby ściany były „przodem” na zewnątrz. Odwrócenie jej robi świat ciemnym w rendererze Forward+.

## Sposób pracy
- Właściciel projektu nie programuje. Tłumacz po polsku, krótko i w punktach, co zrobiłeś i co ma sprawdzić w grze.
- Małe kroki. Po każdym kroku: testy, potem informacja „uruchom grę (Cmd+B / F5) i sprawdź X”.
- Pętla: obraz → model → kod → test → granie → poprawki.

## Zrobione (etap 1)
- Teren 30 x 30 m z kostek, pas gór ze śniegiem na północy, ścieżka, kałuże (1 kostka głębokości), kwiaty i trawa
- Chata z bali (bale na zakładkę, drzwi, okna z okiennicami, dach dwuspadowy, komin)
- Las drzew liściastych (6 wariantów), krzaki z owocami, flagi i skrzynie przy drodze, stos drewna, dach z łupków z mchem, drzewo chwieje się po uderzeniu i pada z dala od drwala
- Drwal: idzie do drzewa, 4 uderzenia, drzewo pada, 2 uderzenia na kłodę, niesie ją na ramieniu do magazynu
- Etap 1b: pniaki po ściętych drzewach (znikają po 90 s), 2 drwali dzielących się drzewami, 2 leśniczych sadzących drzewka (rosną 120 s) — las się odnawia
- Wspólny model mieszkańca: `scripts/villager.gd` (drwal i leśniczy po nim dziedziczą)
- Etap 1c: postacie wg arkusza (czapka, broda, fartuch, szelki), chata wg konceptu (świecące okna, latarnia, schody, skrzynki z kwiatami, zadaszenie ze stosem drewna, pieniek z siekierą, beczka, dym z komina), jabłka, bruk, kamienie, latarnie
- Etap 2: stawianie budynków myszką (menu na dole, podgląd zielony/czerwony, koszt w kłodach), plac budowy z rusztowaniem, budynek rośnie od fundamentów (`construction.gdshader`). Chata drwala (koszt 4) daje drwala, tartak (koszt 6) daje tracza: kłoda z magazynu → 2 deski, koło wodne i piła się kręcą. Modele: `scripts/buildings_gen.gd`
- Etap 3 (6 punktów): drogi z flagami rysowane myszką (`logistics.gd`, trasa w kształcie L omijająca budynki), tragarze – jeden na odcinek (`carrier.gd`), deski jako materiał (tartak → droga → magazyn → droga → plac budowy; dom 4 deski, studnia 3 deski), strumień z mostkiem i sitowiem, dom mieszkalny (+3 mieszkańców = tragarze) i studnia, ogródek z płotem, owce (`sheep.gd`), ziemia na brzegach mapy
- Etap 4 (runda 1 – gospodarka): uniwersalne towary (kłody, deski, kamień, zboże, mąka, chleb) i materiały budowlane (`building.gd`: COST, MATERIALS, RECIPES), chata leśniczego, kamieniołom + kamieniarz + skały (`stonemason.gd`, `rock.gd`), farma + rolnik + poletka (`farmer.gd`), młyn i piekarnia (`producer.gd`), drwale z chat noszą kłody drogami, wymiana towarów na pełnej fladze (anty-korek), ostrzeżenie „drogi bez tragarza”. Git: repozytorium w folderze projektu.
- Magazyn = osobny budynek w przekroju (`buildings_gen.warehouse`, `storage.gd`): ściany ścięte ukośnie, towary leżą w środku w 6 strefach, nad strefami liczniki (Label3D). Stoi na STORAGE_POS (14.8, 21.6). Jedyny budynek pokazywany w przekroju – tak ma zostać.
- Drogi z automatycznym punktem pośrednim: `logistics.build_road_auto(a, b)`
- Runda 2: mapa 48 x 48 m (MAP_SIZE), granice królestwa (`territory.gd`: koła wokół magazynu, chaty i wież, słupki graniczne; budowa i drogi tylko w granicach), mgła wojny jako chmury (`voxel.gdshader` + globalny parametr `fog_tex`, zdefiniowany w project.godot [shader_globals]), wieża strażnicza (poszerza granice), chata zwiadowcy + zwiadowca (`scout.gd`)
- Interfejs (`ui.gd`): pasek zasobów i mieszkańców, prędkość gry (spacja, 1/2/3), menu budowy w kategoriach z opisami w dymkach, panel informacji po kliknięciu budynku/magazynu, powiadomienia, ostrzeżenia, pomoc F1, motyw „ciemne drewno”
- Runda 3: wilki (`wolf.gd`, legowiska, polują na samotnych z dala od wież i magazynu), napady bandytów (`bandit.gd`), dzwonnica + dzwon (B) – wszyscy się chowają, łucznicy na wieżach strzelają; śmierć mieszkańca → zastępstwo z wolnych po 45 s (`kill_villager`, `respawns`). Menedżer: `combat.gd`
- Runda 4: kuźnia (kamień + deska → broń), koszary (broń + chleb + wolny mieszkaniec → żołnierz, `soldier.gd`), szyk i miejsce zbiórki, obóz bandytów na wschodzie (41, 22) z budowli do rozbicia (`destructible.gd`: trafienie usuwa kostki, co straci podparcie – spada), katapulta (`catapult.gd`), zwycięstwo = koniec napadów + teren obozu w granicach
- Dodatki: cykl dnia i nocy (doba = 8 min, `_apply_daylight`, zegar w pasku), rozbiórka budynków (przycisk w panelu informacji, `demolish`), gładzik MacBooka: dwa palce = przesuwanie mapy, szczypanie = zoom, środkowy przycisk myszy = przeciąganie; zapis/wczytanie w oknie „Menu” (F1)
- Runda 5: pożary (`building.ignite`, ogień przechodzi na sąsiadów, studnia w 9 m gasi, kamienne budynki nie płoną, zgliszcza), pory roku (doba = 1 pora: wiosna/lato/jesień/zima; shader: `snow`, `autumn` w [shader_globals]; zimą zboże nie rośnie, wilki śmielsze, pada śnieg), zadania-samouczek z nagrodami (`quests.gd`), imiona mieszkańców (`villager.full_name`), minimapa (lewy dół, klik = kamera), ruiny ze skarbami pod chmurami
- Mapa 64 x 64 m: jezioro z plażą i pomostem (`WorldGen.lake_at`), iglasty bór na wschodzie, 6 ruin, 3 legowiska wilków
- Animacje: kolana, głowa na szyi, chód z ugięciem kolan i kołysaniem, oddech i rozglądanie się w spoczynku, wygładzanie póz (`villager._process`)
- MIASTO A (mechaniki Fallout Shelter, `city_mode = true`): budynki w granicach połączone automatycznie (towary do magazynu i na budowy bez dróg; drogi z tragarzami tylko poza granicami), 5 cech mieszkańca (S Siła, Z Zręczność, R Rozum, U Urok, W Wytrwałość; `villager.stats`), cecha ważna w pracy (`Building.TRAIT`), wydajność = cecha × zadowolenie (`work_speed`, mnoży tempo pracy), „Przydziel najlepszego” (`main.assign_best` – zamiana tożsamości), „Pośpiech!” (`building.rush` – towar od razu, ryzyko pożaru/wypadku, odnowienie 60 s), zadowolenie miasta z czynników (`_city_tick`, `happy_reasons`), miejsca w domach (`housing`), przybysze i dzieci przy zadowoleniu ≥60/70%, odejścia przy <25%, okno „Ludzie” (klawisz L)
- Testy: stare sekcje działają z `city_mode = false` i `seed(2026)`; tryb miasta – sekcja 16
- Zapis i wczytanie: F5 / F9 (user://zapis.json), `serialize()` / `apply_state()` w main.gd
- Oświetlenie skalibrowane pomiarem do konceptów: niskie ciepłe słońce, miękkie cienie, SSAO, SSIL, poświata, tilt-shift, mgła pod krawędzią mapy
- Kamera izometryczna: WASD, zoom (kółko/gładzik), obrót Q/E
- 134 testy automatyczne (ok. 20 s)
- Obraz docelowy wyglądu: `concept/cel_wygladu.png` (porównuj z nim grę)

## DOKUMENT PROJEKTOWY (5.12.2026) – obowiązujący kierunek
- Pełny opis: dokument „Kostkowe Królestwo — dokument projektowy gry” (Claude Docs). Brief dla grafika: osobny dokument.
- Rdzeń: władca w świecie (WASD, zasięg rozkazów), mieszkańcy z cechami, 6 kamieni milowych osady
  (Obozowisko → Osada → Wieś → Miasteczko → Miasto z murami → Gród królewski), wielka mapa z prowincjami,
  jaskinie, inne wioski + handel + karawany, mariaże i dynastia, fabuła w tle, losowość z ziarna.
- Etapy: E1 Władca (ZROBIONE), E2 Kamienie milowe (ZROBIONE), E3 Wielki świat (ZROBIONE), E4 Jaskinie (ZROBIONE), E5 Żywy świat (ZROBIONE), E6 Mury i wojna (ZROBIONE), E7 Dynastia (ZROBIONE), E8 Fabuła i szlif (ZROBIONE) + 8 budynków (concept/budynki_nowe.png), E3 Mapa i prowincje,
  E4 Jaskinie i ekwipunek, E5 Świat (wioski, handel), E6 Wojna (mury rysowane przez gracza), E7 Dynastia, E8 Szlif i Steam.

## E1 Władca – zrobione (5.12.2026)
- `scripts/hero.gd` (dziedziczy po villager.gd): model wg `concept/wladca_pieszo.png`, `control()` – WASD/Shift względem kamery,
  brodzenie w strumieniu, odkrywa mgłę, złoty krąg zasięgu (12 m) widoczny przy stawianiu.
- Kamera (`camera_rig.gd`): `follow` = władca; gładzik/środkowy przycisk = rozglądanie (`free_look`), C = powrót.
- `main.gd`: `in_command_range()` (władca 12 m albo wieża 9 m) w `can_place`; `range_limit` (testy wyłączają);
  `gold` (podatki o świcie = liczba mieszkańców, ruiny +10); obozowisko wędrowców `VAGRANT_CAMP` + F = werbunek za 5 złota;
  namiestnik: władca dalej niż 18 m od magazynu → praca ×0,9, w osadzie ×1,1 (`lord_factor`).
- Start: `static var start_small` = 3 osadników (drwal, leśniczy, wolny) i ognisko z ławkami (`CAMPFIRE_POS`). Testy ustawiają false.
- Dom 3 poziomy (`BuildingsGen.house_level`, wg `concept/dom_3_poziomy.png`): chata 3 os., piętro 5 os., kamienica 8 os.;
  `main.upgrade_house(b)` (4 deski+2 kamień, potem 6+4), przycisk „Rozbuduj” w panelu domu; poziom w zapisie gry.
- Testy: sekcja 17 (160 testów razem). Zrzuty: `screenshot.gd` tryby `wladca` (krąg zasięgu), `bohater` (zbliżenie), `domy`.
- Do zrobienia później: koń (stajnia, E2), władca nie jest jeszcze celem wilków/bandytów.

## E2 Kamienie milowe – zrobione (5.12.2026)
- 8 nowych budynków (Kind 14–21, modele w `buildings_gen.gd` wg `concept/budynki_nowe.png`): Kaplica (+6 zadow., +1 renomy/dzień),
  Kościół (+10, +3/dzień, kamienny, ognioodporny), Plac targowy (podatki +25% +3, +4 zadow.), Mennica (Mincerz: 1 kamień → 3 złota),
  Ratusz (+2 renomy/dzień, granice +12 m, budowa w promieniu 14 m bez władcy), Karczma (+5, wędrowcy 2× częściej),
  Stajnia (koń władcy ×1,6, R = zsiądź/wsiądź; koń wg `concept/wladca_konno.png` w `hero.gd`), Szkoła (co 60 s +1 Rozumu).
- Poziomy osady w `main.gd`: `settlement_level`, `level_reqs(lvl)`, `UNLOCK` (poziom odblokowania budynku), `level_up()` (renoma + złoto),
  `renown`, `daily_renown()`; `gates` (testy: false). Poziom 5 wymaga muru (E6), poziom 6 – katedry, zamku, insygniów (później).
- UI: zakładki „Miasto” i „Wiara i nauka”, zablokowane przyciski „od poziomu: …”, przycisk „★ <poziom>” → panel „Rozwój osady”.
- Testy: sekcja 18 (184 testy razem). Zrzut: `screenshot.gd` tryb `e2` (8 budynków + władca konno).

## E3 Wielki świat – zrobione (5.12.2026)
- `scripts/world_chunks.gd`: świat `WORLD` = Rect2(-992,-992,2048,2048), kawałki 32×32 m (komórka 0,2 m), budowane w wątkach
  (`WorkerThreadPool`) wokół kamery (`update()` w `main._process`), `generate_sync()` na start i do zrzutów; dolina 0..64 m zostaje.
- Teren z ziarna (`sample()` → T.LAND/LAKE/BEACH/MOUNTAIN/RIVER): góry z szumu + pas gór za doliną, strumień doliny płynie dalej
  na południe jako rzeka, rzeki i jeziora z szumu, lasy (MultiMesh dębów/świerków), kępki i kwiaty. Rzeki = bród (wolniej), jeziora i góry = przeszkoda.
- 25 prowincji (siatka 5×5, ~410 m), `province_at()`; dolina = Kostkowo (gracz); 6 wiosek (kolor, charakter, domy, sztandar, mieszkańcy)
  i 6 obozów bandytów (palisada, szałasy, ognisko) ≥ 320 m od siebie; reszta wolna. Wieża w wolnej prowincji ją zajmuje (`claim_province`, renoma +25).
- Mgła wojny na cały świat (1 m/piksel, `territory.setup(..., WORLD, 1.0)`); minimapa = 128 m wokół kamery (miniaturki kawałków);
  mapa świata (M / przycisk „Mapa”) 256×256 z prowincjami, osadami i odległością od władcy. Powiadomienie przy wjeździe do prowincji.
- `static var stream_world` (testy: false). Testy: sekcja 19. Zrzuty: tryby `swiat` (wioska), `oboz`, `zdaleka`.
- Mapa maksymalnie duża: cel 2×2 km (min. 1×1 km), świat w kawałkach (chunkach) wczytywanych wokół władcy.
- Wioski daleko od siebie: min. 300–500 m (1–2 min jazdy konno). Prowincja ok. 300–400 m.
- Koncepty UI: `concept/ui_hud_pc.png`, `ui_hud_telefon.png`, `ui_drzewo_rodu.png`, `ui_dyplomacja.png`, `ui_mapa_swiata.png`.

## Plan (uzgodniony z właścicielem): rozbudować jak najwięcej przed wydaniem
- Rundy 1–4 + zapis gry + dodatki: ZROBIONE
- Następne etapy MIASTA: B – mury z bramą i basztami (rysowane jak drogi), poziomy miasta (osada → wieś → miasteczko → miasto) odblokowujące ratusz, rynek, karczmę (Urok), katedrę, zamek; łączenie sąsiednich takich samych budynków; ulepszenia budynków (3 poziomy); C – trening cech (plac ćwiczeń, szkoła), wyprawy poza mury z raportem, incydenty w budynkach (szczury, bójki), zapis cech mieszkańców w zapisie gry
- KIERUNEK (właściciel, 4.12): królestwo ma rosnąć do dużego „miasta z murami” z mechanikami w stylu Fallout Shelter (tylko mechaniki: cechy mieszkańców, przydział do budynków wg cech, łączenie i ulepszanie budynków, zadowolenie, przyrost ludności, wyprawy, incydenty). Ma to być główny wyróżnik względem Settlers.
- Pomysły na dalej: łańcuch żelaza (kopalnia, węgiel drzewny, huta), łucznicy i inne oddziały, więcej obozów/wrogów, ruiny do odkrycia, minimapa, dźwięki i muzyka, menu główne, samouczek, eksport na Windows
- Etap „wydanie” (menu, dźwięk, Steam) – później
- Uwaga z testów: cały ruch idzie przez jedną drogę tartak–magazyn, więc warto budować więcej dróg (korki)

## Poprawki po recenzji kodu (5.12.2026, gałąź `poprawki-z-recenzji`)
- Menu: nowe ziarno naprawdę buduje nową mapę. Kamera: C = powrót do władcy. Władca chodzi też na pauzie.
- Zapis: lista mieszkańców (`people`: imię, cechy, zadowolenie, budynek/droga); wczytanie z flagą `loading` nie powtarza nagród budynków (renoma, koń, kronika), granice odtwarzane przed drogami.
- Okno: `stretch canvas_items/expand`, start zmaksymalizowany. Mapa M liczona w wątku (`request_world_map` / `poll_world_map`).
- Wydajność BEZ zmiany wyglądu: grunt doliny w 64 kawałkach 8×8 m bez rzucania cienia, `voxel.gdshader` z `cull_back` i chmurami tylko tam, gdzie mgła.
- Ustawienia grafiki (F1 → „Grafika”, `user://ustawienia.cfg`): Wysoka = pełny wygląd (domyślna), Średnia (bez SSIL, cień 4096, 2 strefy), Niska (bez SSAO/SSIL, cień 2048, bez MSAA, drobiazgi bez cienia). F3 = licznik FPS.
- Testy: 303 (zapis tej samej załogi, grafika, wczytywanie świata w tle, kolizje władcy).
- Kolizje władcy: siatka 20 cm `solid_cells` w main.gd (dekoracje doliny > 20 cm z `WorldGen.solid_decor` bez sitowia i mostu, ogniska, namiot, domy wiosek, palisady i szałasy obozów, pnie drzew świata) + na żywo drzewa i skały doliny; promień władcy `HERO_R` 0,25 m.
- Północ za doliną (5.12 wieczór): zwykły teren z łąkami, zagajnikami i lasami (gęstość drzew z `n_forest`: las 0,75 / zagajnik 0,30 / łąka 0,12 / 0,05), więcej kępek i kwiatów w kawałkach świata (900 prób), strumień ma źródło w dolinie – na północ od doliny nie ma rzeki.
- Północ za doliną (6.12): pagórki `world_chunks._north` – przy brzegu doliny wysokość 0 (bez szwu), dalej łąki, łagodne tarasy co 4 kostki i wyższe kopce, wychodnie skalne i głazy (kolizja). Lasy gęstsze, zagajniki rzadsze. Władca wchodzi po zboczu (`ground_y`), próg wyższy niż dwa tarasy go zatrzymuje. Zrzut: `screenshot.gd ... kraina`.

## Rozbudowa „wszystko naraz” (5/6.12.2026)
- Władca w świecie: X = cios mieczem (`main.hero_attack`), wilki i bandyci atakują władcę (`combat.hero_target`, `wolf_bite_hero`, `hero.hurt`), leczenie poza walką (`hero.combat_tick`), upadek → osada, −20% złota (`_hero_down`), G = drużyna za władcą (`combat.toggle_follow`).
- `scripts/ambience.gd`: muzyka generowana w wątku (dzień – lutnia i flet, noc – akordy, walka – bębny), odgłosy (siekiera, piła, miecz, ptaki, grzmot, kroki), szum wiatru/strumienia/deszczu; pogoda: pogodnie/deszcz/burza/mgła + mglisty świt; deszcz: pola ×1,3, gasi pożary. F1: Muzyka / Dźwięki (zapis w ustawieniach).
- `scripts/city_life.gd`: sąsiedztwo (+15%/sąsiad, maks. +30%), incydenty (szczury, bójka, choroba – „!” nad budynkiem, władca na miejscu albo złoto), plac ćwiczeń (Kind 24), wyprawy (przycisk w „Miasto”), targ ze zmiennymi cenami (przycisk „Handluj” w panelu placu targowego).
- Nowe budynki (Kind 24–29): Plac ćwiczeń, Kopalnia (ruda), Węglarz (kłoda → węgiel), Huta (ruda + węgiel → żelazo), Chata myśliwego (mięso), Chata rybaka (ryby, tylko przy wodzie – `near_water`). Kowal z żelazem: 2 sztuki broni (`Building.BONUS_IN`). Mięso i ryby liczą się jako jedzenie.
- Wojsko: Kusznik (typ 4, 8 m, kosztuje żelazo), szyki Linia / Kolumna / Klin (`combat.set_formation`), taran przy oblężeniu osady z murami (`bandit.make_ram`).
- Świat: krainy (`world_chunks.biome`): bagna (płytka woda T.SWAMP – brodzenie, martwe drzewa, grzybienie), wrzosowiska (fiolet), skaliste wzgórza (turnie nie do przejścia, głazy). Blisko doliny (<130 m) – łąki i lasy. Zrzut: `screenshot.gd ... kraina 0 <x> <z>`.
- Testy: 338.

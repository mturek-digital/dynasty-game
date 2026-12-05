# Recenzja kodu — Kostkowe Królestwo (5.12.2026)

Recenzja pod kamień milowy **M1: grywalne demo na PC (itch.io)**. Pierwsza planowana funkcja tego demo to bezpośrednie sterowanie władcą. W kodzie ta funkcja już jest (`scripts/hero.gd`, WASD względem kamery). Demo nie jest jeszcze paczką, którą da się wrzucić na itch i grać na słabszym komputerze bez zacięć.

Godzin w zadaniach na dole to godziny pracy, nie dni kalendarza. Przy ~10 h tygodniowo pięć zadań to około dwóch–trzech tygodni, zanim dojdą nowe mechaniki.

Nie zmieniano kodu rozgrywki. Ten plik jest jedyną zmianą.

## Co sprawdzono, a czego nie

Uruchomione na tej maszynie (Linux, bez karty pod grę okienkową):

- Godot **4.7.2 stable** (oficjalna binarka Linux x86_64). Projekt deklaruje linię 4.7 (`project.godot`). Na Macu autor ma Godota w `/Applications/Godot.app` — tej ścieżki tu nie ma.
- Testy: `godot --headless --path . -s res://tests/run_tests.gd`. Koniec w **36 s**, kod wyjścia **0**, w logu **291 linii „OK”**, zero „BŁĄD”. Przy wyjściu: `WARNING: 86 ObjectDB instances were leaked`.
- Główna scena z włączonym streamingiem świata: `--headless --quit-after 12`. Koniec w **4,7 s**, kod 0, bez zawieszenia przy wyjściu.
- Liczenie siatek po starcie tej samej sceny (skrypt pomocniczy, nie wchodzi do repozytorium): **663** węzły `MeshInstance3D`, z czego **655** rzuca cień; około **4,03 mln trójkątów** w siatkach kostkowych (prostopadłościany postaci, `BoxMesh`, nie weszły do sumy, bo tamta metoda ich nie czyta); sam grunt doliny **838 816** trójkątów; **215** drzew w dolinie; **6** kawałków świata; mgła **2048×2048**; **25** wejść do jaskiń.

Nie sprawdzono, bo nie da się tego zrobić bez okna i bez szablonów eksportu:

- klatki na sekundę, SSAO, SSIL i atlasu cieni na prawdziwej karcie (MacBook Air albo telefon);
- klikania w menu, chodzenia władcą i okna zapisu — błędy menu i zapisu wynikają z czytania kodu;
- eksportu Windows/macOS (brak szablonów eksportu Godota; preset jest, ale go nie zbudowano);
- czy krótki start z `--quit-after` złapie wyścig wątków przy długim chodzeniu po mapie. Wyjście po 12 klatkach nie zawiesiło się.

## Struktura kodu (krótko)

Jedna scena: `main.tscn` to `Node3D` ze skryptem `scripts/main.gd` (**2303 linie**). W `_ready` ten skrypt sam tworzy teren, budynki, władcę, interfejs, walkę, jaskinie, dynastię, wojnę i świat. Nie ma autoloadów, nie ma `class_name`, nie ma ani jednego `signal`. To jest świadome: skrypty łączą się przez `preload(...)`, żeby testy szły bez edytora (`CLAUDE.md`). Systemy trzymają pole `main` i wołają się nawzajem.

| Obszar | Pliki | Rząd wielkości |
| --- | --- | --- |
| Pętla gry, zapis, budowanie, władca | `scripts/main.gd` | 2303 linie |
| Modele budynków z kostek | `scripts/buildings_gen.gd` | 1546 |
| Interfejs rysowany w kodzie | `scripts/ui.gd` | 1487 |
| Teren doliny 64×64 m | `scripts/world_gen.gd` | 746 |
| Świat 2×2 km, kawałki, prowincje | `scripts/world_chunks.gd` | 690 |
| Dyplomacja, karawany, wydarzenia | `scripts/world_sim.gd` | 552 |
| Kostka → siatka | `scripts/voxel_builder.gd` | 141 |
| Testy w jednym pliku | `tests/run_tests.gd` | 1304, 291 asercji OK |

Dane budynków (koszt, materiały, nazwy) siedzą w `scripts/building.gd` jako stałe. Generatory w `buildings_gen.gd` zwracają słowniki kostek. To jest czytelny podział. Mieszanie zaczyna się w `main.gd`: symulacja, zapis, wejście z klawiatury i reguły poziomów osady są w jednym pliku. Prowincje to nieotypowane słowniki (`owner`, `rel`, `anchor`…), poprawiane z kilku systemów naraz.

Testy odpalają całą scenę i symulują czas przez `main.simulate(delta)`. Na czas testu wyłączają to, co w grze jest włączone: `stream_world = false`, na początku `city_mode = false`, `range_limit = false`, `gates = false` (`tests/run_tests.gd` około linii 46–47 i 112–117). Sekcja 16 włącza tryb miasta z powrotem. Ścieżka, która buduje kawałki świata w tle, nie ma testu.

## Krytyczne

### 1. Dolina startowa jest za ciężka na klatkę, w której chodzi władca

**Gdzie:**

- `scripts/world_gen.gd:6-7` — mapa doliny to 640×640 kostek (64 m × 10 cm).
- `scripts/world_gen.gd:221` — jedna siatka gruntu z `voxel_builder.build_heightmap`.
- `scripts/voxel_builder.gd:109-141` — każda komórka dostaje górną ścianę i boki; brak poziomów szczegółowości.
- Pomiar po starcie: węzeł `Ground` ma **838 816 trójkątów**. Cała scena kostkowa: około **4,03 mln**. **655 z 663** siatek rzuca cień (drzewa doliny są osobnymi `MeshInstance3D`, jest ich 215).
- `project.godot:18-19` — MSAA 2× i atlas cienia kierunkowego **8192**.
- `scripts/main.gd:381-389` i `402-405` — włączone SSAO, SSIL i poświata; słońce ma **4 kaskady** cienia do 90 m.
- `scripts/voxel.gdshader:3` — `cull_disabled` (obie strony każdej ściany).
- `scripts/voxel.gdshader:47-52` — szum chmur liczy się w każdym pikselu, także tam, gdzie mgła już odkryta (`fog` wychodzi 0, ale `noise()` i tak leci).
- `scripts/territory.gd:17-29` i `96-99` — mgła to tekstura **2048×2048** na cały świat. `flush()` wgrywa ją w całości, gdy władca coś odkryje.
- `scripts/hero.gd:232-235` — co 0,4 s marszu wołane jest `reveal()`, a `main.gd:586` co klatkę symulacji woła `territory.flush()`.

**Dlaczego:** M1 to chodzenie władcą po tej dolinie. Jedna siatka 839 tys. trójkątów nie daje się przyciąć do fragmentu ekranu: widać kawałek gruntu, karta liczy całość, i to w kilku przejściach cienia. SSIL i szum w shaderze mnożą koszt piksela. Na telefonie (docelowo iOS/Android) Forward+ z atlasem 8192 i SSIL praktycznie nie wejdzie w budżet; na MacBooku Air ten sam stos jest najbliższym powodem szarpania, zanim dojdzie świat 2×2 km. Tekstura mgły 4 MB (jeden kanał) przy każdym kroku władcy dokłada zacięcie dokładnie w momencie, który demo ma pokazać.

**Poprawka:** Na demo, bez ruszania wyglądu kostek z bliska:

1. Atlas cienia 2048 i 2 kaskady albo jedna; SSIL wyłączone; SSAO zostawić tylko jeśli klatka na to pozwala.
2. Grunt, dekoracje i drzewa dalej niż kilkanaście metrów: `cast_shadow = OFF` (tak już jest przy dekorze kawałków świata, `world_chunks.gd:342`).
3. W `voxel.gdshader` wrócić do `cull_back` (kolejność wierzchołków w `voxel_builder.gd` jest pod ścianę na zewnątrz) i liczyć szum chmur tylko gdy `fog` jest wyraźnie większy od zera.
4. Odkrywanie mgły: trzymać brudny prostokąt i wgrywać fragment, albo schodzić do tekstury doliny (64×64 albo 128×128) dopóki gracz nie wyjdzie z Kostkowa.
5. Po zmianie: ten sam kadr co `concept/cel_wygladu.png`, władca idzie wzdłuż ścieżki, klatka ma być stabilna na MacBooku Air. Testy headless tego nie zmierzą — trzeba spojrzeć w grze.

## Ważne

### 2. Zapis nie pamięta ludzi, a wczytanie odgrywa „budynek ukończony” jeszcze raz

**Gdzie:** `scripts/main.gd:1481-1512` (`serialize` — budynki, drogi, mgła, złoto, władca; brak listy mieszkańców, ich cech, zadowolenia i tego, kto żyje). `scripts/main.gd:1568-1589` — wczytane budynki wołają `b._finish()`, a `_finish` w `scripts/building.gd:337-356` woła `main.on_building_done`. To dopisuje drwala, tracza, konia (`main.gd:1109-1114`) i przy wieży `claim_province` (+25 renomy i wpis w kronice, `main.gd:2139-2149`). `scripts/main.gd:1591-1594` na czas odbudowy dróg ustawia `free_people = 999`, więc każda droga dostaje tragarza, a potem licznik wolnych jest nadpisywany z pliku — dodatkowi tragarze zostają. Scena startowa (drwale i leśnicy z `_ready`) nie jest czyszczona.

**Dlaczego:** README obiecuje F5/F9. Po wczytaniu osada ma podwójną załogę i mogła dostać efekty ukończenia (koń, prowincja, kronika), których w zapisie nie było. Test zapisu (`tests/run_tests.gd:496-515`) porównuje liczbę budynków, dróg, towarów, kół granicy i żołnierzy. Liczby mieszkańców nie porównuje, więc zestaw zostaje zielony.

**Poprawka:** Flaga `loading` na czas `apply_state`: `_finish` składa model, ale nie woła `on_building_done`. Albo wczytywać pracowników z pliku (imię, cechy, `happy`, praca, pozycja) i przed tym usuwać mieszkańców ze startu. Jeden test: liczba drwali, leśników i tragarzy przed zapisem i po `apply_state` jest taka sama, a renoma nie skacze o 25.

### 3. „Nowa gra” z innym ziarnem nie buduje innego świata

**Gdzie:** `scripts/menu.gd:89-99` woła `settings_static`, a zaraz potem sprawdza `if sd != main.world_seed`. `scripts/main.gd:2300-2302` właśnie ustawia `world_seed = sd`. Warunek jest więc zawsze fałszywy, gałąź z `reload_current_scene()` nigdy nie działa. Świat powstał wcześniej w `_ready` (`main.gd:176-177`, `288`) ze stałego ziarna 2026. Podpowiedź w menu (`menu.gd:48`) mówi, że zmiana ziarna zmienia mapę.

**Dlaczego:** To pierwsze, co gracz widzi w demo. Ziarno, zagrożenie w opisie i „losuj” wyglądają na działające. Zagrożenie i tempo starzenia ustawiają się na bieżącej scenie i działają. Ziarno nie. Gracz, który wylosuje mapę, i tak gra Kostkowo z 2026.

**Poprawka:** Porównać `sd` ze starym ziarnem **przed** `settings_static`. Przy innym ziarnie: zapisać statyczne `world_seed` / `s_threat` / `s_year_days`, ustawić `show_menu = false` i przeładować scenę. Test bez okna: po ustawieniu ziarna 1 i przeładowaniu `WorldGen.world_seed` oraz `world.seed_value` są równe 1 (da się to zrobić, wołając tę samą kolejność co przycisk).

### 4. Sterowanie władcą jest w kodzie, ale pętla z README się nie domyka

**Gdzie:**

- Ruch jest: `scripts/hero.gd:205-235`, wołany z `scripts/main.gd:511-520`.
- Ruch siedzi w `if speed > 0` (`main.gd:508`). Pauza (spacja) i menu (`speed = 0` w `main.gd:354`) zatrzymują też władcę. Nie da się podejść bliżej budynku przy zatrzymanym czasie.
- Klawisz **C** (powrót kamery) jest w `README.md` i w `CLAUDE.md`. W `scripts/camera_rig.gd` nie ma `KEY_C`. Kamera wraca do władcy tylko wtedy, gdy pole `moving` jest prawdziwe (`camera_rig.gd:40-44`), czyli gdy sam ruszy. Po środkowym przycisku albo po kliknięciu minimapy (`ui.gd:903-908`) zostaje w `free_look`.
- Brak mapy wejścia (`InputMap`) w całym projekcie. Klawisze są wpisane na sztywno. Dotyku (iOS/Android) nie ma w ogóle.
- Okno startowe 1600×900 (`project.godot:13-14`) bez `window/stretch`. Na mniejszym laptopie układ z przyciskami o stałej szerokości (`ui.gd`, pasek u góry) wychodzi poza ekran. Telefony z konceptu `concept/ui_hud_telefon.png` nie mają tu żadnej ścieżki.

**Dlaczego:** M1 ma być „gram władcą”. WASD po zejściu z menu działa. Pauza, powrót kamery i inne rozdzielczości — nie. To są luki w funkcji, która ma być pierwsza, a nie brak całej funkcji.

**Poprawka:** `hero.control` wołać także przy `speed == 0` (symulacja dalej czeka na prędkość > 0). W `camera_rig.gd` na C: `free_look = false`. W `project.godot` ustawić skalowanie okna (np. bazowe 1280×720, `canvas_items`, aspekt `expand`). Mapę wejścia i dotyk zostawić na po demo PC — nie blokują itch, blokują telefon.

### 5. Świat 2×2 km udaje pracę w tle, a liczy się na klatce i bez testu

**Gdzie:**

- `scripts/world_chunks.gd:217-311` — `_build` idzie do `WorkerThreadPool` (`430`), ale jest zwykłą funkcją GDScript. Czyta wspólne `FastNoiseLite` (`n_mount` i reszta) oraz słowniki prowincji (`elev` linie 101–114, `_settled` 155–161) bez blokady. Mutex obejmuje tylko zapis `results` (309–311).
- `sample()` → `elev()` dla każdej z 162×162 komórek kawałka, a w `elev` pętla po wszystkich jaskiniach (25). To samo na wątku głównym przy `generate_sync` na starcie (`main.gd:318-319`, promień 36 m — w pomiarze powstało 6 kawałków).
- `scripts/ui.gd:1036-1039` — pierwsze otwarcie mapy (M) woła `build_world_map()` (`world_chunks.gd:652-684`): 256×256 razy `sample()` i `province_at()` na wątku głównym.
- `tests/run_tests.gd:47` wyłącza `stream_world`. Żaden test nie buduje kawałka przez pulę wątków.
- W Godot GDScript jedna funkcja skryptu wykonuje się naraz. Zadanie w puli nie liczy się równolegle z klatką: na czas `_build` gra stoi w skrypcie. Krótki start (12 klatek) i wyjście (`_exit_tree` linie 688–690, `wait_all`) **nie zawiesiły się** na 4.7.2. To nie znaczy, że wyścig przy zmianie prowincji w trakcie długiego marszu jest niemożliwy — słowniki Godota nie są bezpieczne między wątkami.

**Dlaczego:** Wyjście władcy z doliny i klawisz M są obok sterowania, które demo chce pokazać. Zacięcie na budowie kawałka albo na mapie psuje właśnie tę chwilę. Telefon by tego nie udźwignął (jeden kawałek to 160×160 quady plus drzewa jako `MultiMesh`).

**Poprawka na M1:** przełącznik „demo doliny”: `stream_world = false` i mapa świata niedostępna albo wczytana z gotowego obrazka, nie liczona przy kliknięciu. Pełne liczenie terenu w tle (osobne kopie szumu, bez sięgania do słowników prowincji, siatka składana tylko na wątku głównym) zrobić po demo, gdy pomiar klatki doliny będzie już w budżecie. Dodać jeden test: `generate_sync` wokół punktu poza doliną zwraca kawałek, `walkable` odrzuca jezioro i górę, a po `queue_free` świata proces się kończy.

### 6. Eksport na itch jest szkicem, a testy nie pilnują repozytorium

**Gdzie:** `export_presets.cfg` — macOS (dmg) i Windows (exe), filtr wyrzuca `concept/*` i `tests/*` (dobrze). Brak ikony, braku presetu Linux (itch często go chce obok Windows), brak ustawień tekstur. Nazwa okna w `project.godot:7` to `Kostkowe Krolestwo` bez „ó”. W repozytorium nie ma workflow CI (żadnego `.github/`). `CLAUDE.md` podaje tylko ścieżkę Godota na Maca.

**Dlaczego:** M1 kończy się plikiem, który obcy komputer uruchamia bez edytora. Preset da się dokończyć w edytorze na Macu, ale nikt tego w tym przeglądzie nie zbudował — szablonów eksportu tu nie ma. Zielone testy lokalnie nie wrócą same przy następnym commicie.

**Poprawka:** Na Macu autora: szablony eksportu 4.7, ikona, jeden build Windows (i macOS, skoro komputer jest pod ręką), wrzucić na itch jako niepubliczne demo i odpalić exe na innym koncie Windows. W repo wystarczy krótka notka w README z komendą headless, która tu przeszła. CI na GitHubie jest sensowne dopiero, gdy w workflow da się pobrać binarkę Godota; samo dopisanie pliku YAML bez uruchomienia nic nie pilnuje.

### 7. Testy są szerokie i zielone, a omijają tryb, w którym gra się naprawdę

**Gdzie:** `tests/run_tests.gd`. 291 asercji przeszło w 36 s na Godot 4.7.2. Pokrywają gospodarkę, walkę, władcę, kamienie milowe, jaskinie, dyplomację, mury, dynastię i fabułę — przy wyłączonym streamingu. Domyślna gra ma `city_mode = true` (`main.gd:134`) i `stream_world = true` (`main.gd:62`). Stare sekcje jadą na `city_mode = false`. Zapis nie sprawdza ludzi (punkt 2). Przy wyjściu z testu zostaje 86 obiektów (część to drugi `main` tworzony w teście zapisu i nie zwalniany, część mogą być statyczne materiały w `voxel_builder.gd:22-23`).

**Dlaczego:** Zielony przebieg uspokaja, a regresja w chodzeniu po dużym świecie albo po F9 nie wyjdzie. Na M1 cenniejszy jest jeden test „władca, ziarno, zapis ludzi” niż kolejna asercja korony.

**Poprawka:** Nie rozbijać pliku testów przed demo (to duży ruch przy 10 h/tydzień). Dopisać tylko asercje do punktów 2, 3 i 5. Drugą scenę w teście zapisu zwolnić (`queue_free`), żeby wyciek 86 nie rósł bez kontroli.

## Drobne

### 8. Pliki `.uid` są w repo tylko częściowo

**Gdzie:** w gicie jest 8 plików `*.uid` (m.in. `scripts/main.gd.uid`, `scripts/voxel_builder.gd.uid`). Reszta skryptów (w tym `hero.gd`, `ui.gd`, `world_chunks.gd`) ich nie ma. `.gitignore` ich nie ignoruje.

**Dlaczego:** Od Godota 4.4 silnik dopisuje brakujące `.uid` przy otwarciu projektu. U jednego autora powstaną jedne identyfikatory, u drugiego inne. Diff będzie szumem, a przy scaleniu łatwo o konflikt w pliku, który nic nie wnosi do gry.

**Poprawka:** Albo dodać wszystkie `*.uid` jednym commitem, albo wpisać `*.uid` do `.gitignore` i usunąć te osiem. Mieszany stan jest gorszy niż każda z tych dwóch dróg. Scena i tak wskazuje skrypty ścieżką (`main.tscn`), nie uidem.

### 9. Koncepty ważą 49 MB i są w historii gita

**Gdzie:** katalog `concept/`, 23 pliki PNG, **48,8 MB**. Największe po około 3,5 MB (`wizja_krolestwo.png`, `wizja_krolestwo_2.png`, sceny). Eksport je wyklucza (`export_presets.cfg`, `exclude_filter`). `.gitignore` ich nie tyka.

**Dlaczego:** Każde klonowanie i każdy agent ciągnie te obrazy, choć gra ich w runtime nie ładuje. Na M1 nie psują klatki. Puchną repozytorium, zanim dojdą kolejne plansze.

**Poprawka:** Zostawić je (są wzorcem wyglądu z `CLAUDE.md`). Nowych nie dokładać w pełnym PNG bez zmniejszenia. Osobna decyzja na później: Git LFS albo WebP. Nie robić tego w tym samym tygodniu co demo.

### 10. Drobiazgi interfejsu i silnika, które mylą przy nagrywaniu demo

**Gdzie:**

- Przycisk „Menu” woła pomoc, nie menu główne (`scripts/ui.gd:256-258`, `toggle_help` w linii 571). Prawdziwe menu jest tylko na starcie (`menu.gd`).
- Klawisz 3 ustawia prędkość **4×** (`main.gd:1408-1409`), przycisk na pasku też mówi „4x”. README pisze tylko „1/2/3”.
- Władca stoi na y = 0 także nad rzeką. Woda w dolinie jest dwie kostki niżej (`world_gen.gd:178-180`), więc idzie tuż nad taflą. Poza doliną `walkable` odrzuca góry (`world_chunks.gd:169-173`), ale postać nie podnosi się na wysokość terenu.
- Rozbicie budowli przebudowuje całą siatkę przy każdym trafieniu (`scripts/destructible.gd:33-34` i `67`). To zacięcie na później, nie na pierwszy marsz władcy.
- Brak ikony i ekranu startowego poza logo Godota. Na itch widać to w pierwszej sekundzie.

**Poprawka:** Przy nagraniu demo nie pokazywać przycisku „Menu” jako powrotu do ziarna (on tego nie robi). Resztę poprawiać przy okazji zadań 1 i 4, nie osobnym przeglądem.

## Architektura — co świadomie zostawić

Przed M1 nie rozbijać `main.gd` na sygnały i autoloady. `preload` bez `class_name` jest warunkiem testów bez edytora. Nowy kod i tak niech idzie do istniejącego skryptu systemu (`hero.gd`, `world_chunks.gd`), a w `main.gd` tylko podpięcie. Słowniki prowincji warto kiedyś zamienić na jeden typ, ale to nie odblokowuje demo.

Mobilny renderer (zgodność / Forward Mobile), dotyk i osobny układ z `concept/ui_hud_telefon.png` są osobnym kamieniem, po tym jak dolina mieści się w klatce na PC. Włączanie ich teraz, przy 4 mln trójkątów i atlasie cienia 8192, nie da grywalnego telefonu.

## Pięć zadań na M1

Kolejność jest ważna: najpierw klatka, potem pętla władcy, potem zapis, potem świadome obcięcie świata w demie, na końcu plik na itch.

| # | Zadanie | Godziny | Po czym poznać, że zrobione |
| --- | --- | --- | --- |
| 1 | **Tańsza klatka doliny.** Cień 2048 i mniej kaskad, SSIL wyłączone, grunt i dalekie drzewa bez cienia, shader: `cull_back` i chmury tylko w mgle, mgła władcy bez wgrywania całych 2048² co krok. | **6** | Władca idzie wzdłuż ścieżki przy ognisku, obraz nadal bliski `concept/cel_wygladu.png`, na MacBooku Air klatka nie szarpie przy marszu i przy obrocie kamery (Q/E). |
| 2 | **Domknąć sterowanie, które już jest.** Ziarno w menu porównać przed zapisem statycznej zmiennej i przeładować scenę. WASD działa także na pauzie. Klawisz C wraca kamerą do władcy. Okno skaluje się od bazy 1280×720. | **4** | Nowa gra z ziarnem innym niż 2026 daje inny układ (widać po rzece albo po minimapie po przeładowaniu). Pauza zatrzymuje drwali, władca nadal chodzi. C po rozglądaniu środkowym przyciskiem stawia kamerę na władcy. |
| 3 | **Zapis bez drugiej załogi.** Wczytanie nie woła `on_building_done`. Test porównuje liczbę mieszkańców i renomę. | **6** | F5, F9: ci sami drwale (imiona), tyle samo wolnych ludzi, renoma bez +25 „za wieżę”, koń tylko jeśli był przed zapisem. `run_tests.gd` dalej kończy się kodem 0. |
| 4 | **Demo = dolina, nie cały kontynent.** Na build itch wyłączyć streaming 2×2 km albo nie liczyć mapy M na wątku głównym. Katedra i zamek niech nie budują siatek przy każdym starcie, dopóki gracz ich nie stawia (`main.gd:905-908` w pętli `ALL_KINDS`). Jeden test `generate_sync` poza doliną, żeby ścieżka nie zniknęła z oczu na stałe. | **4** | Start demo do sterowania władcą jest krótki. Klawisz M nie zamraża gry na przeliczaniu 256×256. Wyjście z gry przy włączonym streamingu (gdy ktoś go z powrotem włączy) nadal kończy proces. |
| 5 | **Paczka Windows na itch (niepubliczna).** Ikona, nazwa z „ó”, szablony eksportu 4.7 na Macu, exe odpalone poza edytorem. W README jedna komenda testów headless, bez samej ścieżki z `/Applications`. Decyzja o `.uid`: wszystkie albo żaden. | **5** | Obcy Windows uruchamia demo bez Godota. W środku da się: zejść z menu, pochodzić władcą, postawić chatę drwala, zapisać i wczytać. Testy headless nadal zielone. |

Suma: **25 godzin** pracy. Nie dokładać w tym oknie łańcucha żelaza, nowych budynków ani portu na telefon.

## Poza M1, ale zapisane, żeby nie zaskoczyło

- Telefon: cechy projektu to wyłącznie `Forward Plus` (`project.godot:9`). Eksport iOS/Android na tym rendererze, z tym cieniem i bez dotyku, nie jest osobnym „przełącznikiem platformy”. Najpierw zadanie 1.
- `buildings_gen.gd` i `world_gen.gd` są duże, bo trzymają listy kostek. To zgodne z zasadą „budynek ze skryptu, nie z edytora”. Dzielić je dopiero, gdy edycja jednego budynku zacznie psuć inne.
- 86 wycieków przy wyjściu z testu warto kiedyś rozpisać `--verbose`, po tym jak druga scena w teście zapisu będzie zwalniana. Na demo gracza to nie wygląda jak crash — testy i tak doszły do „WSZYSTKIE TESTY ZALICZONE”.

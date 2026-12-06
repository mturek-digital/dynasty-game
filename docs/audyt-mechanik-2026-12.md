# Audyt mechanik — 6 grudnia 2026

Gałąź `poprawki-z-recenzji`, commit `35c719a` („Krainy świata: bagna, wrzosowiska, skaliste wzgórza…”).
Silnik: Godot **4.7.stable.official.5b4e0cb0f**, headless, Linux.
Kod gry nie był zmieniany. Ten plik jest jedyną zmianą.

Statusy: **Działa** (symulacja i kod się zgadzają), **Częściowo** (rdzeń jest, brakuje kawałka, który gracz odczuje), **Zepsute** (przy zwykłym użyciu wynik jest zły), **Tylko w planach** (w `CLAUDE.md` jest zapowiedź, w kodzie tego nie ma).

Godziny to szacunek pracy programisty, żeby domknąć opisaną lukę, razem z testem. Zero znaczy: nic do naprawy.

## Jak to sprawdzono

1. Przeczytane skrypty mechanik (`scripts/*.gd`) i asercje w `tests/run_tests.gd`.
2. Pełna suite:

```
Godot_v4.7-stable_linux.x86_64 --headless --path . -s res://tests/run_tests.gd
```

Wynik: **338 × OK, 0 × BŁĄD**, na końcu `WSZYSTKIE TESTY ZALICZONE`, kod wyjścia 0.
Przy wyjściu Godot zgłasza 95 wycieków obiektów — to sprzątanie po teście, nie mechanika w grze.

3. Osobna sonda (skrypt poza repozytorium) wywołała `war.gd` `_army_power`. Armia z kusznikiem dostaje siłę 0 i błąd indeksu. Szczegóły niżej.

Czego ten przebieg nie robi: nie ma okna ani zrzutu ekranu (środowisko jest headless; dummy renderer nie pokazałby gry). Testy na starcie ustawiają `start_small = false` (pełna osada, a nie trzy osoby przy ognisku), `show_menu = false` i do sekcji 16 `city_mode = false`. Ścieżka „trzech osadników” jest w `_setup_lord` (`main.gd` ok. 2045), w tym przebiegu nie była odtwarzana.

## Tabela

| Mechanika | Status | Jedno zdanie | Godziny |
| --- | --- | --- | --- |
| Drewno: drwal → kłody → tartak → deski | Działa | Drwal ścina, niesie kłodę, tartak daje 2 deski, tragarz dowozi je do magazynu. | 0 |
| Kamień: skały → kamieniołom | Działa | Kamieniarz kuje skałę, złoże maleje, kamień dojeżdża do magazynu. | 0 |
| Zboże → mąka → chleb | Działa | Farma, młyn i piekarnia dowożą chleb; zimą pole nie rośnie. | 0 |
| Ruda → węgiel → żelazo → broń | Działa | Kopalnia, węglarz i huta składają żelazo; kowal z żelazem kuje 2 sztuki broni. | 0 |
| Mięso i ryby | Działa | Myśliwy oddaje mięso z zegara pracy; rybaka stawia się przy wodzie i łowi tym samym zegarem. | 0 |
| Mennica i targ | Działa | Kamień staje się złotem, targ podnosi podatki, ceny chodzą i da się sprzedać towar. | 0 |
| Drogi, tragarze, dowóz w mieście | Działa | Bez trybu miasta towar jedzie flagami; w mieście magazyn zasila budowy wewnątrz granic od razu. | 0 |
| Owce | Działa | Chodzą po pastwisku. Wełny nie ma wśród towarów. | 0 |
| Potrzeby (jedzenie) | Częściowo | Zapas chleba, mięsa i ryb podnosi zadowolenie, ale mieszkańcy tego jedzenia nie zjadają. | 10 |
| Zadowolenie, dach, przyrost | Działa | Liczy się z jedzenia, domów, budynków i zimy; przy wysokim przychodzą ludzie, przy niskim odchodzą. | 0 |
| Praca, cechy, przydział, pośpiech | Działa | Pięć cech mnoży tempo, przydział zamienia ludzi, pośpiech daje towar i ma minutę odnowienia. | 0 |
| Sąsiedztwo, incydenty, wyprawy ludzi | Działa | Dwie takie same chaty dają premię, szczury, bójka i choroba oraz wyprawa z raportem przechodzą symulację. | 0 |
| Wilki | Działa | Gryzą samotnych i władcę, omijają magazyn i wieże, zimą widzą dalej, łucznik z wieży trafia. | 0 |
| Bandyci i obóz na wschodzie | Działa | Napad kradnie towar i może podpalić budynek; żołnierze z katapultą niszczą obóz i napady ustają. | 0 |
| Oddziały: typy, szyki, koszary | Działa | Pięć rodzajów wojska, trzy szyki, szkolenie za broń, chleb i człowieka; koń chce stajni, kusza żelaza. | 0 |
| Siła wyprawy, gdy jest kusznik | Zepsute | Jeden kusznik w armii wywala błąd indeksu i cała wyprawa ma siłę 0, więc przegrywa. | 1 |
| Walka władcy na świecie | Działa | Cios X rani wilka, wilk i bandyta ranią władcę, upadek wraca do osady, poza walką zdrowie wraca, G prowadzi drużynę. | 0 |
| Mury, brama, baszta | Działa | Mur rysuje się jak droga, wróg go rąbie, swoi przechodzą bramą, jest baszta, podniesienie i naprawa. | 0 |
| Oblężenie i wojna na mapie | Działa | Przy murze wróg dostaje taran i rąbie odcinek; po dojściu wyprawy bitwa rozstrzyga się rzutem siły. | 0 |
| Pory roku i cykl dnia | Działa | Doba trwa 8 minut i jest jedną porą; śnieg, jesienne liście, zimą zboże stoi, a w południe jest jaśniej niż w nocy. | 0 |
| Pogoda | Działa | Deszcz, burza z błyskawicą i mgła widać w zegarze; deszcz przyspiesza pola i gasi pożar. | 0 |
| Pożary | Działa | Ogień skacze na sąsiada, studnia w 9 m i deszcz gaszą, kamień nie płonie, po spaleniu zostają zgliszcza. | 0 |
| Ruch władcy | Działa | WASD względem kamery, bieg, brod w rzece, koń 1,6× po stajni, ruch działa też na pauzie. | 0 |
| Kolizje władcy | Działa | Magazyn, jezioro, pień, skała, płot, ognisko i mur blokują; przy ścianie władca ślizga się wzdłuż niej. | 0 |
| Dynastia | Działa | Ślub, mariaż i sojusz, dzieci, nauka, sukcesja, dziedzictwo, koniec rodu i nowy ród przechodzą test. | 0 |
| Jaskinie i ekwipunek | Działa | 25 jaskiń z potworami, skrzyniami, pułapkami i żyłą; F kopie, insygnia i przedmioty zostają po oczyszczeniu. | 0 |
| Budowa i rozbiórka | Działa | Plac rośnie od fundamentów, kłody schodzą od razu, reszta jedzie z magazynu, rozbiórka zwraca część materiałów. | 0 |
| Ulepszenia domu i muru | Działa | Dom ma 3 poziomy (3, 5 i 8 miejsc), mur ma palisadę, kamień i blanki. | 0 |
| Ulepszenia pozostałych budynków | Tylko w planach | Żaden inny Kind nie ma poziomów — tak jest opisane w planie miasta B w `CLAUDE.md`. | 50 |
| Świat, prowincje, granice, mgła | Działa | Świat ma 2×2 km i 25 prowincji, wieża zajmuje wolną ziemię, mgła i mapa 256×256 przechodzą test. | 0 |
| Zapis i wczytanie | Częściowo | Budynki, towary, drogi, ludzie, ród i mgła wracają; rodzaj wojska, sojusz, ceny, incydenty i trwająca wojna giną. | 14 |
| Menu główne | Działa | Nowa gra (ziarno, zagrożenie, tempo starzenia), wczytanie i wyjście; grafika i dźwięk są w grze pod F1. | 0 |
| Interfejs | Działa | Pasek towarów, zakładki budowy, ludzie, rozwój osady, dyplomacja, mapa, ród, targ i panel władcy. | 0 |
| Zadania samouczka | Częściowo | 13 kroków prowadzi do obozu bandytów i daje nagrody; potem nie ma wskazówek o żelazie, jaskiniach, murach ani dynastii. | 6 |
| Zadania wiosek i fabuła | Działa | Odkryta wioska daje zadanie, karawana i goniec dochodzą, kronika kończy się koronacją po Czarnym Kręgu. | 0 |

Suma godzin przy domknięciu luk (bez planowanych poziomów budynków): **31**.
Z trzema poziomami każdego pozostałego budynku: **81**.

## Każdy Kind

Numer to `Building.Kind` (`scripts/building.gd`, linie 5–7). Koszt kłód: `COST` (52–58), materiały dowożone: `MATERIALS` (61–72), przepis: `RECIPES` (83–93). Odblokowanie poziomem osady: `UNLOCK` w `main.gd` linia 2366 (brak wpisu = od początku).

| Kind | Nazwa | Status | Jedno zdanie | Godziny |
| --- | --- | --- | --- | --- |
| 0 | Chata drwala | Działa | Daje drwala; kłody lądują na fladze albo, w mieście, w magazynie. Test: dostawa kłód. | 0 |
| 1 | Tartak | Działa | Tracz bierze kłodę i daje 2 deski; koło i piła kręcą się przy pracy. Test: 6 desek. | 0 |
| 2 | Dom | Działa | 4 deski, +3 mieszkańców; rozbudowa do piętra (5 miejsc) i kamienicy (8). Test sekcji 17. | 0 |
| 3 | Studnia | Działa | 3 deski. Gasi pożar w promieniu 9 m i daje +8 zadowolenia. Test gaszenia. | 0 |
| 4 | Chata leśniczego | Działa | Leśniczy sadzi drzewka, sadzonka dorasta. Test: co najmniej 3 drzewka. | 0 |
| 5 | Kamieniołom | Działa | Kamieniarz chodzi do skały, skała maleje. Test: 5 kamieni w magazynie. | 0 |
| 6 | Farma | Działa | Rolnik obsiewa poletka (45 s wzrostu, deszcz ×1,3, zimą 0). Test: 2 snopy. | 0 |
| 7 | Młyn | Działa | Zboże → mąka (6 s). Test: młynarz zmielił mąkę. | 0 |
| 8 | Piekarnia | Działa | Mąka → chleb (8 s). Iskra z pieca może podpalić budynek. Test: chleb w magazynie. | 0 |
| 9 | Wieża strażnicza | Działa | Poszerza granice o 9 m, łucznik strzela, w wolnej prowincji zajmuje ją. Testy sekcji 12 i 19. | 0 |
| 10 | Chata zwiadowcy | Działa | Zwiadowca odkrywa mgłę. Test: odkryty obszar rósł z 23% do 30%. | 0 |
| 11 | Dzwonnica | Działa | Klawisz B chowa mieszkańców na 35 s, wilki tracą cele. Test alarmu. | 0 |
| 12 | Kuźnia | Działa | Kamień + deska → broń (8 s); żelazo w zapasie daje drugą sztukę. Testy sekcji 4 i rozbudowy. | 0 |
| 13 | Koszary | Działa | Broń + chleb + wolny mieszkaniec → żołnierz typu wybranego w pasku. Test: 4 żołnierzy. | 0 |
| 14 | Kaplica | Działa | Od poziomu Osada. +6 zadowolenia, +1 renomy dziennie, warunek Wsi. Model z kostek w teście. | 0 |
| 15 | Kościół | Działa | Od Wsi. Kamień, nie płonie. +10 zadowolenia i +3 renomy, zastępuje kaplicę. Test awansu. | 0 |
| 16 | Plac targowy | Działa | Od Osady. Podatki +25% i +3 złota, handel ze zmienną ceną. Test sprzedaży mięsa. | 0 |
| 17 | Mennica | Działa | Od Wsi. 1 kamień → 3 złota. Test: złoto rosło razem z `produced`. | 0 |
| 18 | Ratusz | Działa | Od Wsi. Granice +12 m, budowa w 14 m bez władcy, +2 renomy. Test zasięgu. | 0 |
| 19 | Karczma | Działa | Od Wsi. +5 zadowolenia, +1 renomy, wędrowcy co 45 s zamiast 90 (`main.gd` 2112–2114). | 0 |
| 20 | Stajnia | Działa | Od Wsi. Daje konia (1,6×). Test: 4,1 m w sekundę konno wobec 2,4 m pieszo. | 0 |
| 21 | Szkoła | Działa | Od poziomu Miasto z murami. Co 60 s +1 Rozumu najsłabszemu. Test sekcji 18. | 0 |
| 22 | Katedra | Działa | Od poziomu 5, wymaga relikwii. +15 zadowolenia, +5 renomy. Test stawia ją i kończy budowę. | 0 |
| 23 | Zamek | Działa | Od poziomu 5. Granice +16 m, budowa w 20 m, +3 renomy. Test kończy budowę i awans na Gród. | 0 |
| 24 | Plac ćwiczeń | Działa | Od Osady. Co 45 s +1 Siły albo Wytrwałości; koszary szkolą 2× szybciej (`combat.gd` 489). | 0 |
| 25 | Kopalnia | Działa | Od Osady. Górnik oddaje rudę co 10 s, złoże się nie kończy (inaczej niż skały w kamieniołomie). | 0 |
| 26 | Węglarz | Działa | Od Osady. 1 kłoda → 1 węgiel (9 s). Test z kłodą w zapasie budynku. | 0 |
| 27 | Huta | Działa | Od Wsi. Kamień, nie płonie. Ruda + węgiel → żelazo. Test sekcji rozbudowy. | 0 |
| 28 | Chata myśliwego | Działa | Od początku. Mięso co 14 s. Opis każe stawiać przy lesie, kod tego nie sprawdza. Test: 1 mięso. | 0 |
| 29 | Chata rybaka | Działa | Od początku, tylko przy wodzie (`can_place`, `main.gd` 1115). Ryba co 12 s tą samą pętlą co myśliwy. | 0 |

Magazyn nie jest Kindem. Stoi na stałe, w przekroju. Kłody, deski, kamień, zboże, mąka, chleb i broń leżą w strefach (`storage.gd` 6–14). Ruda, węgiel, żelazo, mięso i ryby są licznikiem na tablicy (`EXTRA`, linie 17–18) i w pasku u góry, gdy jest ich więcej niż zero (`ui.gd` 1255–1256).

## Produkcja i łańcuchy

Przetwórnia (`producer.gd` 31–64) czeka, aż w `stock` będzie surowiec, odejmuje go, czeka `recipe.time` sekund (pomnożone przez tempo pracy) i woła `building.output`. W trybie miasta towar wpada do magazynu od razu (`building.gd` 419–421). Poza miastem jedzie na flagę, a pełna flaga (8 sztuk, `logistics.gd` 7 i 271) zatrzymuje produkcję.

Dowóz w mieście: `main.gd` 1391–1400 bierze z magazynu dokładnie to, co `building.needs()` jeszcze chce. Poza miastem ten sam brak jedzie drogą (1401–1410).

Łańcuchy, które suite przejechała na żywo (czas w sekundach gry z logu):

- kłody u drwala po 16,5 s, 3 kłody w 38 s, obaj drwale pracują, las się odnawia;
- tartak: 6 desek w 91 s, 2 deski z kłody, tragarz dowozi;
- kamień: 5 sztuk w 83 s, skała maleje;
- zboże 131 s, mąka, chleb w magazynie po łańcuchu dróg (piekarz 529 s gry od startu tej części);
- ruda, węgiel, żelazo i podwójna broń kowala — sekcja rozbudowy, budynki dokończone od razu (`_make_done`), surowiec włożony do `stock`.

Kopalnia nie ma złoża, które się kończy. To świadomy przepis (`RECIPES` bez `"in"`), nie zepsuty kamieniołom. Domknięcie „żył rudy, które się wyczerpują” to osobne ~6 h i nie jest policzone w tabeli.

Owce (`sheep.gd`) tylko chodzą. Test: „owce chodzą po pastwisku”.

## Mieszkańcy

Pięć cech 1–10, zadowolenie 0–100 (`villager.gd` 22–27). Tempo pracy (`villager.gd` 78–81):

`(0,6 + cecha × 0,08) × (0,72 + zadowolenie/100 × 0,4)`.

Test: silny i zadowolony 156% wobec słabego 51%.

**Potrzeby.** Jedyną „potrzebą” jest próg w magazynie (`main.gd` 1923–1932): chleb + mięso + ryby ≥ ludność/4 daje +15, urozmaicenie +5, zero jedzenia po 2. dniu daje −15. Nic w pętli dnia nie odejmuje bochenka na głowę. Jedzenie znika tylko gdy: koszary szkolą żołnierza (`combat.gd` 492–495), szczury w incydencie (`city_life.gd` 149–155), bandyci kradną (`combat.gd` 145–148), gracz sprzeda na targu. Dlatego pełny magazyn nigdy nie opróżnia się od głodu, a kara „brak jedzenia” prawie nie wchodzi, gdy piekarnia raz zadziałała.

Żeby to domknąć (~10 h): raz na dobę zjadać 1 porcję na kilku mieszkańców (najpierw chleb, potem mięso i ryby), podpiąć pod istniejące −15 i dodać test, że zapas maleje.

**Zadowolenie i przyrost** (`_city_tick`, `main.gd` 1914–2010), co 3 s: dach (+10 / −20), studnia, dzwonnica, wiara (kaplica 6, kościół 10, katedra 15), karczma, targ, zniszczony obóz, święto, zima −6, żałoba, pożar. Przy ≥60% i wolnym miejscu co 60 s przybysz, przy ≥70% dziecko, przy <25% ktoś odchodzi. Test: 47 → 92 ludzi. Miejsca w domach: 8 na start + 3/5/8 za poziom domu (`housing`, 1893–1898).

**Praca.** „Przydziel najlepszego” (`assign_best`, 2015–2039) zamienia imię i cechy z lepszym kandydatem. Pośpiech (`building.gd` 298–317) daje 1 towar, 60 s odnowienia, ryzyko pożaru albo spadku zadowolenia. Sąsiedztwo (`city_life.gd` 36–43): +15% za takiego samego sąsiada w 7 m, maks. +30%. Chory ma mnożnik 0 (`work_mult`, 64–67).

Incydenty co 220–420 s: szczury, bójka, choroba. Władca w 3,5 m rozwiązuje za darmo i +2 renomy, albo płaci złotem (`city_life.gd` 132–235). Wyprawa 2 wolnych ludzi, 150 s, raport losowy (zaginął, złoto, towar, przedmiot, wędrowiec, renoma). Test sekcji rozbudowy to przejechał. Stan incydentów i wypraw **nie wchodzi do zapisu** — patrz niżej.

## Walka

**Wilki** (`combat.gd` 82–121, `wolf.gd`). Ofiara: najbliższy widoczny mieszkaniec albo władca, poza 5,5 m od magazynu i poza wieżą. Zimą zasięg ×1,4. Śmierć mieszkańca → zastępstwo po 45 s (`kill_villager`). Test: wilk zagryzł drwala w 1 s gry, na dzwon nie ma ofiar, łucznik z wieży trafia, wilk zbił władcę ze 120 do 114 HP.

**Bandyci** (`bandit.gd`, `combat.gd` 130–178). Idą do magazynu, kradną najpierw chleb i mąkę, z szansą 50% podpalają budynek, po drodze zabijają kogoś w 0,9 m. Rąbią mur (3 obrażenia/s, armia 5, taran 18 — `bandit.gd` 40). Obóz (41, 22): żołnierze w szyku, katapulta zbija palisadę (w teście 5395 → 0 kostek, 58 strzałów), po zwycięstwie `next_raid = INF` i teren wchodzi w granice.

**Oddziały** (`soldier.gd` 16–22): miecznik, włócznik, łucznik (6 m), konnica (szybkość 3, HP 10), kusznik (8 m, obrażenia 2). Koszary (`combat.gd` 485–513): konnica bez stajni spada do miecznika, kusznik bez żelaza w magazynie staje się łucznikiem. Szyki linia / kolumna / klin (`combat.gd` 406–429), test geometrii slotów zaliczony. Szkolenie 2× szybsze przy placu ćwiczeń.

**Wyprawa wojenna jest zepsuta, gdy w armii jest kusznik.** `war.gd` 20–24:

```gdscript
p += [1.0, 1.2, 1.1, 2.0][t]
```

Indeksy 0–3 są poprawne (sonda: suma 5,3). Indeks 4 (kusznik) w Godot 4.7 wypisuje `Invalid access of index '4'` i funkcja zwraca **0**. Sonda z armią `[0, 4, 3]` też dała 0 — jeden kusznik zeruje miecznika i konnicę, którzy stali w tej samej tablicy. Szansa wygranej to `siła / (siła + wróg)`, więc 0 oznacza porażkę. Gra się nie wywala (Godot idzie dalej po błędzie skryptu), wyprawa po prostu przegrywa. Testy wysyłają typy 0–3, więc suite tego nie widzi. Naprawa: dopisać `1.5` (albo `TYPES[t]["power"]` z `soldier.gd` 74–75) i test armii z kusznikiem. Około **1 h**.

**Oblężenie.** `war.gd` 174–187: jeśli jest choć jeden odcinek muru, do armii wioski dokłada się taran. Test tylko sprawdza, że taran powstał (`run_tests.gd` ok. 1513–1515). Obrażenia idą tą samą funkcją `walls.damage`, którą test muru już zmierzył (640 → 634 HP przy zwykłym bandycie). Rozstrzygnięcie wyprawy (`war.gd` 60–107) nie toczy bitwy kostka po kostce: po czasie `odległość / 2,2` s liczy się siła, obecność władcy w 45 m (×1,3) i dziedzictwo „Ród wojowników” (×1,2). To działa — test rozbił obóz i podbił wioskę. Trwająca wojna (wrogowie na mapie) nie jest w zapisie.

**Władca** (`main.gd` 2274–2312, `hero.gd` 307–327). X: cios w wroga w 1,9 m (2,4 m konno), obrażenia `attack_power/4`. W jaskini X jest wyłączone; tam władca bije sam, gdy potwór jest w 1,4 m (`caves.gd` 548–554). Upadek poza jaskinią: połowa życia, powrót pod magazyn, utrata 1/5 złota. Leczenie: +2 HP/s w osadzie i +0,5 poza nią (`main.gd` 633–634) oraz dodatkowe +2 HP/s po 8 s bez ciosu (`hero.gd` 323–327). G: drużyna idzie za władcą (`combat.gd` 311–320).

## Pory roku i pogoda

Pora = jedna doba, doba = 480 s (`main.gd` 94–95, 126, 752–758). Shader: `snow` i `autumn` (717–735), zimą włączone są płatki. Zimą pole ma `season() != 3` jako warunek wzrostu (`building.gd` 339). Wilki: mnożnik zasięgu w `find_prey`. Zadowolenie −6.

Pogoda (`ambience.gd` 155–189): co 45–200 s losowanie. Zimą kod wybiera tylko pogodnie albo mgłę (śnieg jest osobno). Deszcz: pola ×1,3, gaszenie pożaru (`building.gd` 284–286). Burza: błysk i grzmot. Mgła także o świcie (szansa 55%). Muzyka dnia, nocy i walki oraz sześć odgłosów — test czekał na generację i zaliczył.

Drobiazg, nie wliczony w godziny tabeli (ok. 1 h, jeśli ma zniknąć): pogoda nie przelicza się w chwili zmiany pory. Deszcz naliczony latem może jeszcze kilkadziesiąt sekund wisieć w zegarze jako „Zima · deszcz”, krople są wtedy wyłączone (`ambience.gd` 223: `season() != 3`), a `raining()` wciąż gasi pożary. W logu testu widać to wprost: `D4 Zima 14:23 · deszcz` przy zaliczonej zimie.

## Władca: ruch, kolizje, dynastia

Ruch (`hero.gd` 204–238): kierunek z kamery, chód 3 m/s, bieg 5,2, koń ×1,6, rzeka ×0,45. Na pauzie (`speed == 0`) symulacja stoi, a `control` i tak jest wołane (`main.gd` 584–597), chyba że widać menu. Zasięg rozkazów 12 m, wieża 9 m, ratusz 14 m, zamek 20 m (`in_command_range`, 2161–2175). Daleko od magazynu (>18 m) praca ×0,9 i namiestnik, w osadzie ×1,1.

Kolizje (`hero_walkable`, 2231–2255): siatka 20 cm (`solid_cells`) dla płotów, skrzyń, latarni, namiotu, ogniska, domów wiosek i obozów; do tego budynki, pnie stojących drzew, skały, jezioro doliny, jeziora i góry świata, mur dla swoich (`walls.blocking`). Przy bloku ślizg po X albo po Z. Test: magazyn, jezioro, pień, skała, 29005 zajętych kolumn dekoracji, ognisko wędrowców.

Dynastia (`dynasty.gd`): rok = `year_days` dni (menu: 8 / 4 / 2). Mariaż przy stosunkach ≥30 i renomie ≥60 daje sojusz, +40 złota, +30 renomy (106–142). Dzieci dziedziczą średnią cech, nauka w szkole / koszarach / kościele / stajni podbija jedną cechę na rok. Śmierć bez dziedzica kończy ród, `new_house` pozwala grać dalej. Test sekcji 23 to przeszedł, łącznie z koronacją Wisławy i zapisem kroniki.

Sojusz po wczytaniu gry **znika**: zapis prowincji trzyma właściciela, a stosunki w `world_sim.gd` 529–541 tylko `rel`, `known` i `pop`. Flaga `ally` jest ustawiana przy mariażu i nie jest odtwarzana w `dynasty.from_dict` (339–355). Ludzie rodu wracają, pomoc wojskowa sojusznika (`war.gd` 188, `allies()`) po wczytaniu już nie. Godziny są w wierszu zapisu.

## Jaskinie

`caves.gd`: 25 wejść, 3 insygnia w najdalszych. F przy portalu wchodzi do wnętrza złożonego poza mapą (x = 6000). Komnaty, potwory (pająk, nietoperz, wilk, niedźwiedź), skrzynie, pułapki (zręczność daje szansę uniknięcia), żyła: F daje 2 kamienie i 5 złota, póki `left` > 0 (621–635). Oczyszczenie: brak potworów i otwarte skrzynie, +15 renomy. Porażka (HP ≤ 0) wynosi władcę. Ekwipunek zakłada lepszą rzecz sam, gorsza zostaje w torbie. Awans daje 3 przymioty do wyboru.

Test sekcji 20: 4 komnaty, 4 potwory, skrzynia, złoto 358 → 392, poziom 2, kolczuga w zapisie, porażka w drugiej jaskini i powrót. Wnętrze nieukończonej jaskini generuje się od nowa przy każdym wejściu (`enter` woła `_generate`). Zapis trzyma tylko `cleared` (`main.gd` 1705).

Relikwia ze skrzyni jest warunkiem katedry (`can_place`, 1113–1114). Trzy insygnia są warunkiem Grodu (`level_reqs` 2409–2411).

## Budynki: budowa i ulepszenia

Stawianie (`place_building`, `main.gd` 1171+): trzeba mieć kłody z `COST`, `can_place` (granice, zasięg, woda dla rybaka, relikwia dla katedry, brak gór, strumienia, jeziora, drzew, skał, innych budynków). Budowa nie wyprzedza dowozu (`_materials_ratio`, `building.gd` 218–224) i rośnie shaderem od fundamentów. Ukończenie (`on_building_done`, `main.gd` 1188–1229) daje pracownika albo efekt (dom +3 ludzi, wieża, ratusz, zamek, stajnia, powiadomienie koszar i dzwonu). Kaplica, kościół, targ, karczma, szkoła, plac ćwiczeń i studnia nie mają pracownika — dają premie z liczników.

Rozbiórka (`demolish`, 831+) zwraca połowę kłód i połowę dowiezionych materiałów, pracownika do puli, a ukończony dom zabiera 3 wolne miejsca w ludziach.

Ulepszenia, które są:

- dom, poziomy 2 i 3, koszt 4 deski + 2 kamienie, potem 6 + 4 (`HOUSE_UPGRADE`, `main.gd` 75 i 2334–2350), nowy model z `buildings_gen`;
- mur, trzy poziomy, baszta, brama za 4 deski (`walls.gd`).

Plan w `CLAUDE.md` (akapit „Następne etapy MIASTA”, punkt B) mówi o trzech poziomach także dla zwykłych budynków. Tego w `building.gd` nie ma: `level` jest używany przy domu. Zrobienie modeli i premii dla pozostałych Kindów to rząd **50 h** (dwa warianty siatki na budynek, koszt, efekt, zapis, test), nie łatka.

Poziomy osady (`level_reqs`, 2394–2411) działają aż do Grodu: test doszedł do „awans na Gród królewski” i koronacji.

## Zapis i wczytanie

`serialize` / `apply_state`: `main.gd` 1680–1886. Plik `user://zapis.json`, F5 / F9.

Co test naprawdę wczytał i porównał: liczba budynków, dróg, towarów, kół granic, mgły, liczby żołnierzy i katapult, obozu, wolnych ludzi, imion i cech, renomy, konia, poziomu osady, właścicieli prowincji, wiosek i umów, murów, lenników, kroniki, ekwipunku, oczyszczonej jaskini, koronacji. Po wczytaniu wioska dalej symuluje.

Czego w słowniku nie ma, więc po F9 znika:

| Co ginie | Gdzie widać | Skutek |
| --- | --- | --- |
| Typ żołnierza, szyk, „idź za władcą” | `combat` w zapisie trzyma samą liczbę (`main.gd` 1708–1710); odtworzenie robi samych mieczników (1868–1875) | Konnica i kusznicy wracają jako mieczniki z 6 HP |
| Flaga sojuszu | `sim.to_dict` bez `ally`; `dynasty.from_dict` nie stawia jej z powrotem | Mariaż jest w rodzie, odsiecz sojusznika nie przyjdzie |
| Wojna w toku | `war.to_dict` (242–251) ma wyprawy, lenników i zniszczone obozy, nie ma `war_with` ani armii na mapie | Atak wroga znika w połowie marszu |
| Ceny, incydenty, wyprawy mieszkańców | `city_life.gd` nie ma `to_dict` | Wyprawa w drodze: `free_people` jest już zmniejszone i ludzie nie wracają |
| Pogoda, płonący budynek, wzrost pola | brak pól w słowniku budynku poza `delivered` / `stock` / `level` | Ogień gaśnie, zboże na polu wraca do pustego |
| Karawana w drodze | umowy są, lista `caravans` nie | Towar w drodze przepada, umowa zostaje |
| Licznik `pending_roads` | zapisana jest liczba (1706), `apply_state` jej nie czyta | Drogi i tak stawiane są od nowa przy wczytaniu; pole jest martwe |

Domknięcie razem z testami regresji: około **14 h**. Najpierw typy wojska i sojusz (to psuje rozgrywkę po każdym F9 w środku gry), potem wyprawy mieszkańców i wojnę w toku.

## Menu, interfejs, zadania

**Menu** (`menu.gd`): tytuł, ziarno, losuj, zagrożenie 0,6 / 1,0 / 1,5, rok = 8 / 4 / 2 dni, nowa gra (przeładowanie sceny, gdy ziarno się zmieniło), wczytaj, wyjdź. Test E8 sprawdza, że pole ziarna ma `2026`. Grafika (niska / wysoka) i muzyka są w konfiguracji i w pomocy F1 (`main.gd` 496–545), nie na ekranie tytułowym. To działa, nie jest dziurą menu.

**Interfejs** (`ui.gd`, ok. 1644 linie). Zakładki budowy (15–25) obejmują wszystkie Kindy oraz drogi, wojsko, mury i wyprawę. Pasek: 12 towarów, złoto, ludzie, zegar z pogodą, zadowolenie z listy przyczyn. Osobno: ludzie (L), ród (T), dyplomacja (K), mapa (M), panel władcy (I), rozwój osady, targ przy kliknięciu placu, minimapa, pomoc F1 z zapisem. Testy odpalają te panele (widoczność, tekst kolczugi, lista dyplomacji, kronika, mapa 256×256, minimapa pokazuje magazyn).

**Samouczek** (`quests.gd` 15–29): 13 kroków od tartaku do zniszczenia obozu, nagrody w towarze albo ludziach. W tym przebiegu licznik stanął na 10/13 (test wymaga tylko ≥5). Tuż wcześniej test rozbiórki zdejmuje kuźnię (`run_tests.gd` 563–567), więc krok „kuźnia i koszary” nie może się zaliczyć. Szkolenie 4 żołnierzy i zniszczenie obozu są zaliczone osobno, wcześniej w tej samej scenie. Po ostatnim kroku tekst brzmi „Królestwo kwitnie”, a gra dopiero wtedy otwiera żelazo, jaskinie, mury, handel i dynastię. Dopisanie 6–8 kroków (kopalnia, jaskinia, mur z bramą, umowa handlowa, ślub): około **6 h**.

**Zadania wiosek i fabuła** działają. `world_sim.gd`: odkrycie wioski dodaje zadanie, goniec dobiega, prezent i umowa, karawana przywiozła w teście +7 broni, napad na karawanę odbity przez władcę, szczury, choroba, bójka z grzywną, prośba sąsiada o pomoc. `story.gd`: fragmenty kroniki, relikwia, ogłoszenie króla, 16 wrogów Czarnego Kręgu, koronacja. Test sekcji 24 to zalicza i sprawdza `"crowned"` w zapisie. Dźwięki fanfary, dzwonka, bębna i stuku są generowane w kodzie (test: co najmniej 4 strumienie).

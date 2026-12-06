# Plan pracy — Kostkowe Królestwo

Stan na 6 grudnia 2026. Plik jest źródłem prawdy dla agenta: co już działa, w jakiej kolejności scalać pull requesty i od czego zacząć, gdy praca zostanie przerwana.

## Stan obecny

Źródło: `docs/audyt-mechanik-2026-12.md` (gałąź `cursor/audyt-mechanik-97b9`, PR #3) oraz poprawki z recenzji na `poprawki-z-recenzji` (PR #2, commit `23cc738`).

Działa (symulacja i kod się zgadzają):

- Łańcuchy: drewno, kamień, zboże → mąka → chleb, ruda → węgiel → żelazo → broń, mięso i ryby, mennica i targ.
- Drogi i tragarze, dowóz w mieście bez dróg, owce (chodzą; wełny nie ma).
- Zadowolenie, dach, przyrost ludności, cechy, przydział, pośpiech, sąsiedztwo, incydenty, wyprawy ludzi.
- Wilki, bandyci, obóz na wschodzie, oddziały (5 typów), szyki, koszary, mury, brama, baszta, oblężenie.
- Władca: ruch, walka (X), kolizje w dolinie i poza nią (po poprawce z PR #2), dynastia, jaskinie, ekwipunek.
- Pory roku, pogoda, pożary, budowa i rozbiórka, dom (3 poziomy) i mur (3 poziomy).
- Świat 2×2 km, 25 prowincji, mgła, mapa M (po PR #2 bez wyścigu z budową kawałków; kolory właścicieli odświeżają się przy kolejnym otwarciu).
- Zapis i wczytanie budynków, towarów, dróg, ludzi, rodu, mgły. Po PR #2 także: wyprawy mieszkańców, incydenty, ceny targu, pogoda, szyk i typ żołnierza (kusznik nie wraca jako miecznik). Siła wyprawy z kusznikiem to 1,5, nie 0.
- Menu, interfejs, zadania wiosek, fabuła do koronacji. Samouczek ma 13 kroków i kończy się na obozie bandytów.

Częściowo albo zepsute przed tym zleceniem (audyt):

- Jedzenie podnosi zadowolenie, ale mieszkańcy go nie zjadają. To jest zadanie „jedzenie” poniżej.
- Ulepszenia poziomów są tylko przy domu i murze. Budynki produkcyjne nie mają poziomów. To jest zadanie „ulepszenia”.
- Samouczek nie mówi o żelazie, jaskiniach, murach ani dynastii. To jest zadanie „samouczek”.
- Zapis nadal gubi: pozycje mieszkańców, flagę sojuszu, wojnę w toku (armie na mapie), płonący budynek, wzrost pola, karawanę w drodze. Nie wchodzi w to zlecenie.
- Potrzeby inne niż jedzenie (spanie, ubranie) — nie ma ich w kodzie.

## Kolejność scalania

Nie scalać od razu do `main`. Najpierw uzgodniona kolejka na bazie `poprawki-z-recenzji`:

1. **PR #2** `poprawki-z-recenzji` → `main` — poprawki z recenzji (zapis, mapa, walka, kolizje, kusznik, grafika Średnia). Najpierw ten.
2. **PR #4** `cursor/polnoc-pagorki-0249` → `poprawki-z-recenzji` — północ za doliną: pagórki, lasy i skały.
3. **PR #3** `cursor/audyt-mechanik-97b9` → `poprawki-z-recenzji` — audyt mechanik (sam dokument, bez zmian kodu gry).
4. **Jedzenie** `cursor/jedzenie` → `poprawki-z-recenzji`.
5. **Ulepszenia** `cursor/ulepszenia` → `cursor/jedzenie`.
6. **Samouczek** `cursor/samouczek` → `cursor/ulepszenia`.

Każda nowość to osobny PR, żeby dało się ją przejrzeć osobno. Gałąź ulepszeń wyrasta z jedzenia, samouczek z ulepszeń.

## Zadania z tego zlecenia

- [x] Poprawki z recenzji PR #2 (zapis, mapa M, muzyka, leczenie, kolizje, cios X, incydent przy magazynie, grafika Średnia, mgła rzadziej, siła kusznika). Testy zielone. Commit `23cc738`.
- [x] Ten plik planu na `poprawki-z-recenzji`.
- [x] Jedzenie (gałąź `cursor/jedzenie`, PR #5): mieszkańcy zjadają chleb, mięso i ryby (raz na dobę, porcja na osobę). Różnorodność podnosi zadowolenie. Brak jedzenia = głód (spadek zadowolenia, brak przyrostu, w skrajnym przypadku odejście). Pasek: zapas na ile dni i ostrzeżenie. Zapis i wczytanie. Startowa osada ma zapas na kilka dni. Testy, zrzuty przed/po, PR draft.
- [x] Ulepszenia (gałąź `cursor/ulepszenia`, PR #6): poziomy 2 i 3 dla: chaty drwala, tartaku, kamieniołomu, farmy, młyna, piekarni, kopalni, huty, kuźni. Koszt w surowcach, wyższa wydajność albo drugi pracownik, inny wygląd z kostek. Zapis. Testy, zrzuty, PR draft.
- [x] Samouczek (gałąź `cursor/samouczek`, PR #7): po obozie bandytów: jedzenie, żelazo (kopalnia, węglarz, huta, kuźnia), ulepszenie budynku, jaskinia, mury, dynastia. Krótkie teksty po polsku. Testy, zrzut, PR draft.

## Po samouczku

1. Testy na Macu właściciela (Godot 4.7, Cmd+B): jedzenie przez kilka dni, ulepszenie tartaku (czy widać nowy model), samouczek od obozu do dynastii.
   **Przygotowane 6.12:** aplikacja `~/coding/Kostkowe Krolestwo.app` i projekt `~/coding/dynasty-game` (main). Czeka na właściciela.
2. Demo na itch.io — **przygotowane:** tekst strony `docs/itch-strona.md`, build `build/KostkoweKrolestwo.zip` (eksport macOS). Wgranie wymaga konta właściciela na itch.io.
3. [x] Devlog: `docs/devlog-2026-12-06.md`.
4. [x] Zrzuty: `docs/zrzuty/01–10`.
5. [x] Wideo (10 s, dolina i deszcz, z dźwiękiem z gry): `docs/wideo/rozgrywka.mp4`, skrypt `tests/wideo.gd` (Movie Maker).
6. Po drodze: deszcz dawał zbyt gęstą mgłę (szary obraz) – mgła deszczu i dnia „mgła” zmniejszone w `ambience.gd`.

## Znane ryzyka

- Jedzenie raz na dobę przy dużej liczbie ludzi zjada zapas, zanim piekarnia nadąży. Stare testy koszar i wzrostu miasta były pisane bez konsumpcji. Jedzenie liczy się tylko przy `city_mode` (w grze włączone; stare sekcje testów mają `city_mode = false`). Start z trzema osadnikami dostaje zapas chleba na kilka dni.
- Ulepszenia dokładają siatki przy starcie (jak dom). To wydłuża ładowanie. Poziom 3 daje drugiego pracownika — testy liczące „ilu drwali wychodzi z chaty” nie mogą same klikać ulepszenia.
- Samouczek ma 13 kroków. Nowe kroki dokładamy na końcu, żeby indeks zapisanej gry (stare zapisy) nie przeskakiwał w środek listy. Stary zapis z indeksem 13 wpadnie w nowe kroki, nie w „koniec”.
- Pełna suite testów przy wyjściu nadal zgłasza obiekty ObjectDB (po PR #2 około 107 w pełnym przebiegu z drugim wczytaniem końcówki; samo uruchomienie i zamknięcie gry nie zostawia wycieku muzyki). To sprzątanie testu, nie rozgrywka.
- Mgła nadal wysyła całą teksturę 2048², ale najwyżej cztery razy na sekundę. Silnik nie umie wgrać samego prostokąta.
- Budowa kawałka świata nadal może iść równolegle z ruchem władcy. Mapa M już korzysta z kopii danych.
- Zrzuty w tym środowisku są headless. Jeśli obraz wyjdzie pusty, w opisie PR będzie napisane, czego nie dało się pokazać, i komenda do powtórzenia na Macu.

## STOP-LIMIT (6 grudnia 2026, wieczór)

Praca przerwana na czysto. Drzewo robocze puste, nic nie zostało w połowie. Ostatni commit: `a142d2b` na `cursor/samouczek`.

Zrobione:

- PR #2 — poprawki z recenzji i ten plan (`poprawki-z-recenzji`).
- PR #5 — jedzenie. Testy zielone, zrzuty w opisie.
- PR #6 — ulepszenia budynków. Testy zielone, zrzut tartaku poziom 1 i 3.
- PR #7 — samouczek (6 kroków po obozie). Testy zielone, zrzut kroku o żelazie.

Zostało (nie zaczęte):

- Test na Macu właściciela, demo itch.io, devlog, zrzuty do strony, wideo. Kolejność jest w sekcji „Po samouczku”.
- ~~Scalanie PR-ów~~ — ZROBIONE 6.12 wieczorem na prośbę właściciela: #2, #5, #6, #7, #3, #4 są w `main`.
  Po scaleniu (gałąź `po-scaleniu`): `world_chunks.walkable` znów wpuszcza na wyższy teren (władca chodzi po zboczach z PR #4),
  test progu skalnego sprawdza, że władca stoi na wierzchu; w testach pogoda stała (deszcz gasił pożar w teście pożaru);
  zadanie żelaza mówi „huta od poziomu Wieś”. 403 testy zielone.

Od czego zacząć następnym razem: od testu na Macu (F5), nie od nowego kodu. Gałąź do obejrzenia całości to `cursor/samouczek` (zawiera jedzenie i ulepszenia).

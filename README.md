# Kostkowe Królestwo (Dynasty Game)

Strategia o budowaniu średniowiecznej osady w świecie z kostek (woksele 10 cm, kamera izometryczna).
Grasz władcą, który zaczyna pieszo z trzema osadnikami, a po kilku pokoleniach rządzi miastem z murami.

## Jak uruchomić
1. Zainstaluj [Godot 4.7](https://godotengine.org/download) (wersja standardowa, bez .NET).
2. W Godocie: **Import** → wskaż plik `project.godot` z tego folderu → **Uruchom** (F5).

## Sterowanie
| Klawisz | Działanie |
| --- | --- |
| WASD / strzałki, Shift | władca chodzi / biega |
| F | jaskinia, wyjście, kopanie, werbunek wędrowców |
| R | koń: wsiądź / zsiądź (po zbudowaniu stajni) |
| C | kamera wraca do władcy |
| M | mapa świata |
| K | dyplomacja i handel |
| T | ród (drzewo rodu, kronika) |
| I | panel władcy (ekwipunek, przymioty) |
| Spacja, 1/2/3 | pauza, tempo gry |
| F5 / F9 | zapis / wczytanie |

## Co jest w grze
- Osada z łańcuchami produkcji, mieszkańcy ze statystykami i nastrojem, 6 poziomów osady (Obozowisko → Gród królewski).
- Świat 2 × 2 km w 25 prowincjach, 6 wiosek i 6 obozów bandytów, 25 jaskiń z łupem.
- Dyplomacja, handel karawanami, gońcy, losowe wydarzenia, mury rysowane przez gracza, wojny i podbój.
- Dynastia: śluby, mariaże i sojusze, dzieci, sukcesja, kronika rodu. Fabuła w tle: „Upadła Korona”.

## Dla twórców
- Opis projektu, zasad i stanu prac: `CLAUDE.md`.
- Testy automatyczne (bez okna): `godot --headless --path . -s res://tests/run_tests.gd`
- Koncepty graficzne: folder `concept/`.

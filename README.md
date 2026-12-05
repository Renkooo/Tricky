# Tricky

Fyzikálna párty hra: skladaj padajúce kocky do čo najstabilnejšej veže. Hraj sám, proti botom alebo s kamarátmi po sieti (max. 10 hráčov, Linux, Windows a Mac spolu).

## Inštalácia

Stiahni si najnovšiu verziu z [Releases](https://github.com/Renkooo/Tricky/releases/latest) a rozbaľ ju. Na pripojenie cez Steam potrebuješ spusteného klienta Steam.

**Windows** (64-bit): spusti `Tricky.exe`. Ak sa ukáže „Windows protected your PC“, klikni na *More info → Run anyway*.

**macOS** (Intel aj Apple Silicon): pri prvom spustení klikni na `Tricky.app` pravým tlačidlom a zvoľ *Open*. Ak to systém odmietne, otvor *System Settings → Privacy & Security* a klikni na *Open Anyway*. Ak hlási poškodenú aplikáciu, spusti raz v Termináli:

```
xattr -dr com.apple.quarantine /cesta/k/Tricky.app
```

Aplikácia nie je podpísaná vývojárskym certifikátom, preto sa systém pýta.

**Linux (x86-64):** rozbaľ `Tricky_v*_Linux_x86_64.zip` a v rozbalenom priečinku spusti `./Tricky.x86_64`. Ak rozbaľovací program nezachoval právo na spustenie, použi `chmod +x Tricky.x86_64`.

## Vývoj a zostavenie

Otvor `game/project.godot` v štandardnej verzii Godot 4.7.2 alebo spusti `godot --path game` z koreňa repozitára po prvom importe projektu. Na export nainštaluj aj exportné šablóny pre tú istú verziu Godotu.

Pre Steam multiplayer v editore alebo pri lokálnom exporte spusti z koreňa repozitára `python .github/scripts/install_godotsteam.py` pred importom projektu (Python 3.11+ a curl). GitHub Actions nainštaluje tú istú verziu automaticky.

- **Linux alebo macOS:** `./build.sh` vytvorí všetky tri ZIP súbory vrátane univerzálneho macOS buildu (Intel aj Apple Silicon). Pre jeden systém zadaj cieľ, napr. `./build.sh linux`.
- **Windows:** `powershell -File .\build.ps1` vytvorí Windows ZIP.

Výsledky sú v priečinku `export/`. Ak Godot nie je v `PATH`, nastav premennú `GODOT` na cestu k binárke.

GitHub Actions spúšťa testy, export a skúšku štartu na Linuxe, Windowse a macOS pri každom pushi vetvy a pull requeste. Úspešné ZIP súbory sú v artefaktoch behu. Tag `v<verzia>` vydá všetky tri ZIP súbory na GitHub Releases, len ak prejdú všetky tri platformy. Podrobnosti sú v [testovaní a vydaní](docs/09_TESTING_RELEASE.md).

## Ovládanie

| Kláves | Akcia |
|---|---|
| A / D | posun o pol políčka |
| U / I | posun o celé políčko |
| S | rýchlejšie padanie |
| W | okamžité zhodenie |
| Medzerník, M | otočenie doprava |
| N | otočenie doľava |
| J | kúzlo, ktoré pomôže tebe |
| K | kúzlo proti všetkým súperom naraz |
| Esc | pauza |

Všetky klávesy sa dajú zmeniť v *Settings → Controls*.

Ovládač (XInput štýl, cez Steam aj PlayStation/Switch): D-pad/ľavá páčka = pohyb a spomalenie, D-pad hore alebo Y = hard drop, A = otočiť doprava, B/X = doľava, LT/RT = posun o celú bunku, LB = svetlé kúzlo, RB = tmavé kúzlo, Start = pauza. Menu: D-pad/páčka, A = OK, B = späť. Zmena v *Settings → Controls*.

## Režimy

| Režim | Cieľ |
|---|---|
| Race | prvý postav vežu po cieľovú čiaru |
| Survival | polož všetky kocky a nepríď o životy |
| Puzzle | polož čo najviac kociek a neprekroč laser |
| Co-op | tím stavia na spoločnej plošine |
| Sabotage | za čisté ukladanie kupuj súperom zlé kocky |
| Battle Royale | vydrž najdlhšie na rozpadajúcej sa plošine |
| Chaos | Race alebo Survival s vetrom, náklonom a náhodnými udalosťami |

Za každé kolo dostane prvý 3 poháre, druhý 2 a tretí 1. Po poslednom kole vyhráva hráč s najviac pohármi.

## Kúzla

Kúzlo získaš, keď sa padajúcou kockou dotkneš čarovnej guľôčky. Na obťažnosti Medium a Hard ho v niektorých režimoch dostaneš aj za **fialovú čiaru**: kúzlo pre seba aj proti súperom (v Puzzle len pre seba), vždy len do prázdneho miesta. Použiješ ho klávesom J alebo K.

## Hra pre jedného

- **Play solo** – ľubovoľný režim, mapa a obťažnosť.
- **Campaign** – 19 levelov, v každom až 3 hviezdičky. Ďalší level odomkne aspoň 1 hviezdička.
- **Training vs bots** – 1 až 9 botov, Easy, Medium alebo Hard.

## Hra s kamarátmi

1. Spustite Steam, prihláste sa a otvorte rovnakú verziu hry. Počas testovania Steam zobrazuje hru ako Spacewar (AppID 480).
2. Hostiteľ zvolí **Play online → Host on Steam** a v lobby pozve kamarátov cez Steam. Ostatní prijmú pozvánku v klientovi Steam, kým majú Tricky spustené. Ak Steam Overlay nie je dostupný, hostiteľ môže skopírovať ID lobby a kamaráti ho vložia v **Play online**.
3. Hostiteľ v lobby vyberie režim, mapu, obťažnosť, počet kôl a botov. Keď sú všetci *Ready*, spustí zápas.

Pre hru cez LAN alebo [Tailscale](https://tailscale.com) použite v **Play online** pripojenie cez IP adresu. Hostiteľ povolí hru vo firewalle (predvolený UDP port 7777). Ostatní zadajú jeho IP adresu.

Ak sa niekto počas zápasu odpojí, nahradí ho bot.

## Vzhľad a nastavenia

V *Settings → Profile* si nastavíš meno, jednu zo 6 postavičiek, štýl kociek a farbu. Ďalšie karty menia ovládanie, hlasitosť a obraz.

## Keď hra spadne

Hra si pri každom spustení píše log. Ak minule nečakane skončila, hlavné menu ukáže hlásenie s tlačidlom *Open folder*, kde je uložený `crash_<dátum>.log`; logy otvorí aj *Settings → Profile → Open logs folder*. Priečinok: Windows `%APPDATA%\Tricky\`, macOS `~/Library/Application Support/Tricky/`, Linux `~/.local/share/Tricky/` (podpriečinky `crash_reports` a `logs`). Najnovší `crash_*.log` (alebo najnovšie `godot*.log`) pošli vývojárovi, napr. ako prílohu GitHub issue, spolu s tým, čo si práve robil.

## Vlastné mapy

- **Windows:** hlavné menu → Map editor. Mapy a nastavenia hry sú v priečinku `data` vedľa `Tricky.exe`.
- **macOS:** hlavné menu → Map editor. Vlastné mapy sú v `~/Library/Application Support/Tricky/data/`.
- **Linux:** hlavné menu → Map editor. Vlastné mapy sú v `${XDG_DATA_HOME:-~/.local/share}/Tricky/data/maps/`.

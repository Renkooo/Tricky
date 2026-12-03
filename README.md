# Tricky

Fyzikálna párty hra: skladaj padajúce kocky do čo najstabilnejšej veže. Hraj sám, proti botom alebo s kamarátmi po sieti (max. 6 hráčov, Windows a Mac spolu).

## Inštalácia

Stiahni si najnovšiu verziu z [Releases](https://github.com/Renkooo/Tricky/releases/latest) a rozbaľ ju. Nič iné netreba inštalovať.

**Windows** (64-bit): spusti `Tricky.exe`. Ak sa ukáže „Windows protected your PC“, klikni na *More info → Run anyway*.

**macOS** (Intel aj Apple Silicon): pri prvom spustení klikni na `Tricky.app` pravým tlačidlom a zvoľ *Open*. Ak to systém odmietne, otvor *System Settings → Privacy & Security* a klikni na *Open Anyway*. Ak hlási poškodenú aplikáciu, spusti raz v Termináli:

```
xattr -dr com.apple.quarantine /cesta/k/Tricky.app
```

Aplikácia nie je podpísaná vývojárskym certifikátom, preto sa systém pýta.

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
| K | kúzlo proti súperovi |
| 1–6 | výber súpera pre kúzlo |
| Esc | pauza |

Všetky klávesy sa dajú zmeniť v *Settings → Controls*.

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
- **Training vs bots** – 1 až 5 botov, Easy, Medium alebo Hard.

## Hra s kamarátmi

1. Všetci musia mať rovnakú verziu hry a byť v jednej sieti: doma na LAN, inak cez [Tailscale](https://tailscale.com).
2. Hostiteľ zvolí **Play online → Host game** a povolí hru vo firewalle (UDP port 7777).
3. Ostatní zvolia **Play online**, zadajú IP adresu hostiteľa (pri Tailscale začína `100.`) a kliknú na **Join game**.
4. Hostiteľ v lobby vyberie režim, mapu, obťažnosť, počet kôl a botov. Keď sú všetci *Ready*, spustí zápas.

Ak sa niekto počas zápasu odpojí, nahradí ho bot.

## Vzhľad a nastavenia

V *Settings → Profile* si nastavíš meno, jednu zo 6 postavičiek, štýl kociek a farbu. Ďalšie karty menia ovládanie, hlasitosť a obraz.

## Vlastné mapy

- **Windows:** spusti `Tricky Editor.bat`. Mapy a nastavenia hry sú v priečinku `data` vedľa `Tricky.exe`.
- **macOS:** v Termináli spusti `open Tricky.app --args --editor`. Vlastné mapy sú v `~/Library/Application Support/Tricky/data/`.

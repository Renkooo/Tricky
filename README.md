# Tricky — inštrukcie pre agentov

Tento priečinok obsahuje kompletné zadanie hry **Tricky** (pracovný názov): fyzikálny Tetris inšpirovaný Tricky Towers, s multiplayerom cez sieť pre max. 6 hráčov, viacerými režimami, kúzlami, AI botmi a editorom máp. Výsledok sú dva zipy: Windows (`.exe`) a macOS (`.app`); Mac a Windows hráči hrajú spolu.

## Ako to použiť (Claude Code)

1. Nainštaluj **Godot 4** (posledná stabilná 4.x, štandardná verzia – nie .NET), **git** a **Claude Code**.
2. Otvor terminál v tomto priečinku a spusti `claude`.
   - `.claude/settings.json` zapne **orchestrátora** ako hlavného agenta automaticky.
   - Subagenti (core-gameplay, networking, game-modes, …) sú v `.claude/agents/` – orchestrátor ich volá sám. Zoznam uvidíš príkazom `/agents`.
3. Napíš: **„Začni milestone M0.“**
4. Po každom milestone sa orchestrátor zastaví a dá ti checklist „Ako otestovať“. Otestuj, potom napíš napr. „OK, pokračuj M1.“

Ak chceš niektorého agenta zavolať ručne: `@agent-networking oprav ...` alebo „Použi subagenta map-editor na ...“.

## Štruktúra

| Súbor | Obsah |
|---|---|
| `CLAUDE.md` | Vstupný bod pre agentov – pravidlá, mapa dokumentov |
| `docs/01_VISION.md` | Čo hra je, pre koho, čo je „hotovo" |
| `docs/02_GAME_DESIGN.md` | Režimy, obtiažnosti, kúzla, chaos, ovládanie, kocky, podstavy |
| `docs/03_ARCHITECTURE.md` | Moduly, priečinky, scény, autoloady, rozhrania |
| `docs/04_NETWORKING.md` | Sieťový model, lobby, synchronizácia veží |
| `docs/05_DATA_FORMATS.md` | JSON formát máp, presetov, nastavení |
| `docs/06_ART_AUDIO.md` | Vizuálny štýl (maľovaný, Ghibli nálada), zvuk |
| `docs/07_CODING_STANDARDS.md` | Pravidlá kódu – jednoduchý, modulárny, testovateľný |
| `docs/08_ROADMAP.md` | Milestony M0–M10 s akceptačnými kritériami |
| `docs/09_TESTING_RELEASE.md` | Testovanie, export .exe, balenie do zipu |
| `agents/*.md` | Zadania pre jednotlivé role agentov |
| `data/` | Ukážkové mapy a presety obtiažností |

## Hranie s kamošmi (keď bude hotové)

Všetci si nainštalujte **Tailscale** (alebo Radmin VPN / ZeroTier) a pridajte sa do jednej siete. Host dá *Hostovať hru*, ostatní *Pripojiť* a zadajú jeho Tailscale IP. Port: UDP 7777.

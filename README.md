# OSTT-oppsett (Fedora / GNOME Wayland)

Backup av norsk talegjenkjenning med `ostt` (`0.0.40-vulkan`), `parakeet/pianissimo-no` (lokal GTX 1650), `NB-Whisper Large` (server `192.168.1.200:8000`) og `tinyasr` (lokal CPU), samt valgfri skybasert etterbehandling og CopyQ-kontekst via `llm` + OpenRouter.

> Tunge modellfiler (`~/.local/share/ostt/`), binærfiler (`~/.local/bin/tinyasr`, `~/.local/bin/llm`) og **API-nøkler (`~/.config/io.datasette.llm/keys.json`)** lagres **ikke** her, men settes opp på nytt ved gjenoppretting.

## Hvor filene skal

| Fil i dette repoet | Skal ligge her på PC-en | Merknad |
| :--- | :--- | :--- |
| `ostt.toml` | `~/.config/ostt/ostt.toml` | Modellvalg, `[text.replace]` og `[process.actions.*]` |
| `ostt-toggle.sh` | `~/.local/bin/ostt-toggle.sh` | Kjørbar (`chmod +x`), tar `<action>` + valgfritt antall CopyQ-utklipp, viser infobobler |
| `ostt-tinyasr-no.sh` | `~/.local/bin/ostt-tinyasr-no.sh` | Kjørbar (`chmod +x`), wrapper for bokmål |
| `ostt-daemon.service` | `~/.config/systemd/user/ostt-daemon.service` | Kun referanse – opprettes av `ostt daemon install` |
| `ydotool-override.conf` | `/etc/systemd/system/ydotool.service.d/override.conf` | Fedora-fiks for `/tmp/.ydotool_socket` (krever `sudo`) |

## Gjenoppretting på ny / krasjet PC

### 1. Installer avhengigheter, `ostt`, modeller og `llm`

```bash
sudo dnf install wl-clipboard ydotool libnotify pipewire-utils copyq uv
curl -fsSL https://ostt.ai/install | bash
ostt model local download parakeet/pianissimo-no
uv tool install --python 3.12 --no-build tinyasr

# For valgfri etterbehandling via OpenRouter
uv tool install llm # (evt. pipx install llm)
llm install llm-openrouter
llm keys set openrouter
```

### 2. Kopier filene på plass (kjør fra mappen der dette repoet ligger)

```bash
set -euo pipefail
mkdir -p ~/.config/ostt ~/.local/bin

cp ostt.toml ~/.config/ostt/ostt.toml
cp ostt-toggle.sh ~/.local/bin/ostt-toggle.sh
cp ostt-tinyasr-no.sh ~/.local/bin/ostt-tinyasr-no.sh
chmod +x ~/.local/bin/ostt-toggle.sh ~/.local/bin/ostt-tinyasr-no.sh

# Sett opp autostart-tjeneste (laster pianissimo-no på GPU ved innlogging)
ostt daemon install
ostt daemon status
```

*(Merk: Hvis du har et annet brukernavn enn `jviksaas` på den nye maskinen, oppdater stiene under `[command.tinyasr-no]`, `[process.agents.llm]` og `ostt-context.txt` i `~/.config/ostt/ostt.toml`, samt i GNOME-snarveiene.)*

### 3. Kun på fersk Fedora-installasjon: sett opp `ydotool`

```bash
sudo mkdir -p /etc/systemd/system/ydotool.service.d
sudo cp ydotool-override.conf /etc/systemd/system/ydotool.service.d/override.conf
sudo gpasswd -a "$USER" input
sudo systemctl daemon-reload
sudo systemctl enable --now ydotool
# Start PC-en på nytt (eller kjør: loginctl terminate-user "$USER") for at input-gruppen skal gjelde
```

### 4. Legg inn GNOME-snarveier

Gå til **Settings → Keyboard → View and Customize Shortcuts → Custom Shortcuts** og legg inn de du vil bruke:

| Name | Command | Shortcut | Kjøring |
| :--- | :--- | :--- | :--- |
| `OSTT Toggle` | `/home/jviksaas/.local/bin/ostt-toggle.sh` | `Ctrl+Shift+Alt+O` | **100 % lokalt** (ingen sky) |
| `OSTT Svensk` | `/home/jviksaas/.local/bin/ostt-toggle.sh sv` | *(valgfri)* | Lokalt opptak → sky (`gemma-4-26b-a4b-it`) |
| `OSTT Engelsk` | `/home/jviksaas/.local/bin/ostt-toggle.sh en` | *(valgfri)* | Lokalt opptak → sky (`gemma-4-26b-a4b-it`) |
| `OSTT Rydd opp norsk` | `/home/jviksaas/.local/bin/ostt-toggle.sh rydd` | *(valgfri)* | Lokalt opptak → sky (`gemma-4-31b-it`) |
| `OSTT Skriv e-post` | `/home/jviksaas/.local/bin/ostt-toggle.sh epost` | *(valgfri)* | Lokalt opptak → sky (`gemma-4-31b-it`) |
| `OSTT Punktliste` | `/home/jviksaas/.local/bin/ostt-toggle.sh punkt` | *(valgfri)* | Lokalt opptak → sky (`gemma-4-31b-it`) |
| `OSTT Kontekst 1` | `/home/jviksaas/.local/bin/ostt-toggle.sh kontekst 1` | *(valgfri)* | Lokalt + siste CopyQ-utklipp → sky (`claude-haiku-5.5`) |
| `OSTT Kontekst 2` | `/home/jviksaas/.local/bin/ostt-toggle.sh kontekst 2` | *(valgfri)* | Lokalt + 2 siste CopyQ-utklipp → sky (`claude-haiku-5.5`) |
| `OSTT Kontekst 3` | `/home/jviksaas/.local/bin/ostt-toggle.sh kontekst 3` | *(valgfri)* | Lokalt + 3 siste CopyQ-utklipp → sky (`claude-haiku-5.5`) |

**Slik bruker du snarveiene:**

- Samme skript (`ostt-toggle.sh`) styrer alt: trykk én gang for å starte opptak, trykk igjen for å stoppe, transkribere, etterbehandle og lime inn. *(Bruk alltid små bokstaver i action-navnet, f.eks. `sv`, ikke `SV`.)*
- Alle actions ligger klare i `ostt.toml` – du trenger bare å binde GNOME-snarvei for de du faktisk bruker.
- Infoboblen leser automatisk `name` og `model` fra `ostt.toml`, så du ser alltid hvilken etterbehandling og sky-modell som brukes.

## Etterbehandling (OpenRouter / sky)

### Tilgjengelige actions i `ostt.toml`

- **`sv`** – Oversett muntlig norsk (inkl. slang) til naturlig svensk (`google/gemma-4-26b-a4b-it`)
- **`en`** – Oversett muntlig norsk til naturlig engelsk (`google/gemma-4-26b-a4b-it`)
- **`rydd`** – Rydd opp diktert norsk: fjerner fyllord, retter tegnsetting og små talefeil (`google/gemma-4-31b-it`)
- **`epost`** – Gjør om muntlige notater til en klar og kortfattet norsk e-post (`google/gemma-4-31b-it`)
- **`punkt`** – Gjør om teksten til en ryddig punktliste (`google/gemma-4-31b-it`)
- **`kontekst`** – Bruker de *N* siste tekstutklippene fra CopyQ som kontekst til en muntlig instruksjon (`anthropic/claude-haiku-5.5`)

### CopyQ-kontekst (`kontekst 1`, `kontekst 2`, `kontekst 3`)

- **Slik fungerer det:** Når du starter opptak med `ostt-toggle.sh kontekst <N>` (default `1` hvis tallet utelates, maks `10`), henter skriptet de *N* nyeste **tekstutklippene** fra CopyQ (`copyq read`), hopper automatisk over bilder/tomme oppføringer og merker dem som `<utklipp nr="1" pos="nyest">`, `nr="2"`, osv.
- **Lagring og rydding:** Konteksten lagres midlertidig i `/run/user/1000/ostt-context.txt` (privat brukermappe) og slettes så fort transkriberingen/etterbehandlingen er ferdig. Hvert utklipp avgrenses til maks 4 000 tegn.
- **Erstatte markert tekst i nettleser/app:** Merk teksten, trykk `Ctrl+C`, la markeringen stå og bruk `kontekst 1` – når innlimingen kjører, erstattes teksten automatisk.
- **Flette / svare med flere utklipp:** Kopier f.eks. et utkast og en prisliste etter hverandre, bruk `kontekst 2` og si *«Flett disse sammen til en høflig e-post»*.
- **Isolasjon:** Vanlige snarveier (`ostt-toggle.sh`, `sv`, `en`, `rydd`, `epost`, `punkt`) leser **aldri** CopyQ-historikken.
- **Infoboble:** Første trykk viser en kort forhåndsvisning av hvert utklipp som ble tatt med (slik at du ser med én gang hvis et gammelt utklipp ikke burde vært med).

### Modellvalg og pris (per januar 2027)

- **Oversettelser (`sv`, `en`):** `openrouter/google/gemma-4-26b-a4b-it` – **$0,033 inn / $0,121 ut per 1M tokens**. Lynrask MoE-modell (3,8B aktive parametere), ingen `:free`/429-kø og reasoning av som standard (~175 000 korte oversettelser per dollar).
- **Tekstforbedring (`rydd`, `epost`, `punkt`):** `openrouter/google/gemma-4-31b-it` – **$0,059 inn / $0,098 ut per 1M tokens**. Tett 31B-modell helt i toppen på Nasjonalbibliotekets norske LLM-leaderboard, reasoning av som standard (ingen skjulte tenketokens) og enda billigere på output (~48 000 e-poster per dollar).
- **Kontekst (`kontekst`):** `openrouter/anthropic/claude-haiku-5.5` – **$0,10 inn / $0,50 ut per 1M tokens**. Rask (~164–182 tok/s), fersk kunnskap (juni 2026) og ekstra sterk på å følge sammensatte instruksjoner på tvers av 2–3 utklipp (adaptiv tenking på som standard). *(Tips: `openrouter/google/gemma-4-31b-it` funker også som billigere reserve hvis ønskelig.)*

### Personvern og feilhåndtering

- Den vanlige snarveien (`ostt-toggle.sh` uten argument) sender ingenting ut av PC-en.
- Ved etterbehandling skjer lydopptak og talegjenkjenning fortsatt **lokalt** – kun den ferdige teksten (og evt. valgte CopyQ-utklipp for `kontekst`) sendes til OpenRouter.
- Unngå å bruke `kontekst 2`/`3` rett etter at du har kopiert passord eller sensitiv info (se forhåndsvisningen i infoboblen).
- Ved sky-/API-feil (`exit 3`) faller `ostt` automatisk tilbake til å lime inn den lokale norske råteksten.
- **Legge til en helt ny etterbehandling:** Legg til en `[process.actions.<navn>]`-blokk med `name`, `model` og prompt i `ostt.toml`, og opprett en GNOME-snarvei til `/home/jviksaas/.local/bin/ostt-toggle.sh <navn>` (`ostt-toggle.sh` trenger ikke endres).

*(API-nøkkelen settes kun via `llm keys set openrouter` og skal aldri committes til GitHub.)*

## Nyttige kommandoer

- **Sjekk at GPU-daemon kjører:** `ostt daemon status`
- **Frigjør ~710 MB VRAM midlertidig:** `ostt daemon stop` *(og `ostt daemon start` etterpå)*
- **Etter oppgradering av `ostt`:** `ostt daemon restart`
- **Engangstest av annen transkriberingsmodell:**
  - `ostt -m http/nb-whisper`
  - `ostt -m command/tinyasr-no`
- **Sammenlign modeller på siste opptak:** `ostt retry -m http/nb-whisper --format json`
- **Kjør etterbehandling i etterkant på siste opptak:**

  ```bash
  ostt process sv
  ostt process en
  ostt process rydd
  ostt process epost
  ostt process punkt
  ```

  *(Legg på `-c` for utklippstavle, f.eks. `ostt process epost -c`, eller `--paste` for direkte innliming.)*
- **Test en etterbehandlings-prompt med egen tekst:**

  ```bash
  echo "eh ja asså jeg må huske å kjøpe melk og sende faktura til Ole liksom" | ostt process - rydd
  ```

- **Sjekk at CopyQ leser utklipp i nettleser/Wayland:**

  ```bash
  copyq read 0; echo "---"; copyq read 1; echo "---"; copyq read 2
  ```

- **List tilgjengelige OpenRouter-modeller i `llm`:** `llm models | grep openrouter`

## Målt ytelse ved oppsett (GTX 1650 + server)

- `parakeet/pianissimo-no` (varm i `ostt daemon`, Vulkan0): **~205 ms**
- `http/nb-whisper` (server `192.168.1.200:8000`): **~559–708 ms**
- `command/tinyasr-no` (lokal CPU, kaldstart): **~1133 ms**

# OSTT-oppsett (Fedora / GNOME Wayland)

Backup av norsk talegjenkjenning med `ostt` (`0.0.40-vulkan`), `parakeet/pianissimo-no` (lokal GTX 1650), `NB-Whisper Large` (server `192.168.1.200:8000`) og `tinyasr` (lokal CPU), samt valgfri skybasert etterbehandling via `llm` + OpenRouter.

> Tunge modellfiler (`~/.local/share/ostt/`), binærfiler (`~/.local/bin/tinyasr`, `~/.local/bin/llm`) og **API-nøkler (`~/.config/io.datasette.llm/keys.json`)** lagres **ikke** her, men settes opp på nytt ved gjenoppretting.

## Hvor filene skal

| Fil i dette repoet | Skal ligge her på PC-en | Merknad |
| :--- | :--- | :--- |
| `ostt.toml` | `~/.config/ostt/ostt.toml` | Modellvalg, `[text.replace]` og `[process.actions.*]` |
| `ostt-toggle.sh` | `~/.local/bin/ostt-toggle.sh` | Kjørbar (`chmod +x`), tar valgfritt action-argument og viser infoboble |
| `ostt-tinyasr-no.sh` | `~/.local/bin/ostt-tinyasr-no.sh` | Kjørbar (`chmod +x`), wrapper for bokmål |
| `ostt-daemon.service` | `~/.config/systemd/user/ostt-daemon.service` | Kun referanse – opprettes av `ostt daemon install` |
| `ydotool-override.conf` | `/etc/systemd/system/ydotool.service.d/override.conf` | Fedora-fiks for `/tmp/.ydotool_socket` (krever `sudo`) |

## Gjenoppretting på ny / krasjet PC

### 1. Installer avhengigheter, `ostt`, modeller og `llm`

```bash
sudo dnf install wl-clipboard ydotool libnotify pipewire-utils uv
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

*(Merk: Hvis du har et annet brukernavn enn `jviksaas` på den nye maskinen, oppdater stiene under `[command.tinyasr-no]` og `[process.agents.llm]` i `~/.config/ostt/ostt.toml`, samt i GNOME-snarveiene.)*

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
| `OSTT Svensk` | `/home/jviksaas/.local/bin/ostt-toggle.sh sv` | *(valgfri)* | Lokalt opptak → sky |
| `OSTT Rydd opp norsk` | `/home/jviksaas/.local/bin/ostt-toggle.sh rydd` | *(valgfri)* | Lokalt opptak → sky |
| `OSTT Skriv e-post` | `/home/jviksaas/.local/bin/ostt-toggle.sh epost` | *(valgfri)* | Lokalt opptak → sky |
| `OSTT Punktliste` | `/home/jviksaas/.local/bin/ostt-toggle.sh punkt` | *(valgfri)* | Lokalt opptak → sky |
| `OSTT Engelsk` | `/home/jviksaas/.local/bin/ostt-toggle.sh en` | *(valgfri)* | Lokalt opptak → sky |

**Slik bruker du snarveiene:**

- Alle etterbehandlings-actions (`sv`, `rydd`, `epost`, `punkt`, `en`) ligger klare i `ostt.toml` – **du trenger ikke binde snarvei for alle** før du vil bruke dem.
- Samme skript (`ostt-toggle.sh`) styrer alt: trykk én gang for å starte opptak, trykk igjen for å stoppe, transkribere, etterbehandle og lime inn. *(Merk: bruk alltid små bokstaver i argumentet, f.eks. `sv`, ikke `SV`.)*
- Infoboblen henter automatisk `name` og `model` fra `ostt.toml`, så du ser alltid hva som kjører.

## Etterbehandling (OpenRouter / sky)

- **Tilgjengelige actions i `ostt.toml`:**
  - `sv` – Oversett muntlig norsk (inkl. slang) til naturlig svensk
  - `rydd` – Rydd opp diktert norsk (fjerner fyllord, retter tegnsetting og små talefeil)
  - `epost` – Gjør om muntlige notater til en klar og kortfattet norsk e-post
  - `punkt` – Gjør om teksten til en ryddig punktliste
  - `en` – Oversett muntlig norsk til naturlig engelsk
- **Personvern:** Den vanlige snarveien (`ostt-toggle.sh` uten argument) sender ingenting ut av PC-en. Når en etterbehandlings-snarvei brukes, skjer fortsatt lydopptak og transkribering **lokalt** – kun den ferdig transkriberte teksten (etter `[text.replace]`) sendes til OpenRouter.
- **Modellvalg:** Standardmodell er `openrouter/google/gemini-2.5-flash-lite` (ca. 0,32 s respons, stabil uten `:free`/429-kø, reasoning av som standard, ca. $0,000018 per kort setning). Du kan sette en annen modell per action i `ostt.toml` hvis du ønsker.
- **Infobobler og feilhåndtering:** `ostt-toggle.sh` leser `name` og `model` automatisk fra `[process.actions.<navn>]` i `ostt.toml` og viser hvilken etterbehandling og sky-modell som brukes ved start, underveis og når den er ferdig. Ved feil (`exit 3`) faller `ostt` tilbake til å lime inn den lokale norske råteksten.
- **Legge til en helt ny etterbehandling:**
  1. Legg til en ny `[process.actions.<navn>]`-blokk med `name`, `model` og prompt i `ostt.toml`.
  2. Legg til en ny GNOME-snarvei til `/home/jviksaas/.local/bin/ostt-toggle.sh <navn>` (`ostt-toggle.sh` trenger ikke endres).

*(Husk å oppdatere `keys.json`-nøkkelen kun via `llm keys set openrouter` – den skal aldri committes til GitHub.)*

## Nyttige kommandoer

- **Sjekk at GPU-daemon kjører:** `ostt daemon status`
- **Frigjør ~710 MB VRAM midlertidig:** `ostt daemon stop` *(og `ostt daemon start` etterpå)*
- **Etter oppgradering av `ostt`:** `ostt daemon restart`
- **Engangstest av annen transkriberingsmodell:**
  - `ostt -m http/nb-whisper`
  - `ostt -m command/tinyasr-no`
- **Sammenlign modeller på siste opptak:** `ostt retry -m http/nb-whisper --format json`
- **Kjør etterbehandling i etterkant på siste opptak** *(fungerer også for actions uten egen snarvei)*:

  ```bash
  ostt process sv
  ostt process rydd
  ostt process epost
  ostt process punkt
  ostt process en
  ```

  *(Legg på `-c` for utklippstavle, f.eks. `ostt process epost -c`, eller `--paste` for direkte innliming.)*
- **Test en etterbehandlings-prompt med egen tekst:**

  ```bash
  echo "eh ja asså jeg må huske å kjøpe melk og sende faktura til Ole liksom" | ostt process - rydd
  ```

- **List tilgjengelige OpenRouter-modeller i `llm`:** `llm models | grep openrouter`

## Målt ytelse ved oppsett (GTX 1650 + server)

- `parakeet/pianissimo-no` (varm i `ostt daemon`, Vulkan0): **~205 ms**
- `http/nb-whisper` (server `192.168.1.200:8000`): **~559–708 ms**
- `command/tinyasr-no` (lokal CPU, kaldstart): **~1133 ms**

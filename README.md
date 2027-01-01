# OSTT-oppsett (Fedora / GNOME Wayland)

Backup av norsk talegjenkjenning med `ostt` (`0.0.40-vulkan`), `parakeet/pianissimo-no` (lokal GTX 1650), `NB-Whisper Large` (server `192.168.1.200:8000`) og `tinyasr` (lokal CPU).

> Tunge modellfiler (`~/.local/share/ostt/`) og binærfiler (`~/.local/bin/tinyasr`) lagres **ikke** her, men lastes ned på nytt ved gjenoppretting.

## Hvor filene skal

| Fil i dette repoet | Skal ligge her på PC-en | Merknad |
| :--- | :--- | :--- |
| `ostt.toml` | `~/.config/ostt/ostt.toml` | Modellvalg og profiler |
| `ostt-toggle.sh` | `~/.local/bin/ostt-toggle.sh` | Kjørbar (`chmod +x`), knyttet til snarvei |
| `ostt-tinyasr-no.sh` | `~/.local/bin/ostt-tinyasr-no.sh` | Kjørbar (`chmod +x`), wrapper for bokmål |
| `ostt-daemon.service` | `~/.config/systemd/user/ostt-daemon.service` | Kun referanse – opprettes av `ostt daemon install` |
| `ydotool-override.conf` | `/etc/systemd/system/ydotool.service.d/override.conf` | Fedora-fiks for `/tmp/.ydotool_socket` (krever `sudo`) |

## Gjenoppretting på ny / krasjet PC

### 1. Installer avhengigheter, `ostt` og modeller

```bash
sudo dnf install wl-clipboard ydotool libnotify pipewire-utils uv
curl -fsSL https://ostt.ai/install | bash
ostt model local download parakeet/pianissimo-no
uv tool install --python 3.12 --no-build tinyasr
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

*(Merk: Hvis du har et annet brukernavn enn `jviksaas` på den nye maskinen, oppdater stien under `[command.tinyasr-no]` i `~/.config/ostt/ostt.toml`.)*

### 3. Kun på fersk Fedora-installasjon: sett opp `ydotool`

```bash
sudo mkdir -p /etc/systemd/system/ydotool.service.d
sudo cp ydotool-override.conf /etc/systemd/system/ydotool.service.d/override.conf
sudo gpasswd -a "$USER" input
sudo systemctl daemon-reload
sudo systemctl enable --now ydotool
# Start PC-en på nytt (eller kjør: loginctl terminate-user "$USER") for at input-gruppen skal gjelde
```

### 4. Legg inn GNOME-snarvei

Gå til **Settings → Keyboard → View and Customize Shortcuts → Custom Shortcuts**:

- **Name:** `OSTT Toggle`
- **Command:** `/home/jviksaas/.local/bin/ostt-toggle.sh`
- **Shortcut:** `Ctrl+Shift+Alt+O`

## Nyttige kommandoer

- **Sjekk at GPU-daemon kjører:** `ostt daemon status`
- **Frigjør ~710 MB VRAM midlertidig:** `ostt daemon stop` *(og `ostt daemon start` etterpå)*
- **Etter oppgradering av `ostt`:** `ostt daemon restart`
- **Engangstest av annen modell:**
  - `ostt -m http/nb-whisper`
  - `ostt -m command/tinyasr-no`
- **Sammenlign modeller på siste opptak:** `ostt retry -m http/nb-whisper --format json`

## Målt ytelse ved oppsett (GTX 1650 + server)

- `parakeet/pianissimo-no` (varm i `ostt daemon`, Vulkan0): **~205 ms**
- `http/nb-whisper` (server `192.168.1.200:8000`): **~559–708 ms**
- `command/tinyasr-no` (lokal CPU, kaldstart): **~1133 ms**

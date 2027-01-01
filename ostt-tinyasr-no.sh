#!/usr/bin/env bash
set -euo pipefail
exec "$HOME/.local/bin/tinyasr" transcribe "$1" --model nl-sv-no-da-is-af --language no-Bokmål

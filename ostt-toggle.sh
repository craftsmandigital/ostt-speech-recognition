#!/usr/bin/env bash
set -euo pipefail

export YDOTOOL_SOCKET=/tmp/.ydotool_socket
OSTT="/usr/bin/ostt"
PIDFILE="/run/user/${UID}/ostt-rec.pid"
WAV="/run/user/${UID}/ostt-rec.wav"

enable_copyq_later() {
  (sleep 0.9; copyq enable >/dev/null 2>&1 || true) &
}

# Andre trykk: stopp opptak, transkriber og lim inn i ÉN ostt-prosess
if [ -f "$PIDFILE" ]; then
  PID="$(<"$PIDFILE" 2>/dev/null || true)"
  rm -f "$PIDFILE"

  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
    kill -INT "$PID" 2>/dev/null || true
    i=0
    while kill -0 "$PID" 2>/dev/null && [ "$i" -lt 200 ]; do
      sleep 0.005
      i=$((i + 1))
    done
  fi

  if [ -s "$WAV" ]; then
    "$OSTT" transcribe "$WAV" --paste >/dev/null 2>&1 || true
  fi
  rm -f "$WAV"

  enable_copyq_later
  exit 0
fi

# Første trykk: pause CopyQ og start opptak umiddelbart
copyq disable >/dev/null 2>&1 &
rm -f "$WAV"
pw-record --rate=16000 --channels=1 --format=s16 "$WAV" >/dev/null 2>&1 &
echo $! > "$PIDFILE"

MODEL="$(awk -F'"' '/^\[transcription\]/{f=1;next} /^\[/{f=0} f && /^model *=/{print $2; exit}' "$HOME/.config/ostt/ostt.toml")"
notify-send -t 1200 -h boolean:transient:true "OSTT (${MODEL:-ukjent})" "Tar opp..." >/dev/null 2>&1 &

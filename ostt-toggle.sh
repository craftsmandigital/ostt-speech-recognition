#!/usr/bin/env bash
set -euo pipefail

export YDOTOOL_SOCKET=/tmp/.ydotool_socket
OSTT="/usr/bin/ostt"
OSTT_TOML="$HOME/.config/ostt/ostt.toml"
PIDFILE="/run/user/${UID}/ostt-rec.pid"
ACTIONFILE="/run/user/${UID}/ostt-rec.action"
CTXFILE="/run/user/${UID}/ostt-context.txt"
WAV="/run/user/${UID}/ostt-rec.wav"

ACTION="${1:-}"
CLIP_COUNT="${2:-1}"

enable_copyq_later() {
  (sleep 0.9; copyq enable >/dev/null 2>&1 || true) &
}

get_toml_value() {
  local section="$1" key="$2"
  awk -v sec="[$section]" -v k="$key" '
    function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
    /^\[/ { in_sec = (trim($0) == sec); next }
    in_sec {
      eq = index($0, "=")
      if (eq > 0 && trim(substr($0, 1, eq - 1)) == k) {
        val = trim(substr($0, eq + 1))
        if (val ~ /^".*"$/) val = substr(val, 2, length(val) - 2)
        print val
        exit
      }
    }
  ' "$OSTT_TOML" 2>/dev/null || true
}

action_uses_context() {
  local act="$1"
  awk -v sec="[process.actions.${act}]" '
    function trim(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); return s }
    /^\[/ { in_sec = (trim($0) == sec); next }
    in_sec && index($0, "ostt-context.txt") > 0 { found = 1; exit }
    END { exit(found ? 0 : 1) }
  ' "$OSTT_TOML" 2>/dev/null
}

make_preview() {
  local s="$1" len="${#1}" p
  p="${s:0:28}"
  p="${p//$'\n'/ }"
  p="${p//$'\r'/ }"
  p="${p//$'\t'/ }"
  if [ "$len" -gt 28 ]; then
    p="${p}..."
  fi
  PREVIEW="$p"
}

capture_clips() {
  local count="$1"
  local i=0 raw added=0 total=0
  CTX_INFO=""
  : > "$CTXFILE"

  if ! [[ "$count" =~ ^[0-9]+$ ]] || [ "$count" -lt 1 ]; then
    count=1
  elif [ "$count" -gt 10 ]; then
    count=10
  fi

  total="$(timeout 1 copyq count 2>/dev/null || echo 0)"
  if ! [[ "$total" =~ ^[0-9]+$ ]]; then
    total=0
  fi

  while [ "$i" -lt "$total" ] && [ "$added" -lt "$count" ]; do
    raw="$(timeout 1 copyq read "$i" 2>/dev/null || true)"
    if [ -n "${raw//[[:space:]]/}" ]; then
      raw="${raw:0:4000}"
      added=$((added + 1))
      local label="eldre"
      if [ "$added" -eq 1 ]; then
        label="nyest"
      fi
      printf '<utklipp nr="%d" pos="%s">\n%s\n</utklipp>\n\n' "$added" "$label" "$raw" >> "$CTXFILE"
      make_preview "$raw"
      CTX_INFO="${CTX_INFO}"$'\n'"#${added} (${#raw}): «${PREVIEW}»"
    fi
    i=$((i + 1))
  done

  if [ "$added" -eq 0 ]; then
    printf '%s\n' "(ingen tekstutklipp funnet i CopyQ)" > "$CTXFILE"
    CTX_INFO=$'\n'"CopyQ-kontekst: ingen tekstutklipp"
  else
    CTX_INFO=$'\n'"CopyQ (${added} utklipp):${CTX_INFO}"
  fi
}

format_action_info() {
  local act="$1"
  local pname pmodel pmodel_short
  pname="$(get_toml_value "process.actions.${act}" "name")"
  pmodel="$(get_toml_value "process.actions.${act}" "model")"
  pmodel_short="${pmodel#openrouter/}"

  PROC_LABEL="${pname:-$act}"
  if [ -n "$pmodel_short" ]; then
    PROC_BODY="${PROC_LABEL}"$'\n'"Modell: ${pmodel_short}"
  else
    PROC_BODY="${PROC_LABEL}"
  fi
}

# Andre trykk: stopp opptak, transkriber (+ valgfri etterbehandling) og lim inn
if [ -f "$PIDFILE" ]; then
  PID="$(cat "$PIDFILE" 2>/dev/null || true)"
  rm -f "$PIDFILE"

  ACTIVE_ACTION=""
  if [ -f "$ACTIONFILE" ]; then
    ACTIVE_ACTION="$(cat "$ACTIONFILE" 2>/dev/null || true)"
    rm -f "$ACTIONFILE"
  fi

  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
    kill -INT "$PID" 2>/dev/null || true
    i=0
    while kill -0 "$PID" 2>/dev/null && [ "$i" -lt 200 ]; do
      sleep 0.005
      i=$((i + 1))
    done
  fi

  if [ -s "$WAV" ]; then
    if [ -n "$ACTIVE_ACTION" ]; then
      format_action_info "$ACTIVE_ACTION"
      notify-send -t 2500 -h boolean:transient:true "OSTT · Etterbehandling" "$PROC_BODY" >/dev/null 2>&1 &
      RC=0
      "$OSTT" transcribe "$WAV" -p "$ACTIVE_ACTION" --paste >/dev/null 2>&1 || RC=$?
      if [ "$RC" -eq 0 ]; then
        notify-send -t 3000 -h boolean:transient:true "OSTT · Etterbehandling ferdig" "$PROC_BODY" >/dev/null 2>&1 &
      elif [ "$RC" -eq 3 ]; then
        notify-send -t 3500 -h boolean:transient:true "OSTT · Etterbehandling feilet" "${PROC_LABEL} feilet – limte inn norsk råtekst" >/dev/null 2>&1 &
      else
        notify-send -t 3500 -h boolean:transient:true "OSTT · Feil" "${PROC_LABEL} ga feilkode ${RC}" >/dev/null 2>&1 &
      fi
    else
      "$OSTT" transcribe "$WAV" --paste >/dev/null 2>&1 || true
    fi
  fi
  rm -f "$WAV" "$CTXFILE"

  enable_copyq_later
  exit 0
fi

# Første trykk: hent evt. N siste tekstutklipp fra CopyQ før den pauses
CTX_INFO=""
rm -f "$WAV" "$ACTIONFILE" "$CTXFILE"
if [ -n "$ACTION" ] && action_uses_context "$ACTION"; then
  capture_clips "$CLIP_COUNT"
fi

copyq disable >/dev/null 2>&1 &
if [ -n "$ACTION" ]; then
  printf '%s' "$ACTION" > "$ACTIONFILE"
fi

pw-record --rate=16000 --channels=1 --format=s16 "$WAV" >/dev/null 2>&1 &
echo $! > "$PIDFILE"

MODEL="$(get_toml_value "transcription" "model")"
LOCAL_MODEL="${MODEL:-ukjent}"

if [ -n "$ACTION" ]; then
  format_action_info "$ACTION"
  notify-send -t 3000 -h boolean:transient:true "OSTT · Tar opp (${LOCAL_MODEL})" "Etterbehandling: ${PROC_BODY}${CTX_INFO}" >/dev/null 2>&1 &
else
  notify-send -t 1200 -h boolean:transient:true "OSTT (${LOCAL_MODEL})" "Tar opp..." >/dev/null 2>&1 &
fi

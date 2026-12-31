#!/usr/bin/env bash
# Instala el último APK en las teles indicadas. Android cierra el juego al actualizarlo, así que si se está jugando se deja para después.
# Uso: dev/instalar-teles.sh [--esperar] 192.168.88.32 192.168.88.3
#   --esperar: hasta tres horas, a que el juego lleve 20 segundos sin verse en pantalla.
ADB=${ADB:-$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe}
APP=dev.jairoserrano.cinderblocks
APK=${APK:-$(dirname "$0")/../build/app/outputs/flutter-apk/app-profile.apk}
PAUSE=${PAUSE:-20}
wait=0
[[ $1 == --esperar ]] && { wait=1; shift; }

# libre, jugando o nada si no responde
state() {
  local out
  out=$("$ADB" -s "$1:5555" shell "echo conectada; dumpsys activity activities | grep mResumedActivity" 2> /dev/null | tr -d '\r')
  [[ $out == conectada* ]] || return
  [[ $out == *$APP* ]] && echo jugando || echo libre
}

for tv in "$@"; do
  "$ADB" connect "$tv:5555" > /dev/null
  s=$(state "$tv")
  if ((wait)) && [[ $s == jugando ]]; then
    free=0
    for ((i = 0; i < 540 && free < 2; i++)); do
      sleep "$PAUSE"
      s=$(state "$tv")
      [[ $s == libre ]] && free=$((free + 1)) || free=0
    done
    ((free < 2)) && s=jugando
  fi
  case $s in
    libre) echo "$tv: $("$ADB" -s "$tv:5555" install -r "$APK" 2>&1 | tail -1)" ;;
    jugando) echo "$tv: están jugando, no se actualiza" ;;
    *) echo "$tv: no responde" ;;
  esac
done

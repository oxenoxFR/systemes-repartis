#!/bin/bash
# Sonde la VIP toutes les 0,5 s : heure, code HTTP (000 = pas de reponse), noeud qui sert.
VIP=${1:-192.168.56.100}
while true; do
  out=$(curl -s -o /dev/null -D - --max-time 0.4 "http://$VIP/health" 2>/dev/null)
  code=$(awk 'NR==1{print $2}' <<<"$out"); code=${code:-000}
  node=$(awk -F': ' 'tolower($1)=="x-served-by"{print $2}' <<<"$out" | tr -d '\r')
  echo "$(date +%T.%3N) $code ${node:--}"
  sleep 0.5
done

#!/bin/bash
# hshot.sh NOM SCRIPT : execute SCRIPT (sortie reelle enregistree), rend un PNG facon terminal, sans fenetre
name=$1 script=$2; out=/tmp/claude-1000/shots2; mkdir -p $out
bash -c "source ~/VMs/oreade/shots/tp2/lib.sh >/dev/null; source $script" > $out/$name.raw 2>&1 </dev/null
sed -e 's/\r$//' -e 's/\x1b\][^\a]*\a//g' -e '/^0%\.\.\./d' -e '/^Script \(started\|done\)/d' $out/$name.raw | aha --no-header > $out/$name.body
lines=$(wc -l < $out/$name.body); h=$(( lines*19 + 80 ))
cat > $out/$name.html <<H
<html><head><meta charset="utf-8"><style>
body{margin:0;background:#c8ccd0;padding:18px}
.win{background:#232627;border-radius:8px;box-shadow:0 4px 18px #0006;overflow:hidden;width:1060px}
.bar{background:#31363b;color:#fcfcfc;font:13px sans-serif;text-align:center;padding:7px}
pre{margin:0;padding:10px 12px;color:#fcfcfc;font:14px/19px 'Hack','DejaVu Sans Mono',monospace;white-space:pre-wrap}
</style></head><body><div class="win"><div class="bar">TP2 - Systemes repartis — terminal (david@fedora)</div><pre>$(cat $out/$name.body)</pre></div></body></html>
H
google-chrome --headless=new --disable-gpu --hide-scrollbars --user-data-dir=$out/chrome --window-size=1100,$((h+40)) \
  --screenshot=$HOME/Téléchargements/TP2/rendu/captures/$name.png file://$out/$name.html >/dev/null 2>&1

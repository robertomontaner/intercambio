#!/bin/bash
# enviar.sh CARPETA_DESTINO archivo... : copia sin pisar nada (si existe, anade -2, -3...).
dir=$1; shift
for f in "$@"; do
  f=${f%/}; n=$(basename "$f"); base=$n; ext=""
  if [ ! -d "$f" ]; then case "$n" in ?*.*) base=${n%.*}; ext=.${n##*.};; esac; fi
  d="$dir/$n"; i=2
  while [ -e "$d" ] || [ -L "$d" ]; do d="$dir/$base-$i$ext"; i=$((i + 1)); done
  cp -R "$f" "$d" || exit 1
  chmod -R a+rwX "$d" || exit 1
done

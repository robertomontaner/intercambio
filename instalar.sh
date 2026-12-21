#!/bin/bash
# Carpeta comun entre usuarios del Mac: cada 5 segundos abre los permisos de lo que se meta.
# Instalar:  sudo bash instalar.sh
# Quitar:    sudo bash instalar.sh quitar   (no borra la carpeta ni los archivos)
DIR=/Users/Shared/Intercambio
ID=local.intercambio.permisos
PLIST=/Library/LaunchDaemons/$ID.plist

if [ "$(id -u)" -ne 0 ]; then echo "Lanzalo con: sudo bash $0"; exit 1; fi

launchctl bootout "system/$ID" 2>/dev/null
if [ "$1" = "quitar" ]; then
  rm -f "$PLIST"
  echo "Quitado. La carpeta $DIR sigue ahi."
  exit 0
fi

if [ -L "$DIR" ]; then echo "$DIR es un enlace: no sigo."; exit 1; fi
mkdir -p "$DIR" && chmod 777 "$DIR" || exit 1

cat > "$PLIST" <<FIN
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$ID</string>
  <key>ProgramArguments</key><array>
    <string>/bin/sh</string><string>-c</string>
    <string>/usr/bin/find $DIR -type d ! -perm -0777 -exec /bin/chmod a+rwx {} + ; /usr/bin/find $DIR -type f ! -perm -0666 -exec /bin/chmod a+rwX {} +</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>StartInterval</key><integer>5</integer>
</dict></plist>
FIN
chown root:wheel "$PLIST" && chmod 644 "$PLIST"
sleep 1
launchctl bootstrap system "$PLIST" || { echo "No se ha podido activar."; exit 1; }
echo "Listo. Mete cosas en $DIR"

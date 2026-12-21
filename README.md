# Intercambio

App para macOS (14 o superior) que prepara y gestiona una carpeta común entre los usuarios del Mac: `/Users/Shared/Intercambio`. Un servicio del sistema abre cada 5 segundos los permisos de lo que se meta en ella, para que todos los usuarios puedan leerlo y modificarlo.

## Descarga

Descarga [Intercambio.dmg](Intercambio.dmg), ábrelo y arrastra la app a Aplicaciones. Al abrirla, pulsa "Preparar" (pide la contraseña de administrador).

## Archivos

- `main.swift` - la app (SwiftUI): estado, comprobación, preparar/reparar y soltar archivos para copiarlos.
- `Info.plist` - datos de la app.
- `instalar.sh` - crea la carpeta e instala el servicio de permisos (`sudo bash instalar.sh`, o `sudo bash instalar.sh quitar` para quitarlo).
- `enviar.sh` - copia archivos a la carpeta sin pisar nada.
- `crear-dmg.sh` - compila la app y genera `Intercambio.dmg` (necesita las herramientas de línea de comandos de Xcode).

## Compilar

```bash
bash crear-dmg.sh
```

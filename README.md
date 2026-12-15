# Notchito

**Un compañero en el notch de tu Mac.** Pasá el cursor por la cámara para ver qué está sonando, consultar tu agenda o arrancar un bloque de concentración con Vader. Cuando cerrás el panel, lo esencial queda a la vista en una franja compacta.

## Qué podés hacer

- **Escuchar música.** Controlá Spotify o Música, mirá la portada de lo que suena y activá un pulso que responde a los golpes y la intensidad del audio.
- **Concentrarte.** Arrancá un Pomodoro de 25 minutos, pausalo o reanudalo y tomá un descanso de 5 minutos. La cuenta regresiva se ve con el notch cerrado.
- **Interactuar con Vader.** El casco sigue el cursor y responde a clics, pulsaciones largas y arrastres. Vader también reacciona al cambiar de tema, abrir ciertas apps o volver después de una pausa.
- **Tener la agenda a mano.** Consultá los calendarios de macOS, incluidos los de Google que tengas habilitados en Cuentas de Internet, y abrí los enlaces de tus reuniones.
- **Usar la bandeja, los atajos y la cámara.** Arrastrá archivos al notch, organizá accesos a tus apps y carpetas, sacá fotos y consultá el estado de la Mac.

## Cómo usarlo

Notchito está hecho con **SwiftUI y AppKit** para **macOS 14 o posterior**. Necesitás Swift y las herramientas de línea de comandos de Xcode para compilarlo. En una Mac sin notch físico, el panel aparece centrado en la barra superior.

```sh
git clone https://github.com/agustinraggi/notchtito.git
cd notchtito
./crear-app.sh --solo-compilar
open Notchito.app
```

El comando genera `Notchito.app` dentro del proyecto. Para instalarla desde el script, ejecutá `./crear-app.sh`.

Pasá el cursor por el notch para abrir el panel. Tocá el casco para ver a Vader y los controles del Pomodoro. En **Música → Activar pulso**, macOS te pedirá permiso para leer el audio de Spotify o Música. El pulso en vivo requiere macOS 14.2 o posterior.

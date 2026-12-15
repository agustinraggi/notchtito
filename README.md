# Notchito

**Vader se mudó al notch de tu Mac.** Poné un tema, arrancá un Pomodoro o recuperá un archivo con solo acercarte al borde de la pantalla. Y cuando vuelvas de una pausa, capaz Vader te está esperando.

[⬇️ Descargar Notchito](https://github.com/agustinraggi/notchtito/releases/latest)

![Vista de referencia de Notchito con Vader, el pulso musical y el Pomodoro](docs/notchito-preview.png)

## Qué podés hacer

- **Escuchar música.** Controlá Spotify o Música, mirá la portada de lo que suena y activá un pulso que responde a los golpes y la intensidad del audio.
- **Concentrarte.** Arrancá un Pomodoro de 25 minutos, pausalo o reanudalo y tomá un descanso de 5 minutos. La cuenta regresiva se ve con el notch cerrado.
- **Interactuar con Vader.** El casco sigue el cursor y responde a clics, pulsaciones largas y arrastres. Vader también reacciona al cambiar de tema, abrir ciertas apps o volver después de una pausa.
- **Tener la agenda a mano.** Consultá los calendarios de macOS, incluidos los de Google que tengas habilitados en Cuentas de Internet, y abrí los enlaces de tus reuniones.
- **Usar la bandeja, los atajos y la cámara.** Arrastrá archivos al notch, organizá accesos a tus apps y carpetas, sacá fotos y consultá el estado de la Mac.

## Descarga e instalación

Descargá el ZIP para **macOS 14 o posterior**, descomprimilo y arrastrá `Notchito.app` a **Aplicaciones**. En una Mac sin notch físico, el panel aparece centrado en la barra superior. [Descargar la versión más reciente](https://github.com/agustinraggi/notchtito/releases/latest)

La descarga usa una firma ad hoc y queda pendiente de notarización. Es posible que macOS pida una confirmación al abrirla por primera vez. [Ayuda de Apple para abrir apps descargadas](https://support.apple.com/es-la/102445)

## Compilar desde el código

Notchito está hecho con SwiftUI y AppKit. Para compilarlo necesitás Swift y las herramientas de línea de comandos de Xcode.

```sh
git clone https://github.com/agustinraggi/notchtito.git
cd notchtito
./crear-app.sh --solo-compilar
open Notchito.app
```

El comando genera `Notchito.app` dentro del proyecto. Podés agregar `--universal` para compilar para Apple Silicon e Intel, o ejecutar `./crear-app.sh` para compilar e instalar en tu Mac.

Pasá el cursor por el notch para abrir el panel. Tocá el casco para ver a Vader y los controles del Pomodoro. En **Música → Activar pulso**, macOS te pedirá permiso para leer el audio de Spotify o Música. El pulso en vivo requiere macOS 14.2 o posterior.

## En segundo plano

Notchito recibe los cambios de reproducción de Spotify y Música mediante eventos de macOS. La cámara se activa al abrir su pestaña y el monitor solo consulta la lista de procesos con el panel **Sistema** abierto. Al pausar la música, el pulso deja de capturar audio.

### Consumo medido

Prueba local de 20 segundos por condición en una Mac con Apple M5, 16 GB de RAM y macOS 27.2.1. El notch estuvo cerrado en todas las muestras y se usó la misma canción para ambas pruebas con Spotify. La CPU corresponde al promedio sobre un núcleo y la memoria es la mediana del RSS de Notchito.

| Condición | CPU 3.0.1 | CPU 3.0.2 | Memoria 3.0.1 | Memoria 3.0.2 |
| --- | ---: | ---: | ---: | ---: |
| Reposo, Spotify pausado | 0,00 % | 0,05 % | 93,2 MiB | 93,4 MiB |
| Spotify con pulso activo | 5,05 % | 0,69 % | 118,4 MiB | 105,3 MiB |

El pulso actualiza su propia capa de Core Animation. El detector conserva la frecuencia de análisis y agrupa dos muestras por actualización visual. Las cifras corresponden al proceso de Notchito en esa prueba.

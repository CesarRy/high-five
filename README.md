## Descripción de la aplicación

### Nombre

**High Five**

### Problema que busca resolver

Muchas aplicaciones sociales requieren registrarse, compartir datos personales o mantener conversaciones para conocer a otras personas. High Five propone una forma espontánea y sencilla de compartir un momento con alguien, sin crear una cuenta tradicional ni exponer un perfil público.

### Público objetivo

Personas que quieren conectar de manera breve y espontánea con otras personas, sin la presión de iniciar una conversación ni la obligación de compartir su identidad. También está dirigida a quienes disfrutan descubrir qué está viviendo alguien en otro lugar del mundo.

### Descripción general

High Five es una aplicación móvil desarrollada con Flutter. Su experiencia gira en torno a un botón: cuando dos personas lo presionan dentro de una misma ventana de encuentro, ambos teléfonos vibran y muestran un high five. La app presenta información aproximada de la otra persona, como su ciudad, país, distancia y diferencia de tiempo entre las pulsaciones.

Después del encuentro, cada persona captura una foto del momento. Las fotos se intercambian y se muestran durante cinco segundos antes de desaparecer. La aplicación también permite guardar encuentros en una bitácora, elegir intereses, explorar un mapa y decidir si se desea conectar con la otra persona.

High Five no requiere nombre, correo ni contraseña. Cada persona usa una sesión anónima y decide qué información compartir. Las redes sociales solo se revelan cuando ambas personas aceptan conectar.

## Funcionalidades

- **High five en tiempo real:** permite buscar a otra persona y muestra el encuentro cuando ambas presionan el botón dentro de la ventana establecida. Los teléfonos vibran y la app muestra la diferencia temporal entre las pulsaciones.
- **Presencia:** muestra cuántas personas están disponibles en el alcance seleccionado y actualiza el contador cuando entran o salen de la búsqueda.
- **Alcance de búsqueda:** permite buscar en el mundo, en el país del usuario o cerca de su ubicación. Si se cambia el alcance durante una búsqueda, esta se reinicia para aplicar la nueva opción.
- **Reconexión:** intenta recuperar la conexión cuando se interrumpe y mantiene visible el estado de conexión.
- **Sesión anónima:** permite usar la aplicación sin registro tradicional y recuperar la sesión al volver a abrirla.
- **Foto del instante:** activa la cámara, permite cambiar entre la frontal y la trasera, muestra una cuenta regresiva y captura automáticamente el momento.
- **Foto efímera:** muestra la foto recibida durante cinco segundos y después la elimina. Las imágenes no se guardan en la bitácora.
- **Ubicación aproximada:** obtiene la ciudad y el país del usuario para mostrarlos durante el encuentro, sin compartir su ubicación exacta.
- **Perfil invisible:** permite escoger hasta cinco intereses, agregar opcionalmente una red social y elegir qué nivel de precisión de ubicación compartir.
- **Intereses en común:** permite mostrar los intereses coincidentes después del encuentro.
- **Conexión mutua:** permite intercambiar redes sociales solo cuando ambas personas eligen conectar.
- **Salas con código:** permite crear o ingresar a una sala para limitar la búsqueda a un grupo determinado.
- **Reportes y bloqueo:** permite reportar un encuentro, ocultar la foto y evitar futuros encuentros entre las sesiones involucradas. El sistema puede bloquear temporalmente una sesión que alcance el límite de reportes.
- **Bitácora:** guarda localmente información de los encuentros, como hora, país, ciudad, diferencia temporal, intereses compartidos y récord personal. No almacena fotos.
- **Mapa:** muestra los encuentros en un mapa mediante ubicaciones aproximadas, con agrupaciones y un resumen por ciudad.
- **Estadísticas globales:** muestra información agregada sobre la actividad reciente, como la cantidad de encuentros y los países participantes.

## Pantallas

### `WelcomeView` — Bienvenida

![Captura de WelcomeView](screenshots/welcome_view.png)

Presenta la propuesta de High Five y permite empezar sin crear una cuenta. Al continuar, la aplicación inicia o recupera la sesión anónima y conduce a la pantalla principal.

### `HomeView` — Pantalla principal

![Captura de HomeView](screenshots/home_view.png)

Es el centro de la experiencia. Permite iniciar una búsqueda, consultar cuántas personas están disponibles, revisar el estado de conexión y seleccionar el alcance. Durante la búsqueda, muestra una animación y permite cancelarla. Cuando ocurre un encuentro, presenta la señal de high five, el país y la ciudad aproximados de la otra persona, la distancia y la diferencia temporal.

### `ScopeSheet` — Selector de alcance

![Captura de ScopeSheet](screenshots/scope_sheet.png)

Se abre desde la pantalla principal y permite elegir entre **Mundo**, **Mi país** y **Cerca**. La selección se conserva para las próximas aperturas y determina qué grupo de personas se considera para la búsqueda y el contador de presencia.

### `InstantPhotoView` — El instante

![Captura de InstantPhotoView](screenshots/instant_photo_view.png)

Se muestra después del high five. Activa la cámara, permite elegir la cámara frontal o trasera y toma la foto después de una cuenta regresiva de tres segundos. Luego muestra la foto recibida durante cinco segundos y la elimina al terminar el tiempo.

### `HistoryView` — Bitácora

![Captura de HistoryView](screenshots/history_view.png)

Muestra los encuentros anteriores en orden cronológico. Cada registro incluye la información permitida del encuentro, como ciudad o país, hora, diferencia temporal, intereses compartidos y récord personal. Las fotos no se guardan ni se muestran en esta pantalla.

### `ProfileView` — Perfil invisible

![Captura de ProfileView](screenshots/profile_view.png)

Permite configurar hasta cinco intereses, agregar o editar una red social opcional y elegir la precisión de ubicación que se desea compartir. Las preferencias son privadas y la red social solo se revela después de una aceptación mutua.

### `MapView` — Mapa

![Captura de MapView](screenshots/map_view.png)

Permite explorar geográficamente los encuentros usando ubicaciones aproximadas. Muestra conexiones entre lugares, agrupaciones de encuentros y un resumen de actividad por ciudad.

### `RoomSheet` — Sala con código

![Captura de RoomSheet](screenshots/room_sheet.png)

Permite crear una sala o ingresar a una existente mediante un código de cuatro letras. Mientras está en una sala, la búsqueda se limita a sus participantes.

### `MatchView` — Encuentro

![Captura de MatchView](screenshots/match_view.png)

Presenta la animación del choque y la señal visual de high five. Muestra la información aproximada de la otra persona y permite continuar al instante, conectar si ambas personas aceptan, terminar el encuentro o reportarlo.

### `StatisticsView` — Estadísticas globales

![Captura de StatisticsView](screenshots/home_view.png)

Muestra estadísticas agregadas de la actividad de High Five, como los encuentros de las últimas 24 horas y los países participantes, sin presentar datos que identifiquen a una persona.

## Flujo de navegación

```text
Primera apertura
    WelcomeView
        └── Empezar
              └── Sesión anónima
                    └── HomeView

Aperturas posteriores
    Sesión anónima restaurada
        └── HomeView

Desde HomeView
    ├── Selector de alcance ──> ScopeSheet ──> HomeView
    ├── Iniciar búsqueda ─────> Búsqueda ──> cancelar ──> HomeView
    ├── Coincidencia ─────────> MatchView
    │                              ├── El instante ──> InstantPhotoView
    │                              ├── Conexión mutua
    │                              ├── Reportar
    │                              └── Terminar ──> HomeView
    ├── Bitácora ─────────────> HistoryView
    ├── Perfil ───────────────> ProfileView
    ├── Mapa ─────────────────> MapView
    ├── Sala ─────────────────> RoomSheet
    └── Estadísticas ─────────> StatisticsView
```

## Tecnologías utilizadas

- **Flutter y Dart:** desarrollo de la aplicación móvil.
- **Firebase Authentication:** gestión de sesiones anónimas.
- **Firebase Realtime Database:** presencia, disponibilidad y coordinación de encuentros en tiempo real.
- **SharedPreferences:** almacenamiento local de preferencias sencillas.
- **Isar:** almacenamiento local de la bitácora de encuentros.
- **Servicios del dispositivo:** cámara, ubicación y vibración.

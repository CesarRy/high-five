- **Épica**: una capacidad reconocible de la app (por ejemplo, «El instante»).
- **Historia**: una necesidad concreta de una persona usuaria, escrita como «Como…, quiero…, para…».
- **Criterios de aceptación**: condiciones observables para considerar terminada una historia.
- **Prioridad**: **MVP** para el primer recorrido demostrable; **P1** para completar las funciones principales; **P2** para extras y mejoras.
- Las tareas técnicas (widgets, ViewModels, repositorios, reglas Firebase, datos de prueba) se crean dentro de la historia que habilitan. Así se evita tener tareas sin una función visible asociada.

## Priorización general

- **MVP:** E1–E6 y E10 en su versión básica: bienvenida, identidad anónima, botón, presencia, encuentro, reconexión básica, foto efímera, ciudad/país y bitácora local.
- **P1:** ampliar alcance, intereses, salas, reportes y conexión mutua (E6–E9).
- **P2:** mapa, estadísticas globales y modo de ubicación precisa (E11–E12 y parte de E6).



# Épicas e historias de usuario

## E1 — Bienvenida, identidad anónima y navegación

**Objetivo:** iniciar sin registro y llevar a las áreas principales. **Prioridad:** MVP.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E1-01 | Crear la bienvenida inicial y el botón para empezar. |
| E1-02 | Conectar Firebase Auth para iniciar una sesión anónima. |
| E1-03 | Recuperar la sesión y preferencias al volver a abrir la app. |
| E1-04 | Configurar rutas entre Botón, Bitácora, Perfil y Mapa. |

- **E1-01 · Primera bienvenida.** Como usuario nuevo, quiero entender la propuesta y comenzar sin crear una cuenta. **Aceptación:** la bienvenida aparece la primera vez; «Empezar» inicia la configuración; no solicita nombre, correo ni contraseña.
- **E1-02 · Sesión anónima.** Como usuario, quiero una identidad anónima para usar las funciones en tiempo real. **Aceptación:** Firebase Auth crea o recupera sesión anónima; la app no expone el identificador; si falla, ofrece reintentar y no simula conexión exitosa.
- **E1-03 · Reingreso a la app.** Como usuario, quiero volver a usar la app sin repetir la bienvenida en cada apertura. **Aceptación:** preferencias básicas y sesión se restauran cuando sea posible; si la sesión caducó o no existe, se recupera de forma controlada.
- **E1-04 · Navegación principal.** Como usuario, quiero moverme entre Botón, Bitácora, Perfil y Mapa sin perder el estado de una búsqueda activa de forma inesperada. **Aceptación:** Se puede navegar entre Botón, Bitácora, Perfil y Mapa; al cerrar los paneles de Alcance o Sala se vuelve a la pantalla del botón y se conservan las opciones elegidas; si hay una búsqueda activa, salir o cancelarla tiene un comportamiento definido.

## E2 — Presencia y alcance de la búsqueda

**Objetivo:** ver disponibilidad y decidir el grupo dentro del cual buscar. **Prioridad:** presencia MVP; alcance P1.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E2-01 | Leer y mostrar el contador de personas disponibles en tiempo real. |
| E2-02 | Marcar al usuario disponible al buscar y quitarlo al salir. |
| E2-03 | Agregar selector Mundo / Mi país / Cerca y aplicar el filtro. |
| E2-04 | Reiniciar la búsqueda y el contador cuando cambie el alcance. |


- **E2-01 · Presencia en vivo (F2).** Como usuario, quiero ver cuántas personas están disponibles en mi alcance. **Aceptación:** contador cambia al entrar o salir participantes; se muestra estado de conexión; el conteo se limita al alcance/sala vigente.
- **E2-02 · Disponibilidad personal.** Como usuario, quiero entrar y salir de la disponibilidad para controlar cuándo puedo coincidir. **Aceptación:** al iniciar búsqueda mi presencia se publica; al cancelar o cerrar sesión deja de estar disponible; reconexión no crea duplicados.
- **E2-03 · Elegir alcance (F8).** Como usuario, quiero buscar en Mundo, Mi país o Cerca (~5 km). **Aceptación:** opción actual visible; los nuevos encuentros usan esa opción; Cerca no transmite coordenadas exactas y requiere ubicación habilitada; si falta permiso se ofrece alternativa.
- **E2-04 · Cambiar alcance durante la espera.** Como usuario, quiero que un cambio de alcance tenga un efecto claro. **Aceptación:** la búsqueda vigente se cancela o reinicia de forma explícita; el contador refleja el nuevo alcance; no se conservan candidatos del alcance anterior.

## E3 — El botón, encuentro y reconexión

**Objetivo:** coordinar un high five entre dos participantes y volver a un estado consistente ante fallos. **Prioridad:** MVP.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E3-01 | Conectar el botón para iniciar, mostrar o cancelar una búsqueda. |
| E3-02 | Emparejar dos sesiones, registrar el tiempo y abrir el encuentro. |
| E3-03 | Mostrar la animación del choque y activar vibración. |
| E3-04 | Cerrar el encuentro y volver a un estado limpio. |
| E3-05 | Reintentar conexión con esperas 1, 2, 4, 8 y 10 segundos. |
| E3-06 | Evitar emparejamientos duplicados y limpiar solicitudes vencidas. |

- **E3-01 · Iniciar high five (F1).** Como usuario, quiero tocar el botón central para buscar a alguien. **Aceptación:** el botón muestra estados disponible/buscando/cancelando; una sola solicitud activa por sesión; el toque repetido no produce encuentros duplicados.
- **E3-02 · Emparejamiento.** Como usuario, quiero coincidir con otra persona que presionó dentro de la misma ventana de encuentro. **Aceptación:** solo se emparejan dos sesiones elegibles bajo el alcance/sala; ambas reciben el mismo identificador y resultado; el diferencial temporal se calcula y muestra en ms; ventanas y límites se documentan como aproximados sujetos a red.
- **E3-03 · Animación y vibración.** Como participante, quiero sentir y ver el choque. **Aceptación:** ambos dispositivos muestran estado de choque y vibración cuando el sistema lo permite; si vibración no está disponible, la animación y señal visual siguen funcionando.
- **E3-04 · Cierre del encuentro.** Como usuario, quiero volver al botón después de terminar o cancelar. **Aceptación:** aceptar, terminar, reportar o perder la conexión deja el encuentro en estado cerrado; ninguna foto ni acción pendiente queda presentada como activa.
- **E3-05 · Reconexión automática (F3).** Como usuario, quiero que la app reintente si se cae la red o servicio. **Aceptación:** reintentos con esperas 1, 2, 4, 8 y 10 s; estado de conexión visible; al recuperar, la sesión se reanuda sin duplicar presencia ni encuentro; opción de cancelar/reintentar manualmente.
- **E3-06 · Conflictos y expiración.** Como usuario, quiero que solicitudes simultáneas no me asignen a varias personas. **Aceptación:** transacción/estado compartido impide doble emparejamiento; solicitudes vencidas se limpian o dejan de ser elegibles; concurrencia probada con varios clientes.

## E4 — El instante y la foto efímera

**Objetivo:** capturar y compartir la escena del encuentro sin conservar la foto. **Prioridad:** MVP.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E4-01 | Pedir permiso de cámara y mostrar frontal con opción trasera. |
| E4-02 | Ejecutar cuenta 3–2–1 y tomar la foto automáticamente. |
| E4-03 | Enviar la foto comprimida solo al participante del encuentro. |
| E4-04 | Mostrar la foto recibida por cinco segundos y ocultarla. |
| E4-05 | Borrar la foto al vencer, cerrar o reportar; resolver abandonos. |
| E4-06 | Evitar guardar fotos en galería, historial, base local o registros. |

- **E4-01 · Permiso y vista de cámara (F4).** Como usuario, quiero habilitar cámara y ver una previsualización antes de la captura automática. **Aceptación:** cámara frontal por defecto; opción de cambiar a trasera; permiso denegado produce explicación y una forma de continuar/cerrar.
- **E4-02 · Cuenta regresiva y captura.** Como usuario, quiero que la app tome la foto del instante después de 3–2–1. **Aceptación:** cuenta regresiva visible; captura automática; si la cámara falla, se informa y el encuentro puede terminar sin bloquear la app.
- **E4-03 · Envío temporal.** Como participante, quiero recibir la foto de la otra persona en el encuentro correcto. **Aceptación:** payload comprimido con límite de tamaño definido; se asocia solo al encuentro vigente; solo ambos participantes pueden leerlo; no se usa una colección pública.
- **E4-04 · Ver por cinco segundos.** Como usuario, quiero ver la foto recibida durante cinco segundos. **Aceptación:** temporizador inicia al mostrar la foto; al vencer, la imagen se oculta y su referencia se libera; no se permite guardarla desde la interfaz.
- **E4-05 · Eliminación y fallos.** Como usuario, quiero que las fotos temporales se eliminen aunque un participante cierre o reporte. **Aceptación:** eliminación explícita al expirar, cerrar o reportar; se define limpieza de datos abandonados compatible con servicios elegidos; probar cierre inesperado; no afirmar eliminación garantizada hasta verificar la persistencia remota.
- **E4-06 · Sin persistencia local.** Como usuario, quiero que la foto no quede en mi galería ni bitácora. **Aceptación:** archivos temporales se mantienen en memoria o ubicación temporal controlada y se borran; no se guardan en SQLite, preferencias ni logs; validar comportamiento en iOS y Android.

## E5 — Ciudad y país

**Objetivo:** mostrar contexto geográfico aproximado sin revelar ubicación exacta. **Prioridad:** MVP.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E5-01 | Explicar y solicitar permiso de ubicación cuando haga falta. |
| E5-02 | Obtener ciudad y país desde la ubicación del teléfono. |
| E5-03 | Reducir la ubicación a ciudad antes de enviarla. |
| E5-04 | Mostrar ciudad y país recibidos en el encuentro. |

- **E5-01 · Solicitar ubicación.** Como usuario, quiero entender por qué se solicita GPS y elegir si permitirlo. **Aceptación:** explicación previa; permiso solicitado solo al necesitar la función; denegación deja usar funciones que no dependen de ubicación.
- **E5-02 · Resolver ciudad y país (F5).** Como usuario, quiero que la app determine mi ciudad y país. **Aceptación:** obtiene ubicación y la convierte a etiqueta ciudad/país; maneja GPS o geocodificación fallidos; permite reintentar o usar ubicación aproximada disponible.
- **E5-03 · Reducir ubicación antes de enviar.** Como usuario, quiero que al servicio viaje solo información geográfica permitida. **Aceptación:** modo normal envía centro de ciudad o identificador geográfico permitido; no se registra ni envía latitud/longitud exacta; revisar payload de red durante la prueba.
- **E5-04 · Mostrar ubicación de la otra persona.** Como participante, quiero ver ciudad y país del encuentro. **Aceptación:** se muestra información recibida ya reducida; falta de datos se representa claramente; nunca se revela dirección ni coordenada exacta.

## E6 — Perfil invisible, intereses y ubicación precisa

**Objetivo:** configurar preferencias privadas y controlar la precisión compartida. **Prioridad:** intereses P1; modo preciso P2.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E6-01 | Permitir escoger y guardar hasta cinco intereses privados. |
| E6-02 | Priorizar afinidad y mostrar solo intereses compartidos. |
| E6-03 | Añadir preferencia entre ciudad y ubicación de 500 m. |
| E6-04 | Compartir mayor precisión solo si ambas personas aceptan. |
| E6-05 | Calcular y mostrar distancia usando solo datos permitidos. |

- **E6-01 · Elegir intereses (F9).** Como usuario, quiero seleccionar hasta cinco intereses de una lista. **Aceptación:** límite de cinco; selección editable y persistida; no hay perfil público ni lista visible para otras personas.
- **E6-02 · Afinidad y coincidencias.** Como usuario, quiero que intereses comunes puedan priorizar encuentros y revelarse después del choque. **Aceptación:** coincidencias se calculan/reciben solo para el encuentro; solo se muestran elementos comunes; sin intereses, el flujo sigue funcionando; algoritmo inicial simple y documentado.
- **E6-03 · Preferencia de precisión (F15).** Como usuario, quiero elegir «Tu ciudad» o «500 m». **Aceptación:** el modo por defecto es ciudad; elección explícita y reversible; interfaz explica qué se comparte; no cambia a preciso sin consentimiento.
- **E6-04 · Consentimiento doble para precisión.** Como usuario, quiero compartir ubicación más precisa solo cuando ambas partes estén de acuerdo. **Aceptación:** se usa la precisión fina únicamente si ambos la habilitaron; si una persona no acepta, se conserva la ubicación de ciudad; las coordenadas exactas no se exponen.
- **E6-05 · Distancia aproximada en encuentro (F15).** Como usuario, quiero ver la distancia junto a los ms. **Aceptación:** distancia se calcula a partir de datos permitidos; formato legible; no se muestra si no puede calcularse; no implica compartir coordenadas exactas.

## E7 — Salas con código

**Objetivo:** permitir encuentros limitados a un grupo, especialmente para la demostración. **Prioridad:** P1.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E7-01 | Crear una sala y generar un código de cuatro letras. |
| E7-02 | Ingresar un código y validar que la sala exista. |
| E7-03 | Restaurar la sala al reconectar y permitir salir. |
| E7-04 | Limitar lecturas y encuentros a miembros de la sala. |

- **E7-01 · Crear sala (F10).** Como anfitrión, quiero crear una sala con código de cuatro letras. **Aceptación:** código único activo; se muestra y puede copiarse; alcance de emparejamiento queda limitado a esa sala.
- **E7-02 · Entrar a sala.** Como participante, quiero introducir un código y unirme. **Aceptación:** validación de cuatro letras; código inválido/expirado tiene mensaje; confirmación de sala actual visible.
- **E7-03 · Permanecer en sala.** Como participante, quiero conservar la sala si me reconecto. **Aceptación:** tras reconexión se recupera la sala vigente si sigue activa; salir de sala es explícito; ninguna solicitud cruza a otra sala.
- **E7-04 · Sala y privacidad.** Como usuario, quiero que el código limite el encuentro sin exponer datos de otros grupos. **Aceptación:** reglas RTDB limitan lectura/escritura a miembros autorizados; probar acceso desde sesión no miembro.

## E8 — Conectar mutuamente

**Objetivo:** intercambiar una red social opcional solo por consentimiento recíproco. **Prioridad:** P1/P2 según alcance del curso.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E8-01 | Guardar o editar una red social opcional y privada. |
| E8-02 | Registrar que el usuario quiere conectar en ese encuentro. |
| E8-03 | Revelar las redes únicamente tras aceptación de ambos. |
| E8-04 | Limpiar la intención de conexión al terminar el encuentro. |

- **E8-01 · Configurar red opcional (F14).** Como usuario, quiero guardar una red social para compartirla si decido conectar. **Aceptación:** campo opcional editable; formato validado; se puede eliminar; no aparece públicamente ni en la bitácora.
- **E8-02 · Enviar intención de conectar.** Como participante, quiero tocar «Conectar» durante el encuentro. **Aceptación:** la intención queda vinculada solo al encuentro vigente; se puede cerrar sin aceptar; la otra persona no recibe información sobre una intención unilateral.
- **E8-03 · Revelar solo con doble aceptación.** Como participante, quiero recibir la red del otro únicamente si ambos aceptamos. **Aceptación:** las dos intenciones son necesarias; ambos reciben los datos permitidos; si solo uno acepta, ninguno ve la red ni una señal de rechazo.
- **E8-04 · Estado y expiración.** Como usuario, quiero que la opción de conectar no quede activa después del encuentro. **Aceptación:** cierre limpia estados temporales; no se presenta conexión mutua si no hubo doble aceptación.

## E9 — Reportar y bloquear

**Objetivo:** ofrecer una respuesta inmediata ante una interacción no deseada. **Prioridad:** P1.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E9-01 | Agregar acción de reportar, cerrar encuentro y ocultar foto. |
| E9-02 | Contar reportes distintos y bloquear una hora al llegar a tres. |
| E9-03 | Mantener reportante privado y proteger los datos del reporte. |
| E9-04 | Dejar la app en estado seguro después de reportar. |

- **E9-01 · Reportar encuentro (F11).** Como usuario, quiero reportar desde la vista del instante. **Aceptación:** acción visible y confirmable; detiene la interacción; destruye/oculta inmediatamente foto local; evita futuros encuentros entre las sesiones reportante y reportada.
- **E9-02 · Umbral de bloqueo temporal.** Como sistema, quiero bloquear una sesión tras tres reportes de personas distintas. **Aceptación:** reportes duplicados de una misma sesión no cuentan varias veces; al llegar a tres, bloqueo de una hora; la sesión bloqueada no puede emparejarse y recibe estado claro.
- **E9-03 · Privacidad de reportes.** Como usuario, quiero que el reporte no revele mi identidad a la otra persona. **Aceptación:** no se muestran reportante ni detalles privados; reglas impiden alterar reportes ajenos; datos mínimos y retención definidos.
- **E9-04 · Recuperación del flujo.** Como usuario, quiero volver a un estado seguro tras reportar. **Aceptación:** encuentro cerrado; búsqueda no se reanuda automáticamente; fotos y datos temporales quedan en proceso de eliminación; app sigue utilizable.

## E10 — Bitácora local

**Objetivo:** guardar el recuerdo textual del encuentro en el dispositivo, nunca sus fotos. **Prioridad:** MVP.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E10-01 | Guardar datos permitidos de cada choque en Isar. |
| E10-02 | Mostrar la bitácora local ordenada por fecha. |
| E10-03 | Calcular y mostrar el récord personal de tiempo. |
| E10-04 | Verificar que las fotos nunca se guarden en el historial. |
| E10-05 | Versionar Isar y probar sus migraciones. |

- **E10-01 · Registrar encuentro (F7).** Como usuario, quiero guardar cada choque en mi historial local. **Aceptación:** guardar hora, ciudad/país permitido, diferencia ms, distancia permitida e intereses compartidos; un choque incompleto no produce un registro falso.
- **E10-02 · Ver bitácora.** Como usuario, quiero revisar mis encuentros en orden cronológico. **Aceptación:** lista local, vacía y estados de carga/error; cada fila muestra datos permitidos; no requiere conexión después de cargar.
- **E10-03 · Récord personal.** Como usuario, quiero ver mi récord de diferencia temporal. **Aceptación:** se calcula de encuentros válidos; se actualiza al agregar uno mejor; comportamiento definido si se borra historial.
- **E10-04 · No guardar fotos.** Como usuario, quiero que la bitácora no conserve imágenes. **Aceptación:** esquema no tiene campo/ruta de imagen; borrar datos temporales al terminar; probar que reiniciar la app no restaura fotos.
- **E10-05 · Persistencia y migraciones.** Como equipo, queremos que la base local pueda evolucionar. **Aceptación:** esquema Isar versionado; cambios compatibles con datos existentes o migración probada; errores de base no bloquean el botón.

## E11 — Mapa de encuentros

**Objetivo:** explorar geográficamente los lugares aproximados asociados al historial. **Prioridad:** P2.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E11-01 | Mostrar el mapa OpenStreetMap con atribución y modo sin red. |
| E11-02 | Dibujar arcos y pines agrupados usando ubicaciones aproximadas. |
| E11-03 | Calcular ranking por ciudad desde el historial local. |
| E11-04 | Abrir el resumen de un encuentro desde el mapa. |

- **E11-01 · Mapa base (F12).** Como usuario, quiero ver un mapa mundial de mis encuentros. **Aceptación:** usa mosaicos OpenStreetMap y atribución visible; maneja carga sin red; no sube el historial personal para dibujarlo.
- **E11-02 · Arcos y pines.** Como usuario, quiero ver conexiones entre ubicaciones aproximadas y grupos por ciudad. **Aceptación:** arcos parten de la ubicación que el usuario tenía permitida y llegan a ciudad del encuentro; pines muestran conteo ×N; no representan coordenadas privadas.
- **E11-03 · Ranking por ciudad.** Como usuario, quiero identificar ciudades con más encuentros propios. **Aceptación:** ranking calculado desde bitácora local; coincide con sus registros; estado vacío cuando no hay encuentros.
- **E11-04 · Enlace con historial.** Como usuario, quiero abrir registros desde el mapa o el ranking. **Aceptación:** selección muestra resumen permitido y permite ir al historial; no revela datos ajenos.

## E12 — Estadísticas globales

**Objetivo:** mostrar actividad agregada de High Five sin exponer personas. **Prioridad:** P2.

| Historia | En simple: ¿qué hay que hacer? |
|---|---|
| E12-01 | Mostrar choques de 24 h y países participantes como agregados. |
| E12-02 | Asegurar que las cifras no identifiquen a personas. |
| E12-03 | Distinguir carga, falta de datos, error y desconexión. |

- **E12-01 · Resumen global (F13).** Como usuario, quiero ver choques de las últimas 24 horas y países participantes. **Aceptación:** cifras agregadas y actualizadas; se muestra cuándo se actualizaron; error o desconexión no presenta datos viejos como actuales.
- **E12-02 · Privacidad de agregados.** Como usuario, quiero que las estadísticas no permitan identificar sesiones. **Aceptación:** no mostrar IDs, ubicaciones precisas ni eventos individuales; solo conteos agregados con granularidad acordada.
- **E12-03 · Disponibilidad.** Como usuario, quiero que la pantalla explique si no hay datos o no hay conexión. **Aceptación:** estados vacío, cargando, error y sin conexión claramente diferenciados.





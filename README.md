# HH Bandas

Addon de **WoW Forever** para inscribirse y organizar bandas de 10, 20 y 40 jugadores dentro de la hermandad **HustlinHitmans**. Todo funciona por mensajes de hermandad: no necesita servidores ni páginas externas.

## Para todos los miembros (`/hhb` o clic izquierdo en el icono del minimapa)

- **Mi perfil:** la clase se detecta sola; eliges especialización principal y rol (Tanque, Healer o DPS) y, si quieres, una secundaria.
- **Bandas:** botones **Voy** / **No voy**. Quien responde "No voy" sale del listado.
- **Fecha y hora:** se muestran en la hora local de cada jugador.
- **Nivel mínimo:** cada banda puede exigir un nivel (por defecto 60).
- **Ver grupos:** se activa cuando el líder arma los grupos; muestra los grupos de 5 y la banca.
- **Actualizar:** trae bandas, inscripciones y grupos publicados mientras estabas desconectado.

## Para Lider, Mano derecha y Oficial (`/hhl` o clic derecho en el icono)

- Crear, editar y cancelar bandas (MC, Onyxia, BWL, ZG, AQ20, AQ40, Naxx, UBRS u otra), con tamaño, fecha, hora, cupos por rol y nivel mínimo.
- **Inscritos:** confirmar o dejar en banca con un clic. **Auto-armar** completa los cupos respetando tus marcas manuales.
- Las asignaciones se envían solas a los miembros cuando cambias algo.
- **Grupos:** reparte en grupos de 5 (un healer por grupo, tanques en el grupo 1).
- **Iniciar banda:** anuncia en /hermandad, invita a los confirmados conectados, avisa quién está desconectado y ordena los grupos a medida que van aceptando.
- **Registro de miembros:** todos los perfiles registrados; los desconectados aparecen en gris.

## Comandos

| Comando | Qué hace |
|---|---|
| `/hhb` | Abre la ventana de bandas |
| `/hhl` | Abre el panel del líder (solo rangos con permiso) |
| `/hhl parar` | Detiene el orden automático de grupos |
| `/hhb minimapa` | Muestra u oculta el icono del minimapa |
| `/hhb escala 0.8` | Cambia el tamaño de las ventanas |
| `/hhb reset` | Devuelve las ventanas a su posición inicial |
| `/hhb rango N` | Cambia el rango máximo con permisos (por defecto 2) |

## Permisos

Tienen permisos los rangos **Lider**, **Mano derecha** y **Oficial** (rangos 0, 1 y 2 de la hermandad). Los miembros ignoran las bandas y asignaciones enviadas por cualquier otro rango.

## Licencia

MIT. Ver el archivo `LICENSE`.

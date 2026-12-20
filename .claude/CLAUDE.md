# Listas Acestream (list1 / list2)

Este repo contiene dos listas M3U de canales Acestream, guardadas **sin extensión**
(`list1` y `list2`). Deben permanecer sin extensión siempre — no renombrar a `.m3u`.

## Diferencia entre list1 y list2

Son idénticas en contenido (mismos canales, mismo orden, mismos `id` de stream).
La única diferencia es el host del engine Acestream en la URL:

- `list1` → `http://127.0.0.1:6878/ace/getstream?id=...`
- `list2` → `http://192.168.68.110:6878/ace/getstream?id=...`

**Cualquier cambio (añadir, borrar, reordenar) debe aplicarse a ambas listas por
igual**, cambiando solo el host correspondiente en la URL.

## Formato de cada canal

Cada canal ocupa dos líneas:

```
#EXTINF:-1 tvg-logo="URL_LOGO" group-title="GRUPO" tvg-id="ID_EPG",NOMBRE VISIBLE
http://HOST:6878/ace/getstream?id=STREAM_ID
```

- `tvg-logo`: URL de la imagen del canal (puede quedar vacío `""` si no hay logo).
- `group-title`: categoría del canal dentro del reproductor (ver lista de grupos abajo).
- `tvg-id`: identificador usado para casar la programación (EPG) contra `spain1.xml`.
  Debe coincidir **exactamente** (mayúsculas, tildes, espacios) con un
  `<channel id="...">` de `spain1.xml`. Si el canal no existe en `spain1.xml`,
  se deja el `tvg-id` tal cual (sin EPG, no pasa nada).
- Nombre visible: va después de la coma en `#EXTINF`. Las resoluciones se escriben
  siempre como `1080p` / `720p` (con la "p"), nunca `1080` / `720` a secas.

## Convención de "alt"

Cuando hay varios enlaces distintos para el mismo canal/resolución (backups,
servidores alternativos, etc.), se numeran así:

- El primero **no lleva sufijo**: `DAZN Liga 1080p`
- El segundo: `DAZN Liga 1080p alt 2`
- El tercero: `DAZN Liga 1080p alt 3`
- Y así sucesivamente (`alt 4`, `alt 5`, ...)

Formato exacto: `<nombre base> alt <n>` (con espacios, "alt" en minúscula).

## Estructura del archivo (secciones)

Los canales están agrupados en bloques separados por un comentario de cabecera:

```
############################################################
# NOMBRE DE LA SECCIÓN
############################################################
```

Y dentro de una sección, si hay varios proveedores/subgrupos, un sub-comentario:

```
# --- NOMBRE DEL SUBGRUPO ---
```

Entre cada grupo de canales del mismo nombre base (mismo canal + sus alt) se deja
una línea en blanco para que sea fácil de leer de un vistazo.

Orden actual de secciones (de arriba a abajo) y su `group-title`:

1. **LALIGA - PRIMERA DIVISION** (`group-title="Liga"`) — subgrupos `DAZN`, `MOVISTAR PLUS+`, `SKY SPORTS` y `RFEF (FEDERACIÓN)`
2. **LALIGA HYPERMOTION - SEGUNDA DIVISION** (`group-title="LaLiga Hypermotion"`)
3. **UEFA CHAMPIONS LEAGUE** (`group-title="Champions"`)
4. **BALONCESTO** (`group-title="Baloncesto"`) — subgrupos `DAZN`, `MOVISTAR PLUS+`, `NBA`
5. **DAZN - CANALES GENERALES** (`group-title="DAZN"`) — subgrupos `CANALES DAZN 1-4`, `FORMULA 1`, `MOTOGP`
6. **MOVISTAR - #VAMOS** (`group-title="Movistar"`)
7. **DEPORTES** (`group-title="Deportes"`) — subgrupos `MOVISTAR PLUS+`, `OTROS` e `INTERNACIONAL`
8. **EUROSPORT** (`group-title="Eurosport"`)
9. **CANALES GENERALES** (`group-title="General"`) — TV generalista: Antena 3, La Sexta, La1, M+ 0, Movistar Plus+, Neox, Nova, MTV
10. **CINE Y SERIES** (`group-title="Cine y Series"`) — M+ Acción/Comedia/Terror/…, Calle 13, SYFY, AXN Movies, SkyShowtime, HBO Max Avances
11. **INFANTIL** (`group-title="Infantil"`) — Boing, Baby TV, Disney Junior (solo España)
12. **TRIBUNA (tribuna.lol)** (`group-title="Tribuna"`) — streams HLS `https://files.tribuna.lol/<id>/index.m3u8` (no Acestream, misma URL en list1 y list2). Se genera con `update-tribuna.ps1` (`-OnlyLive` para solo los activos, `-DryRun` para probar); no editar a mano, el script reemplaza toda la sección al final del fichero. Los logos salen de `Get-Logo` en el script (reutiliza los de los canales equivalentes). Solo emiten cerca de su evento, el resto da 404.

La lista se regeneró entera el 2026-12-12 desde `10.12. 2026 vlc.m3u`: se descartaron los
2 enlaces `AYUDANOS` (no son canales); los `*`/`**` del nombre original se convirtieron
en numeración `alt`; los canales `V4 ...` se fusionaron como `alt` de su canal equivalente;
se eliminaron los canales de otros países (Internacional - <País>, BeIN Turquía, Disney Jr TR/UK) por petición del usuario: la lista es solo España;
se quitaron los parámetros extra de las URLs (`hlc`, `transcode_*`...) dejando solo `?id=`
(los 4 enlaces `manifest.m3u8` conservan ese endpoint).

**Regla de coherencia de grupos:** `group-title` agrupa por temática real, no por dónde
pegó el usuario el enlace. En concreto:
- Canales de fútbol de la federación (Primera Federación, RFEF TV, y cualquier
  competición RFEF futura) van en `group-title="Liga"`, subgrupo `RFEF (FEDERACIÓN)`
  al final de la sección LaLiga — no en "General".
- Canales de deporte genérico/internacional sin competición propia (BeIN Sports,
  BT Sport, ESPN Argentina/Premium, Fox Sports, FSN, Esports3, Golplay, etc.) van
  en `group-title="Deportes"`, subgrupo `INTERNACIONAL` — no en "General".
- "General" se reserva para TV generalista real (autonómicas, cadenas nacionales
  no deportivas). Si llega un canal nuevo que no es deportivo ni de LaLiga/Champions/
  Baloncesto/etc., ahí es donde va. Si aparece una categoría nueva con varios
  canales que no encaja en ningún grupo existente, crear un `group-title` nuevo
  en vez de forzarlo dentro de "General".

> La sección **MUNDIAL 2026** (DAZN Mundial 1-4 + M+ Fanzone) existió pero se
> eliminó por completo a petición del usuario. Si en el futuro se vuelve a pedir
> añadir canales del Mundial, recrear la sección entre Eurosport y Canales
> Generales con `group-title="Mundial"`.

Al añadir un canal nuevo, colócalo en la sección/subgrupo que le corresponda por
temática, no por el orden en que el usuario lo pega en el chat.

## Reglas para actualizar las listas (instrucciones del usuario)

Cuando el usuario pida cambios en este chat:

- **"Actualiza los canales" / "saca los canales nuevos"** (sin pegar enlaces) →
  usar el código MyLinkPaste con `update-mylinkpaste.ps1` (ver sección
  "Fuente principal de canales" más abajo).

- **"Borra todos los de X y añade estos nuevos"** → eliminar TODOS los canales
  existentes de esa categoría/canal (en ambas listas) y añadir los nuevos en su
  lugar, renumerando el "alt" desde 1 para los que queden.
- **"Añade estos"** (sin pedir borrar nada) → añadir los nuevos enlaces dentro de
  la misma sección/subgrupo donde ya están los canales con ese nombre, continuando
  la numeración "alt" existente (si el último era `alt 3`, el nuevo es `alt 4`).
- Siempre aplicar el cambio a **list1 y list2** (mismo `id` de stream, solo cambia el host).
- Si el canal nuevo tiene un `tvg-id` que existe en `spain1.xml`, usar ese id exacto
  para que case la programación. Si no existe, usar un `tvg-id` razonable (nombre
  del canal + `.es` si es un canal español) aunque no tenga EPG todavía.
- Aplicar siempre la corrección de resolución (`1080p`/`720p`) y el formato de
  comentarios de sección si se añade una categoría nueva que aún no existe.
- Los enlaces que pega el usuario suelen traer emojis/decoraciones en el nombre
  (banderas, números en círculo, etc.) — **quitarlos siempre**, el nombre visible
  final debe seguir el estilo limpio del resto de la lista.
- Si al reemplazar un canal (ej. "borra todos los de X y añade estos") faltan
  variantes que antes existían (p.ej. no viene un 4K y antes sí lo había), esa
  variante simplemente desaparece — no preguntar, no inventar un enlace de relleno.
- Si un enlace que pega el usuario no trae la resolución indicada en el nombre,
  asumir siempre **1080p** — no preguntar.

## Fuente principal de canales: código MyLinkPaste (LinkNova)

**Para actualizar los canales Acestream, usar siempre esta fuente primero**: es una
lista mantenida (por TOKYOGHOULL) que se actualiza sola, así que el mismo código
siempre devuelve los enlaces vigentes.

- Código: `681fc74c1833d17ffd9a9c59` (es el que usa la app LinkNova, lector de
  códigos MyLinkPaste: https://github.com/LinkNovaApp/linknova-releases).
- Se ejecuta con `update-mylinkpaste.ps1`:
  - `.\update-mylinkpaste.ps1 -DryRun` → muestra qué enlaces faltan sin tocar nada.
  - `.\update-mylinkpaste.ps1` → los añade a `list1` y `list2`.
  - `.\update-mylinkpaste.ps1 -Code <otro>` → si el usuario pasa otro código.
- El script solo **añade** ids que aún no están, como `alt` del canal equivalente
  (copia logo, grupo y `tvg-id` del último enlace de ese canal y sigue la numeración).
  No borra nada. Si el usuario pide reemplazar ("borra los de X y pon los del código"),
  borrar primero a mano esos canales y luego ejecutar el script.
- Si un nombre del código no existe en la lista, el script avisa (`Canal nuevo…`) y no
  lo añade: colocarlo a mano en su sección según las reglas de este documento, y si
  es un nombre recurrente, añadir su equivalencia en la tabla `$names` del script.

Cómo funciona por dentro (por si el script deja de funcionar):

- El servidor por defecto de LinkNova sirve el código como JSON público, sin
  autenticación: `https://test.bytokyo.dpdns.org/{codigo}` (o `/?code={codigo}`).
  Se pide con `curl` (Python `urllib` recibe 403).
- Formato: array de `{name, url}`; las categorías llevan `"type": "category"` y
  `"ref": "<otro código>"` → se resuelven recursivamente (hoy son 10 listas, ~75 enlaces).
- Los `url` vienen como `acestream://<id>`. Los nombres traen `*` / `**` al final
  (servidor 1 / 2, se quitan y pasan a `alt`) y nombres distintos a los de la lista:
  `M+ LaLiga` → `M. Liga`, `M+ Liga de Campeones` → `CAMPEONES`, `DAZN 1` → `Dazn 1`,
  `DAZN LaLiga` → `DAZN Liga`, `DAZN Baloncesto` → `DAZN Baloncesto 1`,
  `Eurosport 1` → `Eurosport`, `M+ Deportes` → `Deportes 1`, `M+ Vamos` → `#VAMOS`,
  `Esport3` → `ESPORTS 3`, `Real Madrid TV` → `REAL MADRID TV`, `Teledeporte` → `TELEDEPORTE`.
- Las entradas "AYÚDANOS · TELEGRAM/TWITTER" y "Mantenida por…" no son Acestream: se ignoran.

## spain1.xml

Es la guía EPG (`url-tvg` en la cabecera `#EXTM3U`). Contiene `<channel id="...">`
y `<programme channel="...">` para la programación. Se usa solo como referencia
para validar/completar el `tvg-id` de los canales — no se edita como parte de este
flujo de trabajo salvo que el usuario lo pida explícitamente.

**No se guarda una copia local en el repo.** Cuando haga falta comprobar o buscar
un `tvg-id`, consultarlo directamente desde
`https://www.open-epg.com/files/spain1.xml` (con WebFetch o descargándolo a un
temporal). Es un fichero grande (~1.3 MB), así que conviene usar `grep`/búsqueda
puntual sobre él en vez de leerlo entero.

## Logos

Wikimedia cambió su política de miniaturas: las URLs `/thumb/.../<ancho>px-archivo.png`
**solo aceptan estos anchos**: 20, 40, 60, 120, 250, 330, 500, 960, 1280, 1920, 3840.
Cualquier otro ancho (1200px, 2048px, 2560px, "langes-1100px", etc.) da error 400 (ya corregidos a 1280px en las listas).
Si un logo de Wikimedia deja de cargar, lo primero a comprobar es el ancho del
nombre de archivo — cambiarlo a uno de la lista de arriba suele arreglarlo sin
necesidad de buscar una imagen nueva.

**Copia de seguridad local:** todos los logos usados en la lista (y unos cuantos
"de repuesto" para canales de Champions que aún no existen) están descargados en
la carpeta `logos/` en la raíz del repo, por si la web de origen desaparece o
cambia la URL. Nombre de archivo → uso:

| Archivo en `logos/` | Canal(es) que lo usan |
|---|---|
| `campeones-1.png` | CAMPEONES (Champions League 1) |
| `campeones-2.png` a `campeones-6.png` | CAMPEONES 2, 3, 4, 5, 6 |
| `campeones-7-unused.png` / `campeones-8-unused.png` / `campeones-9-unused.png` | CAMPEONES 7 / CAMPEONES 8 / CAMPEONES 9 (enlazados vía `raw.githubusercontent.com/yalerooo/tools/main/logos/campeones-N-unused.png`, no renombrar) |
| `campeones-10-unused.png` a `campeones-13-unused.png` | de repuesto, sin asignar — para cuando se añadan Campeones 10+ |
| `vamos.png` | #VAMOS, #VAMOS 2, #VAMOS 3 |
| `deportes-1.png` | Deportes (1) y TELEDEPORTE |
| `deportes-2.png` a `deportes-8.png` | Deportes 2 a Deportes 8 |
| `golf-1.png` / `golf-2.png` | Movistar + Golf / Golf 2 |
| `dazn-baloncesto.png` | DAZN Baloncesto 1/2/3 y todos los ACB Eventos + DAZN ACB 1 |
| `m-baloncesto.png` | M+ Baloncesto 1/2/3 |
| `espn.png` | ESPN Argentina, ESPN Premium, ESPN Lat Deport, NBA ESPN |
| `bt-sport.png` | BT Sport 1/2/3/4 UK |
| `bein-sports.png` | BeIN Sports 1/2/3/4 Turquía/Ñ |
| `fox-sports.png` | FOX SPORTS |
| `antena-3.png` | ANTENA 3 |
| `la-sexta.png` | LA SEXTA |
| `la1.svg` | LA1 (720p/1080p/4k) |
| `la2.png` | LA2 |
| `cuatro.jpg` | CUATRO |
| `discovery.png` | DISCOVERY CHANNEL |
| `canal-cocina.svg` | CANAL COCINA |
| `golplay.jpg` | GOLPLAY |
| `esports3.png` | ESPORTS 3 |
| `m-plus.png` | Movistar Plus+ |
| `dazn-1.png` a `dazn-4.png` | Dazn 1, 2, 3, 4 (logo propio por canal) |
| `dazn-f1.png` | DAZN F1 |
| `dazn-motogp.jpg` | Dazn MotoGP |
| `dazn-liga-1.png` a `dazn-liga-4.png` | DAZN Liga 1, 2, 3, 4 |
| `dazn-liga-5.png` | DAZN Liga 5 (logo genérico DAZN LaLiga, sin logo propio asignado) |
| `m-liga-1.png` a `m-liga-5.png` | M. Liga 1, 2, 3, 4, 5 (M. Liga Bar reutiliza el logo de M. Liga 1) |
| `hypermotion.png` | HYPERMOTION, HYPERMOTION 2, HYPERMOTION 3 |
| `motors-tv.png` | MOTORS TV |
| `eurosport.png` | Eurosport 1080p/720p, Eurosport 2 1080p/720p |
| `primera-federacion.png` | 1ª FEDERACIÓN |
| `rfef-tv.png` | RFEF TV |
| `aragon-tv.png` | ARAGÓN TV |
| `aragon-deporte.jpg` | Aragón Deporte |
| `disney-laliga-1.jpg` | Disney + LaLiga 1 +ESPN |
| `nba-league-pass.png` | NBA League Pass |
| `sky-sport-tennis.jpg` | SKY SPORT TENNIS |
| `rally-tv.jpg` | RALLY TV |
| `real-madrid-tv.jpg` | REAL MADRID TV |
| `telecinco.png` | TELECINCO |
| `sport-tv3.png` | SPORT TV3 |
| `neox.png` / `nova.png` / `mtv.png` | NEOX, NOVA, MTV |
| `m-plus-0.png` | M+ 0 |
| `m-accion.png`, `m-comedia.png`, `m-originales.png`, `m-documentales.png`, `m-drama.png`, `m-hits.png`, `m-indie.png` | M+ Accion, Comedia, Originales, Documentales, Drama, Hits, Indie |
| `calle-13.png`, `axn-movies.png`, `skyshowtime.png`, `hbo-max.png`, `syfy.png` | Calle 13, AXN Movies, SkyShowtime 1, HBO Max Avances, SYFY |
| `boing.png`, `baby-tv.png`, `disney-junior.png` | BOING, BABY TV, Disney Junior  |
| `sky-sport-golf.png` | Sky Sport Golf |

**Sin logo todavía** (`tvg-logo=""`): SKY Sports LaLiga, M+ Terror, M+ Western, M+ Romance, M+ Cine Español (no hay logo en Wikimedia),
y los canales Sky Sport Golf/MotoGP (solo tienen el que viene en el M3U). Los demás canales se resolvieron.
FOX SPORTS 2 reutiliza el logo de FOX SPORTS (el suyo no cargaba).

Si el usuario pasa un logo nuevo para un canal: 1) comprobar que la URL carga
(`curl -o /dev/null -w "%{http_code}"`, cuidado con falsos 429 de Wikimedia por
pedir demasiado rápido — reintentar con una pausa), 2) actualizar `tvg-logo` en
`list1` y `list2`, 3) descargar la imagen a `logos/` con nombre descriptivo,
4) actualizar esta tabla.

## Correcciones ya aplicadas (histórico, por si se repite el patrón)

Estos `tvg-id` estaban mal escritos respecto a `spain1.xml` y se corrigieron:

| Antes | Ahora |
|---|---|
| `DAZN1.es` / `DAZN2.es` / `DAZN3.es` / `DAZN4.es` | `DAZN 1.es` / `DAZN 2.es` / `DAZN 3.es` / `DAZN 4.es` |
| `M+ LALIGA TV.es` (y variantes 2/3/4) | `M+ LALIGA.es` (y variantes 2/3/4, sin "TV") |
| `M+ Vamos 2.e` | `M+ Vamos 2.es` (le faltaba la "s") |
| `Movistar Golf.es` | `M+ Golf.es` |
| `Movistar Plus+.es` | `Movistar Plus.es` (sin el "+") |
| `laSexta.es` | `La Sexta.es` |
| `1ª FEDERACIÓN 1080` | `Primera Federación.es` |
| `GOL PLAY.es` | `GOL.es` |
| `Movistar Deportes 1.es` (usado para Teledeporte) | `Teledeporte.es` |
| `ARAGÓN TV` | `Aragón TV.es` |
| `Discovery Channel.es` | `Discovery.es` |
| `La 1.es` | `LA 1.es` |
| `Eurosport 1.es` (usado para Eurosport 2) | `Eurosport 2.es` |

Algunos `tvg-id` (BeIN Sports, BT Sport, Canal Cocina, DAZN Mundial, Eleven Dazn,
ESPN Argentina/Premium/Lat, Fox Sports, FSN, M+ Fanzone, M+ Deportes 8, Motors TV,
Motorvisión, Aragón Deporte) **no existen en `spain1.xml`** — se dejaron tal cual
porque no hay mejor alternativa conocida; simplemente no tendrán programación de EPG.

**Aragón Deporte** es un canal distinto de "Aragón TV" (canal autonómico general) —
es el canal de deportes de la misma cadena. Se colocó en `group-title="Deportes"`,
subgrupo `OTROS`, junto a Motors TV/Motorvisión/Golf/Tennis Channel (deporte
regional/genérico sin competición propia), no en "General" junto a Aragón TV.

# Cinderblocks

**El juego que estoy haciendo con mi hija.**

![La isla de Cinderblocks](app/tienda/grafico-1024x500.png)

Cinderblocks nació de mirar juntos los juegos que más le gustan de su teléfono y preguntarnos cómo sería uno que reuniera lo mejor de todos, hecho a su manera: crear un personaje con su propio estilo, tener una casa y decorarla, construir lo que se le ocurra y recorrer una isla llena de color sin que nadie la apure.

Es un proyecto de **vibecoding**: contamos con nuestras palabras lo que imaginamos, una inteligencia artificial nos ayuda a convertirlo en código, lo probamos en la tele de la casa y volvemos a empezar. Ella manda en lo divertido; yo me encargo de que funcione.

Como papá, tenía claras tres cosas: sin anuncios, sin compras y sin chat con desconocidos. Lo demás lo decidimos jugando.

Lo comparto con licencia abierta por si a otra familia le sirve para inventar el suyo. Ha sido nuestra manera de pasar tiempo juntos y de descubrir que los juegos no solo se juegan: también se hacen.

![Crear el personaje, la casa, la selva, Tizón en la plaza, Mandrok y un paseo con Alba](docs/juego.jpg)

## Qué se puede hacer

**Tu personaje y tu casa**
- Crear un personaje de estilo anime, chica o chico: 16 peinados, faldas y pantalones, barbas, sombreros, gafas y hasta alas.
- Construir con 39 bloques y decorar con 50 muebles que se usan: sentarse, acostarse, abrir puertas, encender luces. También hay casas ya hechas para empezar.
- Conocer a siete vecinos, ayudarlos con sus misiones y devolverle el color al arcoíris del pueblo con 32 estrellas.

**La aventura**
- Seis mundos unidos por portales, sin pantallas de carga: Arrecife Burbuja, Volcán Brasa, Selva Gigante, Cielo de Luna, Cumbre Cristal y la Cueva de la Bruja.
- Dieciocho retos de saltos, en fácil, medio o difícil. Cada vez salen distintos y, si uno cuesta mucho, se va haciendo más fácil.
- Diez gatitos que se hacen amigos y prestan su poder: correr más, saltar en el aire, caer como una pluma…
- Siete jefes, cada uno con sus trucos y su barra de salud: Tizón el dragón, Tragamar, Alba el fénix, Mandrok, Sisi, Ventisca y Malva la bruja. No se puede perder: se respira y se sigue.
- Al ganarle a un jefe se vuelve amigo y se puede pasear montado en él, por el cielo, por el mar o a zancadas.
- Una historia completa, con espada, escudo, una princesa, dos finales y un pueblo que salvar.

**Con la familia**
- Jugar juntos hasta seis, en la misma red de casa y con aparatos distintos. Sin internet, sin cuentas y sin chat.
- Monedas que solo se ganan jugando, para comprar ropa y accesorios en las tiendas de Don Caracol. Nunca con dinero de verdad.
- Se maneja con el control de la tele, mando de juego, teclado y ratón, o los dedos.

Los monstruos son grandes e imponentes y alguno asusta un poco, pero no hay sangre.

## Dónde se juega

| Aparato | Estado |
|---|---|
| Android TV | Jugado en dos teles con versiones anteriores; la 0.10 está instalada y por estrenar |
| Teléfono Android | Instalado en dos modelos, uno de ellos sencillo |
| Windows | Se prueba entero, con partidas que se juegan solas |
| Linux, Mac, iPhone y iPad | Preparado, pero todavía sin compilar ni probar |

Aún no está en las tiendas ni hay descargas: por ahora se compila desde aquí.

## Compilarlo

Hace falta Flutter 3.50 o posterior.

    cd app
    flutter run -d windows --release
    flutter build apk --release

Los controles y el resto de instrucciones están en [`app/README.md`](app/README.md).

## Cómo está organizado

| Carpeta | Qué hay |
|---|---|
| `app/` | El juego, en Flutter. Cómo está hecho: [`ARCHITECTURE.md`](app/ARCHITECTURE.md). Estado y pruebas: [`PROGRESO.md`](app/PROGRESO.md) |
| `tools/` | Los modelos, hechos con código en Blender 5.1, y el generador de la isla y las casas |
| `src/`, `public/`, `dev/` | La primera versión, para el navegador |

### La versión web
Fue el punto de partida: tiene la isla, el creador, la casa y las misiones del pueblo, pero no la aventura ni el juego en red. Ya no recibe novedades.
Para abrirla, doble clic en `Jugar.bat` (requiere Node.js) o `npm install` y `npm run dev`.

## Versiones

| Etiqueta | Qué trajo |
|---|---|
| `v0.10` | Un jefe en cada mundo, monturas, selva nueva, y rasgos de chica o de chico |
| `v0.8` | La aventura de los mundos, la historia completa, las tiendas y jugar juntos |
| `v0.2` | Personajes anime, faldas y el nombre Cinderblocks |
| `v0.1` | La isla, la casa y las primeras misiones |

## Licencia
MIT (`LICENSE`). La fuente Fredoka lleva la suya, SIL Open Font License (`app/assets/fonts/OFL.txt`).

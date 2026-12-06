# Auditoría de diseño — Pucallpa Market

Fecha: 13 de noviembre de 2026. Revisión sin cambios de interfaz.

Actualización de contexto: después de esta auditoría se recuperaron el historial y los prototipos originales. Consultar `DISENO_CONTEXTO.md`. El rojo intenso, los módulos promocionales y el lenguaje 3D forman parte de la dirección solicitada por el usuario. Las recomendaciones de reducirlos o reorganizar el inicio son propuestas pendientes, no decisiones aprobadas; deben contrastarse con el prototipo que se pidió trasladar fielmente a Flutter.

## Alcance y evidencia

Se revisaron los componentes y las pantallas de bienvenida, acceso, inicio, catálogo, producto, carrito y confirmación de pedido. Se volvieron a ejecutar las cinco pruebas de `test/widget_test.dart`: todas pasaron y regeneraron las capturas de bienvenida, registro, acceso, inicio y confirmación en `build/previews/`.

El control del navegador integrado falló por tiempo de espera. La evaluación visual se apoya en los renders de las pruebas y se complementa con lectura del código; no es una inspección interactiva completa de la sesión abierta. El inicio se capturó a 390 × 1100 píxeles lógicos; bienvenida y acceso a 360 × 780. Las capturas se exportan con factor 1,5. El botón Google de la captura de pruebas no representa la web: el código lo muestra únicamente en Android.

## Diagnóstico

La marca tiene una base reconocible: Lufga, bolsa con la P, ilustraciones de productos y una paleta cálida. Bienvenida y acceso presentan una jerarquía más limpia que el inicio. El problema principal es la competencia visual entre promociones, navegación y compra. Conviene conservar la identidad y reducir densidad, repetición y protagonismo del fondo rojo.

## Hallazgos, por prioridad

### 1. Alta — El catálogo aparece demasiado tarde

Antes de los productos aparecen cabecera, saludo, buscador, hero, categorías, membresía, otro grupo de categorías, banner y controles. En el render de 1100 px de alto, la primera fila de productos empieza cerca de los 760 px, una posición especialmente baja para teléfonos más cortos. Código: `home_screen.dart:937–977`.

Recomendación: cabecera compacta, buscador, categorías y productos. Conservar una campaña breve; mover membresía y promociones secundarias después de la primera fila de productos. Objetivo: mostrar al menos el comienzo de productos en una pantalla de 390 × 844.

### 2. Alta — Texto y fotografía se superponen en el banner

El render de “Menú del día” muestra el precio de miembro sobre la fotografía. El texto ocupa el 63 % del ancho y la imagen el 55 % desde la derecha: sus zonas se solapan. Además, la etiqueta NUEVO está tanto en el arte como superpuesta por la interfaz. Código: `home_screen.dart:563–670`.

Recomendación: reservar áreas independientes para texto e imagen, usar arte sin texto incrustado y presentar una sola etiqueta promocional. El precio aplicable debe ser inequívoco; “Precio miembro” necesita indicar que es referencial mientras la membresía no esté disponible.

### 3. Alta — Las tarjetas sacrifican legibilidad

Desde 350 px de ancho se usan tres columnas. A 390 px cada tarjeta ronda 121 px de ancho, con nombre a 12, descripción a 11 y estado a 10. El precio puede reducirse con FittedBox. Hay alturas fijas para nombres y descripciones. Código: `home_screen.dart:805–918, 977`.

Recomendación: dos columnas en móvil, nombre a 14–16, metadatos a 12–14 y precio estable a 18–20. Priorizar imagen, nombre, presentación, precio y acción. Revisar nombres largos y texto ampliado antes de fijar alturas.

### 4. Alta — El rojo pierde su función de énfasis

Fondo, cabecera, campaña, disponibilidad, precios y botones comparten rojo intenso. Hay pocos niveles de importancia. El contraste calculado de blanco sobre #FF003D es aproximadamente 3,95:1; sobre #D90034, 5,25:1. Son cálculos de los colores planos definidos, no mediciones de cada fondo con gradiente.

Recomendación: superficies marfil/blancas para el contenido, rojo para marca y acciones, y el rojo más oscuro para texto pequeño o botones con texto blanco. Eliminar la franja roja de “DISPONIBLE” en todas las tarjetas y reservar una señal visible para excepciones como agotado o cerrado.

### 5. Media — Navegación por categorías duplicada y ambigua

Hay una fila Comida/Mercado/Ferretería/Tiendas/Más y otra Comida/Bodega/Frescos/Hogar/Ferretería. La segunda mezcla cambio de banner con navegación a catálogo; Tiendas y Más abren el mismo destino Todos. Código: `home_screen.dart:479–520, 673–718`.

Recomendación: una taxonomía y una fila principal. Los filtros deben mostrar selección y cambiar resultados; la navegación a una sección debe tener un comportamiento consistente con su nombre.

### 6. Media — Componentes inconsistentes entre pantallas

Las tarjetas del inicio usan radio 9, textos menores y tres columnas; las del catálogo, radio 16, textos mayores y dos columnas. El botón general es de 48 px de alto, radio 24 y texto 13; el de acceso, 54 px, radio 15 y texto 15. Código: `market_app.dart:453`, `market_design.dart:180`, `market_auth.dart:306`.

Recomendación: unificar tarjeta, botón, estados, radios y escala de espaciado. Diferenciar variantes por su función, manteniendo el mismo lenguaje visual.

### 7. Media — Controles pequeños y estados deshabilitados débiles

El área explícita del botón de agregar del inicio mide 34 × 38; varios indicadores de carrusel miden 27 × 30/32. El botón de agregar conserva el mismo dibujo rojo aunque se desactive. Código: `home_screen.dart:404–415, 758–765, 897–913`.

Recomendación: ampliar las áreas de toque a 48 × 48 como objetivo interno y dar a agotado, cerrado y deshabilitado un tratamiento visible consistente. Se pueden conservar iconos pequeños dentro de áreas mayores.

### 8. Media — Acceso y compra necesitan menos contenido previo a la acción

En el render de registro el botón principal queda fuera de la vista inicial. Bienvenida exige tres pasos y no ofrece acceso directo a Iniciar sesión. Carrito y revisión del pedido incorporan campañas de altura fija antes de sus datos. Código: `market_welcome.dart:264`, `market_auth.dart:389–609`, `market_app.dart:864, 1130`, `market_design.dart:277`.

Recomendación: compactar la cabecera del registro; ofrecer Iniciar sesión desde bienvenida; reducir los heroes decorativos en carrito y revisión, dando prioridad a productos, entregas, total y confirmación. Mantener los requisitos actuales de autenticación.

### 9. Media — Adaptación web limitada y escalado pendiente de verificar

El mercado está limitado a 430 px, acceso a 460 y bienvenida a 520. En escritorio se conserva una columna de móvil; esto puede ser correcto para una vista previa de la app, pero no aprovecha una web de compra. Hay bloques con alturas fijas y texto que se reduce para caber. Código: `market_app.dart:1701`, `market_auth.dart:55`, `market_welcome.dart:125`.

Recomendación: definir si la web es una vista previa móvil o un canal comercial. Para la app, priorizar 320, 360, 390 y 430 px y verificar teclado, nombres largos y texto ampliado. Para una web comercial, diseñar una composición específica de escritorio. No se constató un fallo de desbordamiento con texto ampliado; es una comprobación pendiente.

## Elementos que conviene conservar

- Identidad de marca, familia Lufga y tono cercano.
- Bienvenida con una idea por pantalla y una acción principal clara.
- Etiquetas persistentes en los campos de acceso, validación y estados de carga.
- Navegación inferior con iconos y nombres.
- Controles de pausa y respeto por la preferencia de reducir animaciones.
- Agrupación del pedido por comercio y explicación de entregas independientes.

## Orden de trabajo recomendado

1. Reorganizar inicio y resolver la superposición del banner.
2. Unificar tarjetas a dos columnas, tipografía y estados de disponibilidad.
3. Ajustar superficies, contraste, botones y áreas de toque.
4. Simplificar categorías, registro, carrito y revisión del pedido.
5. Validar los flujos completos en tamaños móviles y decidir el alcance de escritorio.

No se modificó el diseño ni se realizaron pedidos o cambios en cuentas. Esta auditoría es heurística: las recomendaciones de facilidad de uso deben contrastarse después con personas que compren en la app.

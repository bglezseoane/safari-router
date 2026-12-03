# Safari Router

App de macOS que hace de navegador por defecto y abre cada enlace en el perfil
de Safari que le corresponde según unas reglas. Lo que no casa con ninguna
regla va a un perfil de reserva, y el modo privado es un destino más.

No tiene ventana ni icono en el Dock: solo reacciona a los enlaces que se
pulsan en otras apps. Los enlaces pulsados dentro de Safari no pasan por ella.

## Reglas

Se leen de `~/.config/safari-router/rules.json` en cada enlace, así que los
cambios se aplican sin reiniciar nada.

```json
{
  "fallback": "Personal",
  "pickerModifier": "option",
  "rules": [
    { "match": "*.acme.com", "target": "Work" },
    { "match": "github.com/acme-*/*", "target": "School" },
    { "match": "*.bancoejemplo.es", "target": "private" }
  ]
}
```

- `fallback`: perfil para lo que no casa con ninguna regla.
- `rules`: se evalúan en orden y gana la primera que casa.
- `target`: nombre de un perfil tal como aparece en Safari, o `private`.
- `pickerModifier`: tecla del selector (`option`, `shift`, `control`,
  `command` o `function`). Por defecto, `option`.

Cómo casa `match`:

- No distingue mayúsculas y debe casar la cadena entera.
- `*` vale por cualquier secuencia de caracteres, `/` incluida.
- Sin `/`, se compara con el dominio: `github.com` casa cualquier ruta de
  `github.com`, pero no `gist.github.com`.
- Con `/`, se compara con dominio y ruta, sin esquema, puerto, parámetros ni
  ancla: `github.com/foo` no casa `github.com/foo/bar`; para eso,
  `github.com/foo/*`.
- Un patrón que empieza por `*.` casa también el dominio desnudo:
  `*.acme.com` casa `acme.com`.

## Selector

Con la tecla de `pickerModifier` pulsada al hacer clic en un enlace aparece
junto al cursor una lista con los perfiles y «Privado». Se elige con el número,
con las flechas e Intro o con un clic; Esc o un clic fuera lo cancelan.

## Si algo falla

El enlace nunca se pierde: se abre en Safari tal cual y una notificación dice
por qué (perfil inexistente, reglas inválidas, permisos). Cada decisión queda
anotada en `~/Library/Logs/SafariRouter.log`.

## Instalación

Solo necesita las Command Line Tools de Xcode.

```bash
scripts/build_app.sh --install
```

Después, abrir Safari Router desde Aplicaciones. Su ventana muestra el estado y
ofrece los tres pasos de configuración:

1. Ponerla como navegador por defecto.
2. Darle acceso de Accesibilidad. Además, con el primer enlace macOS pedirá
   permiso para que controle Safari y System Events.
3. Crear el archivo de reglas de ejemplo.

Abrir la app de nuevo vuelve a mostrar esa ventana, que también permite
cerrarla del todo.

La firma es ad hoc y cambia en cada compilación, así que tras reinstalar hay
que quitar Safari Router de Accesibilidad y volver a añadirla.

## Cómo funciona

Safari no ofrece ninguna API para los perfiles. La app pulsa por
Accesibilidad los elementos del menú Archivo que abren una ventana de cada
perfil o una privada, y carga la URL por AppleScript. Si ya hay una ventana del
perfil, abre una pestaña en ella: Safari antepone el nombre del perfil al
título de sus ventanas, y las que no llevan ninguno son privadas.

Los elementos del menú se localizan por posición y no por nombre, por lo que
funciona con el sistema en cualquier idioma. Los nombres de los perfiles se
obtienen quitando a los títulos del menú la parte que comparten; si todos los
perfiles empezasen o acabasen por la misma palabra, esa palabra se perdería.

## Desarrollo

```bash
scripts/test.sh                  # tests unitarios
swift scripts/make_icon.swift    # regenera Resources/AppIcon.icns
swift run SafariRouter --profiles
swift run SafariRouter --open https://example.com Personal
```

Los tests se lanzan con `scripts/test.sh` porque `swift test` a secas los
compila pero no los ejecuta sin Xcode.

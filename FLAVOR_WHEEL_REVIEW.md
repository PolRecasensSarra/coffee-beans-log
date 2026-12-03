# Revisión de `flavor_wheel.dart` frente a la rueda oficial SCA/WCR (2016)

Este documento revisa en qué categoría está cada descriptor de [lib/domain/flavor_wheel.dart](lib/domain/flavor_wheel.dart). Al principio era solo una propuesta; los cambios ya están aplicados (ver *Estado*).

## Estado (3 de diciembre de 2026)

Aplicado. `Bergamot` se movió a Fruity y de la sección 4 se añadieron los descriptores concretos que se usan para describir cafés:

- **Fruity**: Coconut, Pomegranate
- **Sweet**: Caramelized
- **Spices**: Pungent
- **Roasted**: Grain, Brown roast
- **Sour / Fermented**: Sour, Citric acid, Malic acid, Alcohol
- **Green / Vegetative**: Peapod, Beany, Under-ripe, Hay-like

No se añaden:
- Los nombres de familia, porque repiten la categoría (Floral, Nutty, Dried fruit, Other fruit, Brown spice, Vegetative, Herb-like, Overall sweet, Sweet aromatics, Sour aromatics).
- Las variantes de descriptores que ya existen (Peanuts → `Peanut`, Pepper → `Black pepper`, Vanillin → `Vanilla`).
- Los defectos (Acrid, Ashy, Butyric acid, Isovaleric acid, Raw, Dark green y toda la rama Other / Chemical y Papery / Musty).

## 1. Referencia: rueda oficial en 3 anillos

La rueda SCA/WCR de 2016 se basa en el WCR Sensory Lexicon. Tiene 3 anillos: categorías (anillo 1), familias (anillo 2) y descriptores (anillo 3). Las 9 categorías de la app coinciden con el anillo 1.

Resumen por categoría (anillo 2 → anillo 3, solo los descriptores más relevantes):

- **Fruity**
  - Berry: Blackberry, Raspberry, Blackcurrant, Blueberry, Strawberry
  - Dried fruit: Raisin, Prune, Coconut, Pomegranate
  - Other fruit: Cherry, Coconut, Grape, Pineapple
  - Citrus fruit: Grapefruit, Orange, Lemon, Lime
  - Fruit: Apple, Peach, Pear
- **Floral**
  - Floral: Jasmine, Rose, Chamomile
  - Black Tea
- **Sweet**
  - Brown sugar: Molasses, Maple syrup, Caramelized, Honey
  - Vanilla / Vanillin
  - Overall sweet, Sweet aromatics
- **Nutty / Cocoa**
  - Nutty: Peanuts, Hazelnut, Almond
  - Cocoa: Chocolate, Dark chocolate
- **Spices**
  - Pungent, Pepper (Pepper, Black pepper)
  - Brown spice: Anise, Nutmeg, Cinnamon, Clove
- **Roasted**
  - Grain, Malt
  - Burnt: Acrid, Ashy, Smoky, Brown roast
  - Tobacco
- **Sour / Fermented**
  - Sour, Sour aromatics
  - Alcohol / Fermented: Winey, Whiskey
  - Acids: Citric acid, Malic acid, Butyric acid, Isovaleric acid, Acetic acid
- **Green / Vegetative**
  - Raw, Under-ripe, Peapod, Dark green, Vegetative, Hay-like, Herb-like, Beany
- **Other**
  - Papery / Musty: Cardboard, Papery, Woody, Earthy, Musty / Dusty, Moldy / Damp
  - Chemical: Medicinal, Petroleum, Skunky, Rubber, Phenolic
  - Animalic, Meaty brothy

Fuentes: sca.coffee, drinktrade y mentalfloss confirman la estructura de 3 anillos y que *Other fruit* incluye cherry, coconut, grape y pineapple. No reproducen la jerarquía completa en texto. El resto proviene de la rueda oficial tal como se conoce, por lo que conviene verificarlo contra la versión PDF de la SCA antes de aplicarlo.

## 2. Descriptores mal ubicados (cambio recomendado)

| Descriptor | Hoy | Propuesta | Motivo |
|---|---|---|---|
| `Bergamot` | Floral | **Fruity** | Es un cítrico. Su familia en la rueda es la cítrica (Citrus fruit). No aparece en la rueda como descriptor propio. |
| `Earl grey` | Floral | **Floral** (se mantiene) | La base es té negro, y *Black Tea* está en Floral en la rueda oficial. Añadir nota: “té negro aromatizado con bergamota”. |
| `Praline` | Nutty / Cocoa | **Nutty / Cocoa** (se mantiene, dudoso) | Es un dulce de azúcar con fruto seco. Está en la frontera con Sweet. Se mantiene porque domina el fruto seco. |
| `Nougat` | Nutty / Cocoa | **Nutty / Cocoa** (se mantiene, dudoso) | Mismo caso que Praline. |
| `Mint` | Green / Vegetative | **Green / Vegetative** (se mantiene) | La rueda no lo incluye. Encaja en *Herb-like* (Green / Vegetative). |
| `Green tea` | Green / Vegetative | **Green / Vegetative** (se mantiene) | La rueda no lo incluye; solo aparece *Black Tea* (Floral). Se mantiene por su perfil vegetal. Asimetría señalada. |
| `Mineral` | Other | **Other** (se mantiene) | No está en la rueda. |
| `Leather` | Other | **Other** (se mantiene) | Equivale a *Animalic* en la rueda. |
| `Cedar` | Other | **Other** (se mantiene) | Equivale a *Woody* en la rueda. |

## 3. Correctos aunque no estén en la rueda (no se tocan)

Apricot, Plum, Mango, Passion fruit, Tropical fruit, Red fruits, Blackcurrant, Dried fig, Date, Orange blossom, Lavender, Hibiscus, Panela, Toffee, Butterscotch, Candy, Milk chocolate, Walnut, Cardamom, Ginger, Toasted, Biscuit, Bread, Rum, Kombucha, Yogurt, Grassy.

## 4. Descriptores oficiales que faltan (propuesta para añadir)

- **Fruity**: Coconut, Pomegranate, Dried fruit, Other fruit
- **Floral**: Floral
- **Sweet**: Vanillin, Overall sweet, Sweet aromatics, Caramelized
- **Nutty / Cocoa**: Nutty, Peanuts (la app ya tiene `Peanut`), Cocoa (ya existe)
- **Spices**: Brown spice, Pungent, Pepper (la app tiene `Black pepper`)
- **Roasted**: Grain, Brown roast, Acrid, Ashy
- **Sour / Fermented**: Sour, Sour aromatics, Citric acid, Malic acid, Butyric acid, Isovaleric acid, Alcohol
- **Green / Vegetative**: Raw, Beany, Under-ripe, Peapod, Dark green, Vegetative, Hay-like, Herb-like
- **Other**: Stale, Cardboard, Moldy / Damp, Musty / Dusty, Animalic, Meaty brothy, Phenolic, Bitter, Medicinal, Petroleum, Skunky, Rubber, Chemical

Los defectos (Other / Chemical, Papery / Musty) son opcionales. La app registra notas de cata de cafés, no defectos, así que se dejan a criterio del usuario.

## 5. Nota de semántica

En la rueda, *Woody* y *Earthy* cuelgan de *Papery / Musty*, una rama con connotación de defecto. En la app aparecen dentro de “Other” como notas neutras. Es aceptable, pero conviene saberlo.

## 6. Impacto técnico de aplicar los cambios

- `categoryOfTag()` ([flavor_wheel.dart:132](lib/domain/flavor_wheel.dart)) asigna cada etiqueta a su categoría. Al mover `Bergamot`, las etiquetas ya guardadas cambian de color y de filtro automáticamente, sin migración.
- El filtro SQL ([filter_query.dart:108](lib/data/db/filter_query.dart)) se recalcula desde `descriptors`, así que también se actualiza solo.
- Los tests de [repository_test.dart:119](test/repository_test.dart) usan `nuttyCocoa` y `sweet`. No se ven afectados por mover `Bergamot`.
- Los widgets que muestran categorías ([widgets.dart:400](lib/features/common/widgets.dart), [form_widgets.dart:68](lib/features/edit/form_widgets.dart), [filter_sheet.dart:215](lib/features/library/filter_sheet.dart)) leen el enum, así que no requieren cambios.

## 7. Diff propuesto para `flavor_wheel.dart`

Solo la mudanza de `Bergamot` (los descriptores que faltan de la sección 4 se añadirían en un paso aparte, si se aprueba):

```diff
   fruity('Fruity', Color(0xFFD9534F), [
     ...
     'Passion fruit',
     'Tropical fruit',
+    'Bergamot',
     'Raisin',
     ...
   ]),
   floral('Floral', Color(0xFFC77DBA), [
     'Jasmine',
     'Rose',
     'Chamomile',
-    'Bergamot',
     'Orange blossom',
     ...
   ]),
```

## Verificación

- Cada descriptor de `flavor_wheel.dart` (95 en total) aparece clasificado en la sección 2 (cambio o nota), la 3 (correcto sin cambio) o como coincidencia oficial de la sección 1.
- No hay código que ejecutar en este paso. Si se aprueba aplicar los cambios, hay que ejecutar `flutter test`.

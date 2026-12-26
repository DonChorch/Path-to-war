---
paths: ["scripts/sim/**", "resources/items/**", "resources/weapons/**"]
---
- La simulación no conoce nodos, entrada, tiempo real ni pantalla. Solo `tick(dt)` y su propio `rng`.
- Todo número de balance sale de `Rules` o de un `.tres`; al cambiarlo se actualiza `docs/RULEBOOK.md`.
- Posiciones siempre por `Rules.wrap_pos` y distancias por `Rules.delta`: el mundo es toroidal.
- Las órdenes públicas validan sus argumentos y devuelven `false` o 0 si no proceden.
- No anidar `PackedArray` dentro de una `const Array[...]`: en Godot 4.7 llegan vacíos o corruptos. Usar `static var` con constructor explícito, o `Vector2i`.

---
paths: ["tests/**"]
---
- Cada `tests/test_*.gd` extiende `TestCase`; cada método `test_*` hace al menos una comprobación.
- Semilla fija siempre. Nada de esperas reales: se avanza con `sim.tick(dt)`.
- Un valor de una regla base (**F** en `docs/RULEBOOK.md`) se compara con su literal, no con `Rules`.

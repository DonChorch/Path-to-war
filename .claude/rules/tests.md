---
paths: ["tests/**"]
---
- Cada `tests/test_*.gd` extiende `TestCase`; cada método `test_*` hace al menos una comprobación.
- Semilla fija siempre. Nada de esperas reales: se avanza con `sim.tick(dt)`.
- Un valor fiel al original se compara con su número literal, no con `Rules`.

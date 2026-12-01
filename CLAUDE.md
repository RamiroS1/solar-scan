# Reglas de trabajo — SolarScan

La especificación vigente es [docs/REQUERIMIENTOS_V2.md](docs/REQUERIMIENTOS_V2.md). Si el código y el documento se contradicen, manda el documento. Si el documento no cubre algo, usa la tabla "Decisiones tomadas" y deja el valor como parámetro configurable.

- La lógica de cálculo va en `lib/domain/`, sin importar widgets. Las pantallas solo llaman al dominio.
- Toda lógica nueva de dominio lleva pruebas en `test/domain/`.
- Antes de dar un paso por terminado ejecuta `flutter analyze` y `flutter test`. Si Flutter no está instalado, instálalo. Si no se puede, dilo explícitamente y no afirmes que las pruebas pasan.
- No inventes datos de fichas técnicas, potencias de equipos ni factores normativos. Lo que no puedas verificar con una fuente se marca "sin verificar".
- Una rama y un PR por paso, con Conventional Commits y la descripción que pide [docs/PROCESS.md](docs/PROCESS.md).
- No toques pasos posteriores al que se te pide.

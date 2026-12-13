# Continuación QA del actualizador diferencial de Windows — 15/11/2026

## Estado

**`WINDOWS DIFFERENTIAL UPDATER NOT READY`**

Esta continuación validó el staging y preparó un medio de transferencia verificado para la VM QA. No se instaló SuelosAR dentro del invitado: todavía no se pudo completar con fiabilidad la interacción con su Explorador para abrir el Setup, y no se usó PowerShell Direct ni se inventaron credenciales. La implementación diferencial sigue sin integrarse al flujo de actualización de producción y no tiene auxiliar transaccional/rollback terminado.

## Repositorio y preservación

- Repositorio de trabajo indicado por la tarea: `C:\Users\jerem\suelosar`.
- Rama: `main`.
- HEAD: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Se conservaron los cambios rastreados y sin seguimiento existentes; no se cambió de rama, no se hizo reset/clean, commit, push ni merge.
- El cambio de código de esta continuación se limitó a validar tamaño y SHA-256 del ZIP diferencial antes de descomprimirlo, con dos pruebas de regresión (digest y tamaño). Los archivos exactos quedan detallados abajo.
- La corrección de integridad no está aún cableada a `checkForUpdates`, al controlador/UI, ni al auxiliar Windows.
- La cuenta usuaria indicó que la activación de Windows ya está resuelta. No se ejecutaron herramientas ni scripts de activación, no se modificó la licencia y no se reinstaló Windows.

## Pruebas locales

Comando final:

`flutter test --no-pub test/services/windows_differential_update_test.dart test/services/windows_installation_manifest_test.dart test/services/windows_update_service_test.dart`

- Inicio: `2026-11-15T10:56:37.8961567-03:00`.
- Fin: `2026-11-15T10:56:41.9748135-03:00`.
- Duración: `4.079 s`.
- Exit code: `0`.
- Resultado: **71 pruebas pasaron**.
- Log: `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-Differential-QA\final-focused-suite-20261115.log`.

`dart analyze` sobre los siete archivos de servicio/modelo y pruebas: exit code `0`, sin problemas. Log: `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-Differential-QA\final-focused-analyze-20261115.log`.

`dart format --set-exit-if-changed` sobre esos siete archivos: exit code final `0`, cero archivos cambiados. Una ejecución previa devolvió `1` porque formateó `test/services/windows_differential_update_test.dart`; se repitió luego de aplicar el formato y terminó con `0`. Log final: `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-Differential-QA\final-format-check-rerun-20261115.log`.

`git diff --check`: exit code `0`. Log: `D:\SuelosAR-HyperV-QA\Reports\Run-20261115-Differential-QA\final-diff-check-rerun-20261115.log`.

No se ejecutó `flutter analyze` ni la suite completa.

## Artefactos de instalación verificados

| Artefacto | Tamaño | ProductVersion | SHA-256 |
|---|---:|---|---|
| `D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.0.exe` | 700,936,729 | 1.8.0 | `2149c392ffc3809e082730e0cc946c9ffd3c0c0661307cf4a4ae2450d77c882b` |
| `D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.1+26-sanitized-QA-20261115.exe` | 700,940,647 | 1.8.1+26 | `ba46563db55ab42535db60e8910b435dea017338fbf0f8cb831664e63681dbe3` |
| Sidecar del candidato 1.8.1+26 | 115 | — | `1f330e6d17d514acefa56f9e9c80fc61c9973f3a307ba3f545cd1fd4d2fa717a` |

El Setup 1.8.0 coincide con el SHA publicado que ya estaba validado. El Setup candidato 1.8.1+26 corresponde a la instantánea saneada existente; su manifiesto fuente preservado tiene SHA-256 `17e1ec9fe35922a4322565b0c5ff9074b6c2afc41e9dcc82e496be97b0da5ce8`. Ejecutables Authenticode: `NotSigned`; el hash se verificó. No se generó ningún APK ni Setup nuevo durante esta continuación.

## Transferencia a la VM

`Copy-VMFile` no se repitió. El intento alternativo con VHD falló: `Mount-VHD` devolvió exit code `1`, error `0x80070522` (“El cliente no dispone de un privilegio requerido”). El VHDX vacío creado para ese intento se conserva en:

`D:\SuelosAR-HyperV-QA\Transfer\SuelosAR-QA-Installers-20261115.vhdx`

No está conectado a la VM y no se eliminó.

Se creó un ISO limitado que contiene únicamente los dos Setup verificados, sus sidecars y `TRANSFER-MANIFEST.txt`:

- Ruta: `D:\SuelosAR-HyperV-QA\Transfer\SuelosAR-QA-Installers-20261115.iso`.
- Tamaño: `1,401,937,920` bytes.
- SHA-256: `870fce37c5ffe74c454f4c48aa8d9f1a07304d6bcb5beb4e831a5c5ef4a875e8`.
- `7z t <ISO>`: exit code `0`, `Everything is Ok`, cinco archivos.
- Se leyeron desde el ISO los cinco archivos y se calcularon sus SHA-256 en streaming; los dos instaladores y ambos sidecars coinciden exactamente con los originales.
- El ISO se creó con DiscUtils.Iso9660 `0.16.13` en una carpeta aislada temporal. No se agregó dependencia al proyecto SuelosAR.

La VM tiene el ISO de QA conectado temporalmente a su unidad DVD. La ruta de medio anterior quedó registrada y debe restaurarse al terminar: `D:\SuelosAR-HyperV-QA\Media\Win11_25H2_Spanish_Mexico_x64_v2.iso`.

## VM y límites de prueba

- VM: `SuelosAR-Windows-QA`, Generation 2, estado `Running`, estado operativo normal.
- Antes del aislamiento, el adaptador `Adaptador de red` estaba conectado a `Default Switch`, MAC `00155D01D300`. Se desconectó según el plan y continúa sin switch asignado. No se tocó otra VM ni el switch global.
- Unidad DVD SCSI 0:1: ahora contiene el ISO de QA.
- Se creó el checkpoint adicional `SuelosAR-Windows-QA-PreUpdater-Test-20261115`, ID `d517ad4e-3b24-42e2-9a2e-29d7d55163af`, a las `2026-11-15 10:58:25`; el comando `Checkpoint-VM` terminó con exit code `0`. El checkpoint original `SuelosAR-Windows-QA-Baseline-20261115` se conserva y no se restauró.
- No se confirmó el contenido de la instalación actual de SuelosAR ni se ejecutó Setup. No hay resultado de migración, manifiesto instalado, conservación real de datos de usuario, carga de MapLibre, GIS ni PDF.
- La consulta Bing que apareció en el inicio era texto del historial del invitado; no se ejecutó como comando. El invitado estaba desconectado de red y Edge mostró `ERR_INTERNET_DISCONNECTED`. No se ejecutó ningún activador ni se inspeccionó su código.
- La interacción visual no llegó de forma fiable a los controles del Explorador invitado; no se siguió probando a ciegas ni se lanzó el instalador.
- La carpeta temporal local del generador ISO se conserva en `D:\SuelosAR-HyperV-QA\Transfer\IsoBuilderTool-20261115`; el intento de borrado recursivo fue rechazado por la revisión automática de acciones. Es una herramienta aislada que puede reutilizarse para regenerar medios de QA, y no forma parte del producto.

## Cambios y estado final

Archivos de código afectados durante esta continuación:

- `lib/services/windows_differential_update.dart`: rechazo del ZIP si el tamaño o SHA-256 total no coincide con el manifiesto, antes de descomprimir.
- `test/services/windows_differential_update_test.dart`: pruebas para digest y tamaño declarados incorrectos.
- `test/services/windows_update_service_test.dart`: `dart format` normalizó el archivo que ya tenía cambios previos; no fue un cambio funcional deliberado.

No se modificó el repositorio en una segunda ubicación durante esta continuación. No hubo instalación en el host, cambio de rama, publicación ni cambio de historial Git. La migración 1.8.0 → 1.8.1+26 y el actualizador diferencial completo siguen pendientes de prueba real; el auxiliar transaccional, rollback y fallback diferencial integrado siguen faltando.

## Veredicto

`WINDOWS DIFFERENTIAL UPDATER NOT READY`
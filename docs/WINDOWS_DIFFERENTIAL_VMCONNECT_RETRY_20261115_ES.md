# Reintento de acceso al invitado Hyper-V — 2026-11-15

## Resultado

Se reintentó acceder a `SuelosAR-Windows-QA` para ejecutar la validación de instalación desde el invitado. El escritorio está visible, pero esta sesión no pudo enviarle entrada de forma fiable. No se ejecutó ningún instalador dentro de la VM.

## Estado verificado

- Repositorio inspeccionado: `C:\Users\jerem\suelosar`.
- Rama: `main`.
- HEAD: `7a8ba4133a1c0a2e8e8588fa3ee6557ac716c5ca`.
- Se conservaron las modificaciones y archivos sin seguimiento que ya estaban en el repositorio; no se cambió código ni se alteró el historial Git.
- VM: `SuelosAR-Windows-QA`, `Running`, `Funcionamiento normal`.
- Checkpoints preservados: `SuelosAR-Windows-QA-Baseline-20261115` y `SuelosAR-Windows-QA-PreUpdater-Test-20261115`.
- ISO conectado en SCSI 0:1: `D:\SuelosAR-HyperV-QA\Transfer\SuelosAR-QA-Installers-20261115.iso`.
- Adaptador de red sigue desconectado. Activación de Windows no consultada ni modificada.
- Espacio libre de D: al cerrar el reintento: 370,305,478,656 bytes.

## Intentos de acceso

1. Se probó PowerShell Direct con `Invoke-Command -VMName 'SuelosAR-Windows-QA' -ScriptBlock { $env:COMPUTERNAME }`, sin credencial. PowerShell devolvió `MissingMandatoryParameter`: falta `Credential`. No se proporcionó ni se intentó adivinar una contraseña.
2. VMConnect permitió observar el escritorio invitado. La herramienta reportó que la ventana de VMConnect tiene un nivel de integridad superior al helper. La accesibilidad quedó limitada al título de ventana; los intentos de clic y atajos no abrieron Inicio ni transmitieron comandos al invitado.
3. Se abrió una segunda ventana VMConnect desde la sesión normal del usuario. La ventana mostró el diálogo de conexión, pero no se pudieron activar sus controles: `element 4 is not available in cached app state for vmconnect.exe`; al intentar activarla se recibió `failed to activate captured window`.
4. Se cerró solamente el proceso VMConnect temporal lanzado para el reintento (PID 14020). La consola existente y la VM permanecieron en ejecución.

La pertenencia de `JEREPC\jerem` a `Hyper-V Administrators` está habilitada en el token actual. La barrera observada es la integridad/automatización de la ventana VMConnect, no un cambio de licencia ni una VM apagada.

## Artefactos preservados

- Setup 1.8.0: `D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.0.exe`, SHA-256 `2149c392ffc3809e082730e0cc946c9ffd3c0c0661307cf4a4ae2450d77c882b`.
- Setup 1.8.1+26 QA: `D:\SuelosAR-HyperV-QA\Installers\SuelosAR-Setup-1.8.1+26-sanitized-QA-20261115.exe`, SHA-256 `ba46563db55ab42535db60e8910b435dea017338fbf0f8cb831664e63681dbe3`.
- No se reemplazaron ni regeneraron esos artefactos.

## Alcance que sigue pendiente

No se validó el contenido del DVD desde Windows invitado, los hashes dentro del invitado, la instalación 1.8.0, la actualización a 1.8.1+26, el manifiesto instalado, los datos de usuario, GIS/MapLibre ni PDFs. Tampoco hubo prueba de actualización diferencial o rollback real. Las pruebas locales anteriores siguen siendo evidencia automatizada y no sustituyen esas pruebas de instalación.

Para reanudar la QA real hace falta un canal de control autorizado que entregue comandos al invitado: una sesión PowerShell Direct con credenciales legítimas disponibles, o que el usuario deje abierta una consola PowerShell no elevada dentro de VMConnect para poder continuar sin revelar credenciales. No se debe ejecutar ni modificar nada de activación.

## Cambios de este reintento

- Único archivo nuevo: este informe.
- No se modificaron fuentes, instaladores, checkpoints, red, licencia, ISO ni estado de instalación de la VM.
- No hubo commit, push, cambio de rama ni publicación.

**Estado:** `WINDOWS DIFFERENTIAL UPDATER NOT READY`

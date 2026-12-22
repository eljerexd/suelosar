# Comprueba, antes de compilar, que el build de Windows declare
# SUelosAR_MAPLIBRE_NATIVE. Sin el define la app usa FlutterMap sin avisar.
#
# Release exige "true". Debug y Profile admiten ademas "false", para probar
# FlutterMap a proposito. Esto es independiente del fallback en ejecucion: un
# equipo sin Vulkan sigue pasando a FlutterMap con un binario compilado en "true".
#
# Uso: cmake -DGENERATED_CONFIG=<generated_config.cmake> -DCONFIG=<config> -P <este archivo>

include("${GENERATED_CONFIG}")

set(encoded_defines "")
foreach(entry IN LISTS FLUTTER_TOOL_ENVIRONMENT)
  if(entry MATCHES "^DART_DEFINES=(.*)$")
    set(encoded_defines "${CMAKE_MATCH_1}")
  endif()
endforeach()
string(REPLACE "," ";" encoded_defines "${encoded_defines}")

# Flutter pasa cada define en base64. CMake no decodifica base64, por eso se
# comparan las formas codificadas. El prefijo corresponde a la clave completa.
set(key_prefix "U1VlbG9zQVJfTUFQTElCUkVfTkFUSVZF")
set(value "")
foreach(encoded IN LISTS encoded_defines)
  string(FIND "${encoded}" "${key_prefix}" position)
  if(position EQUAL 0)
    if(encoded STREQUAL "${key_prefix}PXRydWU=")
      set(value "true")
    elseif(encoded STREQUAL "${key_prefix}PWZhbHNl")
      set(value "false")
    else()
      set(value "invalido")
    endif()
  endif()
endforeach()

if(value STREQUAL "true")
  return()
endif()
if(value STREQUAL "false" AND NOT CONFIG STREQUAL "Release")
  message("AVISO: compilando con FlutterMap (MapLibre desactivado a proposito).")
  return()
endif()
message(FATAL_ERROR
  "Falta --dart-define=SUelosAR_MAPLIBRE_NATIVE=true (configuracion ${CONFIG}). "
  "Release exige true; Debug y Profile admiten false. "
  "Para producir, usar build_windows.bat.")

# Project-level configuration.
cmake_minimum_required(VERSION 3.14)
project(suelosar LANGUAGES CXX)

# The name of the executable created for the application. Change this to change
# the on-disk name of your application.
set(BINARY_NAME "suelosar")

# Explicitly opt in to modern CMake behaviors to avoid warnings with recent
# versions of CMake.
cmake_policy(VERSION 3.14...3.25)

# Define build configuration option.
get_property(IS_MULTICONFIG GLOBAL PROPERTY GENERATOR_IS_MULTI_CONFIG)
if(IS_MULTICONFIG)
  set(CMAKE_CONFIGURATION_TYPES "Debug;Profile;Release"
    CACHE STRING "" FORCE)
else()
  if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE "Debug" CACHE
      STRING "Flutter build mode" FORCE)
    set_property(CACHE CMAKE_BUILD_TYPE PROPERTY STRINGS
      "Debug" "Profile" "Release")
  endif()
endif()
# Define settings for the Profile build mode.
set(CMAKE_EXE_LINKER_FLAGS_PROFILE "${CMAKE_EXE_LINKER_FLAGS_RELEASE}")
set(CMAKE_SHARED_LINKER_FLAGS_PROFILE "${CMAKE_SHARED_LINKER_FLAGS_RELEASE}")
set(CMAKE_C_FLAGS_PROFILE "${CMAKE_C_FLAGS_RELEASE}")
set(CMAKE_CXX_FLAGS_PROFILE "${CMAKE_CXX_FLAGS_RELEASE}")

# Use Unicode for all projects.
add_definitions(-DUNICODE -D_UNICODE)

# Compilation settings that should be applied to most targets.
#
# Be cautious about adding new options here, as plugins use this function by
# default. In most cases, you should add new options to specific targets instead
# of modifying this function.
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_17)
  target_compile_options(${TARGET} PRIVATE /W4 /WX /wd"4100")
  target_compile_options(${TARGET} PRIVATE /EHsc)
  target_compile_definitions(${TARGET} PRIVATE "_HAS_EXCEPTIONS=0")
  target_compile_definitions(${TARGET} PRIVATE "$<$<CONFIG:Debug>:_DEBUG>")
endfunction()

# Flutter library and tool build rules.
set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
add_subdirectory(${FLUTTER_MANAGED_DIR})

# Application build; see runner/CMakeLists.txt.
add_subdirectory("runner")

# Release exige SUelosAR_MAPLIBRE_NATIVE=true (ver check_maplibre_define.cmake).
add_custom_target(check_maplibre_define
  COMMAND ${CMAKE_COMMAND}
    "-DGENERATED_CONFIG=${CMAKE_CURRENT_SOURCE_DIR}/flutter/ephemeral/generated_config.cmake"
    "-DCONFIG=$<CONFIG>"
    -P "${CMAKE_CURRENT_SOURCE_DIR}/check_maplibre_define.cmake"
  VERBATIM)
add_dependencies(flutter_assemble check_maplibre_define)


# Generated plugin build rules, which manage building the plugins and adding
# them to the application.
include(flutter/generated_plugins.cmake)


# === Installation ===
# Support files are copied into place next to the executable, so that it can
# run in place. This is done instead of making a separate bundle (as on Linux)
# so that building and running from within Visual Studio will work.
set(BUILD_BUNDLE_DIR "$<TARGET_FILE_DIR:${BINARY_NAME}>")
# Make the "install" step default, as it's required to run.
set(CMAKE_VS_INCLUDE_INSTALL_TO_DEFAULT_BUILD 1)
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
endif()

set(INSTALL_BUNDLE_DATA_DIR "${CMAKE_INSTALL_PREFIX}/data")
set(INSTALL_BUNDLE_LIB_DIR "${CMAKE_INSTALL_PREFIX}")

install(TARGETS ${BINARY_NAME} RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)

install(TARGETS suelosar_update_helper RUNTIME DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

if(PLUGIN_BUNDLED_LIBRARIES)
  install(FILES "${PLUGIN_BUNDLED_LIBRARIES}"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

# Copy the native assets provided by the build.dart from all packages.
set(NATIVE_ASSETS_DIR "${PROJECT_BUILD_DIR}native_assets/windows/")
install(DIRECTORY "${NATIVE_ASSETS_DIR}"
   DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
   COMPONENT Runtime)

# Fully re-copy the assets directory on each build to avoid having stale files
# from a previous install.
set(FLUTTER_ASSET_DIR_NAME "flutter_assets")
install(CODE "
  file(REMOVE_RECURSE \"${INSTALL_BUNDLE_DATA_DIR}/${FLUTTER_ASSET_DIR_NAME}\")
  " COMPONENT Runtime)
install(DIRECTORY "${PROJECT_BUILD_DIR}/${FLUTTER_ASSET_DIR_NAME}"
  DESTINATION "${INSTALL_BUNDLE_DATA_DIR}" COMPONENT Runtime)

# Install the AOT library on non-Debug builds only.
install(FILES "${AOT_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  CONFIGURATIONS Profile;Release
  COMPONENT Runtime)

# Fase 11B: Santa Fe's soil-polygon PMTiles ships as an Android on-demand
# deferred component (see pubspec.yaml's deferred-components section), so it
# was removed from Flutter's own cross-platform assets list. Windows has no
# equivalent on-demand mechanism and isn't part of this phase's download
# feature, so its copy is restored here directly from the same source file,
# outside Flutter's asset bundling — copied next to the executable exactly
# like the other Runtime files above, unconditionally, on every build.
# PmTilesGisRepository.fromFile() reads it straight from this path.
set(SANTA_FE_PMTILES_DATA_DIR "${INSTALL_BUNDLE_DATA_DIR}/santa_fe_pmtiles")
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../assets/maps/santa_fe_soil_polygons.pmtiles"
  DESTINATION "${SANTA_FE_PMTILES_DATA_DIR}"
  COMPONENT Runtime)

# Fase 12A: Buenos Aires' soil-polygon PMTiles is now, like Santa Fe's, an
# Android on-demand deferred component (see pubspec.yaml's
# deferred-components section), so it too was removed from Flutter's own
# cross-platform assets list. Windows has no on-demand mechanism at all and
# must keep Buenos Aires fully local/bundled exactly as before — its copy is
# restored here the same way Santa Fe's is, outside Flutter's asset
# bundling, unconditionally, on every build.
# PmTilesGisRepository.fromFile() reads it straight from this path.
set(BUENOS_AIRES_PMTILES_DATA_DIR "${INSTALL_BUNDLE_DATA_DIR}/buenos_aires_pmtiles")
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../assets/maps/soil_polygons.pmtiles"
  DESTINATION "${BUENOS_AIRES_PMTILES_DATA_DIR}"
  COMPONENT Runtime)

set(SAN_LUIS_PMTILES_DATA_DIR "${INSTALL_BUNDLE_DATA_DIR}/san_luis_pmtiles")
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../assets/maps/san_luis_soil_polygons.pmtiles"
  DESTINATION "${SAN_LUIS_PMTILES_DATA_DIR}"
  COMPONENT Runtime)

set(CORDOBA_PMTILES_DATA_DIR "${INSTALL_BUNDLE_DATA_DIR}/cordoba_pmtiles")
install(FILES
  "${CMAKE_CURRENT_SOURCE_DIR}/../assets/maps/cordoba_soil_polygons.pmtiles"
  DESTINATION "${CORDOBA_PMTILES_DATA_DIR}"
  COMPONENT Runtime)

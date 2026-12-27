cmake_minimum_required(VERSION 3.21)
project(engine_sim CXX)

# Build of the engine_sim GDExtension, same sources as SConstruct.
# Usage (Windows, from a Developer prompt or vcvars64):
#   cmake -S . -B build/cmake-dbg -G Ninja -DCMAKE_BUILD_TYPE=Debug
#   cmake --build build/cmake-dbg
# The DLL lands in bin/ with the name engine_sim.gdextension expects.

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Debug iterators check every std::vector access, which makes the exhaust solver five times slower.
if(MSVC)
    add_compile_definitions(_ITERATOR_DEBUG_LEVEL=0)
endif()

add_subdirectory(godot-cpp)

# Keep the live exhaust solver and the convolver within the playback deadline
# in Debug builds. MSVC rejects /O2 with /RTC1, so drop /RTC1 for this extension.
if(MSVC)
    string(REPLACE "/RTC1" "" CMAKE_CXX_FLAGS_DEBUG "${CMAKE_CXX_FLAGS_DEBUG}")
endif()
add_library(engine_sim SHARED
    src/register_types.cpp
    src/cylinder_kernel.cpp
    src/step_loop.cpp
    src/engine_sim_clock.cpp
    # plain C++ physics (no Godot types)
    src/exhaust_gas.cpp
    src/intake_model.cpp
    src/turbo_model.cpp
    src/compressor_map.cpp
    src/friction_model.cpp
    src/isentropic_flow.cpp
    src/flame_model.cpp
    src/fuel_model.cpp
    src/carburettor_model.cpp
    src/firing_orders.cpp
    src/gearbox.cpp
    src/engine_metrics.cpp
    src/ecu_model.cpp
    # Godot wrappers
    src/exhaust_native.cpp
    src/firing_native.cpp
    src/fuel_native.cpp
    src/carburettor_native.cpp
    src/gearbox_native.cpp
    src/intake_native.cpp
    src/physics_misc_native.cpp
    src/ecu_native.cpp
    src/two_stroke_kernel.cpp
    src/audio_convolver.cpp
)

# Every file of ours is optimised, Debug too: the editor loads the Debug DLL, and /Od made the cylinder kernel several times slower.
if(MSVC)
    get_target_property(ENGINE_SIM_SOURCES engine_sim SOURCES)
    set_source_files_properties(${ENGINE_SIM_SOURCES} PROPERTIES COMPILE_OPTIONS "/O2;/Ob2")
endif()

target_include_directories(engine_sim PRIVATE src include)
target_link_libraries(engine_sim PRIVATE godot::cpp)

# The phone library ships without debug symbols: 16 MB of them in the APK otherwise.
if(ANDROID AND CMAKE_BUILD_TYPE STREQUAL "Release")
    target_link_options(engine_sim PRIVATE -s)
endif()

if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    set(GD_BUILD "template_debug")
else()
    set(GD_BUILD "template_release")
endif()
if(ANDROID)
    set(GD_PLATFORM "android")
    set(GD_ARCH "arm64")
else()
    set(GD_PLATFORM "windows")
    set(GD_ARCH "x86_64")
endif()

# ENGINE_SIM_OUT: where the DLL goes. Default is bin/ (what engine_sim.gdextension loads). Set it to a
# scratch folder when bin/ is in use by a running Godot process.
set(ENGINE_SIM_OUT "${CMAKE_SOURCE_DIR}/bin" CACHE PATH "DLL output folder")

set_target_properties(engine_sim PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${ENGINE_SIM_OUT}"
    LIBRARY_OUTPUT_DIRECTORY "${ENGINE_SIM_OUT}"
    OUTPUT_NAME "libengine_sim.${GD_PLATFORM}.${GD_BUILD}.${GD_ARCH}"
    PREFIX ""
)

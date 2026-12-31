cmake_minimum_required(VERSION 3.25)
project(layercake VERSION 0.1.0 LANGUAGES NONE)

include(CTest)
find_package(Python3 3.9 COMPONENTS Interpreter REQUIRED)
find_program(LAYERCAKE_CARGO cargo REQUIRED)
option(LAYERCAKE_ENABLE_GPU_TESTS "Run Vulkan and desktop OpenGL rendering tests" OFF)
option(LAYERCAKE_ENABLE_VIDEO_TESTS "Run Vulkan Video H.264 encoder tests" ${LAYERCAKE_ENABLE_GPU_TESTS})
set(LAYERCAKE_LUALS_EXECUTABLE "" CACHE FILEPATH "Optional LuaLS executable for editor tests")

set(build "${CMAKE_CURRENT_BINARY_DIR}")
set(source "${CMAKE_CURRENT_SOURCE_DIR}")
set(suffix "")
if(WIN32)
  set(suffix ".exe")
endif()

# Cargo owns dependencies, build scripts, target selection and incremental
# compilation. Staging from its artifact messages works for cross builds too.
set(cargo_build
  "${CMAKE_COMMAND}" -E env "LAYERCAKE_BUILD_VERSION=${PROJECT_VERSION}"
  "${Python3_EXECUTABLE}" -B "${source}/packaging/cargo_build.py"
  --cargo "${LAYERCAKE_CARGO}" --build "${build}"
  --profile "$<IF:$<CONFIG:Debug>,dev,release>")
add_custom_target(layercake-applications ALL
  COMMAND ${cargo_build}
  COMMAND "${build}/layercake-render${suffix}" --check-ffmpeg
  WORKING_DIRECTORY "${source}" USES_TERMINAL VERBATIM)
foreach(exe layercake-preview layercake-render layercake-render-worker layercake-lua-host layercake-analyze-audio)
  add_custom_target(${exe} DEPENDS layercake-applications)
  install(PROGRAMS "${build}/${exe}${suffix}" DESTINATION bin)
endforeach()

install(FILES packaging/desktop/ing.ovenl.layercake.desktop DESTINATION share/applications)
foreach(size 16 24 32 48 64 128 256 512)
  install(FILES "assets/icons/${size}x${size}/ing.ovenl.layercake.png"
          DESTINATION "share/icons/hicolor/${size}x${size}/apps")
endforeach()
install(DIRECTORY addons/luals/layercake/ DESTINATION share/layercake/luals
        COMPONENT lua-editor FILES_MATCHING PATTERN "*.lua" PATTERN "*.json" PATTERN "*.md")
set(licenses share/licenses/layercake)
install(FILES LICENSE packaging/FFmpeg-NOTICE.txt "${build}/layercake-rust-NOTICES.txt" DESTINATION ${licenses})
install(FILES assets/icons/lucide/LICENSE DESTINATION ${licenses} RENAME lucide-icons.txt)
install(FILES assets/icons/lucide-full/LICENSE DESTINATION ${licenses} RENAME lucide-full.txt)
install(FILES assets/sounds/CREDITS.md DESTINATION ${licenses} RENAME sounds.md)
install(FILES src/third_party/noctalia/LICENSE DESTINATION ${licenses} RENAME noctalia.txt)

if(BUILD_TESTING)
  add_custom_target(layercake-tests ALL
    COMMAND ${cargo_build} --tests
    DEPENDS layercake-applications
    WORKING_DIRECTORY "${source}" USES_TERMINAL VERBATIM)
  add_custom_target(layercake-preview-tests DEPENDS layercake-tests)
  set(engine "${build}/layercake-engine-tests${suffix}")
  set(native "${build}/layercake-native-tests${suffix}")
  set(preview "${build}/layercake-preview-tests${suffix}")
  set(test_env "LAYERCAKE_TEST_BIN=${build}")
  if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    list(APPEND test_env "ALSA_CONFIG_PATH=${source}/tests/fixtures/audio/null.conf")
  endif()

  add_test(NAME engine-native COMMAND "${engine}" --test-threads=4 --skip acceptance::)
  add_test(NAME engine-scenes COMMAND "${engine}" --test-threads=4 acceptance::)
  add_test(NAME preview-cache COMMAND "${native}" preview::retained_scene)
  add_test(NAME render-cli COMMAND "${native}" --test-threads=2 --skip preview::retained_scene)
  add_test(NAME preview-model COMMAND "${preview}")
  add_test(NAME preview-native COMMAND "${preview}" --ignored --test-threads=1)
  set_tests_properties(engine-native engine-scenes render-cli preview-model preview-native preview-cache PROPERTIES
    WORKING_DIRECTORY "${source}" ENVIRONMENT "${test_env}" TIMEOUT 1200)

  if(LAYERCAKE_ENABLE_GPU_TESTS)
    add_test(NAME engine-gpu COMMAND "${engine}" --ignored --test-threads=1)
    add_test(NAME render-readback COMMAND "${native}" --ignored --test-threads=1 readback::)
    set_tests_properties(engine-gpu render-readback PROPERTIES WORKING_DIRECTORY "${source}"
      LABELS gpu TIMEOUT 900 RUN_SERIAL TRUE ENVIRONMENT "${test_env}")
  endif()
  if(LAYERCAKE_ENABLE_VIDEO_TESTS)
    add_test(NAME render-gpu-video COMMAND "${native}" --ignored --test-threads=1 gpu::)
    set_tests_properties(render-gpu-video PROPERTIES WORKING_DIRECTORY "${source}"
      LABELS gpu TIMEOUT 900 RUN_SERIAL TRUE ENVIRONMENT "${test_env}")
  endif()
  if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    add_test(NAME export-cancellation COMMAND "${Python3_EXECUTABLE}" -B
      "${source}/tests/export_cancel.py" "${build}/layercake-render${suffix}")
    set_tests_properties(export-cancellation PROPERTIES TIMEOUT 40 SKIP_RETURN_CODE 77)
  endif()
  add_test(NAME lua-host-protocol COMMAND "${Python3_EXECUTABLE}" -B
    "${source}/tests/lua_host.py" "${build}/layercake-lua-host${suffix}")
  set_tests_properties(lua-host-protocol PROPERTIES TIMEOUT 60)
  add_test(NAME luals-generated COMMAND "${Python3_EXECUTABLE}" -B
    "${source}/addons/luals/generate.py" --check)
  if(LAYERCAKE_LUALS_EXECUTABLE)
    foreach(case addon custom_components keyboard_api motion_workshop animated_props
                 instrument_props chains captions catalog_types core_api night_effects)
      string(REPLACE "_" "-" name "${case}")
      add_test(NAME "luals-${name}" COMMAND "${Python3_EXECUTABLE}" -B
        "${source}/tests/luals/test_${case}.py" --server "${LAYERCAKE_LUALS_EXECUTABLE}")
      set_tests_properties("luals-${name}" PROPERTIES TIMEOUT 120)
    endforeach()
  endif()

  add_custom_target(check-engine
    COMMAND "${CMAKE_CTEST_COMMAND}" --output-on-failure -R "^(engine-native|engine-scenes|render-cli)$"
    DEPENDS layercake-tests USES_TERMINAL VERBATIM)
  add_custom_target(check-preview
    COMMAND "${CMAKE_CTEST_COMMAND}" --output-on-failure -R "^preview-"
    DEPENDS layercake-tests USES_TERMINAL VERBATIM)
endif()

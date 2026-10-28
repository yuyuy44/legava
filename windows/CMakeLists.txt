# Project-level configuration.
cmake_minimum_required(VERSION 3.14)
project(legava LANGUAGES CXX)

# Fix for CMake 4.x compatibility
set(CMAKE_POLICY_VERSION_MINIMUM 3.5)

# The name of the executable created for the application. Change this to change
# the on-disk name of your application.
set(BINARY_NAME "legava")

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

# Silence deprecated experimental/coroutine warnings for newer MSVC versions
add_definitions(-D_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS)

# Compilation settings that should be applied to most targets.
#
# Be cautious about adding new options here, as plugins use this function by
# default. In most cases, you should add new options to specific targets instead
# of modifying this function.
function(APPLY_STANDARD_SETTINGS TARGET)
  target_compile_features(${TARGET} PUBLIC cxx_std_17)
  target_compile_options(${TARGET} PRIVATE /W4 /WX /wd"4100")
  target_compile_options(${TARGET} PRIVATE /EHsc)
  # 指定源文件编码为 UTF-8，避免 MSVC 在非 UTF-8 系统代码页（如中文 Windows 的 936/GBK）
  # 下对包含非 ASCII 字符（如 em-dash —）的第三方插件 C++ 源码触发 C4819 警告，
  # 该警告在 /WX 下会被视为错误导致构建失败。
  target_compile_options(${TARGET} PRIVATE /utf-8)
  target_compile_definitions(${TARGET} PRIVATE "_HAS_EXCEPTIONS=0")
  target_compile_definitions(${TARGET} PRIVATE "$<$<CONFIG:Debug>:_DEBUG>")
endfunction()

# Flutter library and tool build rules.
set(FLUTTER_MANAGED_DIR "${CMAKE_CURRENT_SOURCE_DIR}/flutter")
add_subdirectory(${FLUTTER_MANAGED_DIR})

# Application build; see runner/CMakeLists.txt.
add_subdirectory("runner")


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
# 是否允许把产物安装到构建树之外。Flutter 的 Windows 构建只需要产物落在
# build 目录内，最终由 windows/installer.iss 打包，不需要 cmake --install。
set(LEGAVA_ALLOW_EXTERNAL_INSTALL_PREFIX OFF CACHE BOOL
  "允许 CMAKE_INSTALL_PREFIX 指向 CMake 构建树之外（不推荐）")

if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
  set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
elseif(NOT LEGAVA_ALLOW_EXTERNAL_INSTALL_PREFIX AND NOT CMAKE_INSTALL_PREFIX MATCHES "\\$<")
  # 防御：缓存里若残留了外部前缀（例如曾手工执行
  #   cmake .. -DCMAKE_INSTALL_PREFIX="C:/Program Files/legava"
  # 或 cmake --install --prefix "C:/Program Files/legava"），后续构建会把产物
  # 写到构建树之外导致构建失败或产物分散。前缀不在构建树内时重置为默认 bundle 目录。
  if(IS_ABSOLUTE "${CMAKE_INSTALL_PREFIX}")
    set(_legava_prefix_src "${CMAKE_INSTALL_PREFIX}")
  else()
    set(_legava_prefix_src "${CMAKE_BINARY_DIR}/${CMAKE_INSTALL_PREFIX}")
  endif()
  get_filename_component(_legava_prefix_abs "${_legava_prefix_src}" ABSOLUTE)
  get_filename_component(_legava_build_abs "${CMAKE_BINARY_DIR}" ABSOLUTE)
  string(REPLACE "\\" "/" _legava_prefix_abs "${_legava_prefix_abs}")
  string(REPLACE "\\" "/" _legava_build_abs "${_legava_build_abs}")
  string(TOLOWER "${_legava_prefix_abs}" _legava_prefix_abs)
  string(TOLOWER "${_legava_build_abs}" _legava_build_abs)
  # 要求前缀严格位于构建树之下（允许 ${CMAKE_BINARY_DIR}/xxx，不允许等于构建树根）
  string(FIND "${_legava_prefix_abs}" "${_legava_build_abs}/" _legava_prefix_index)
  if(NOT _legava_prefix_index EQUAL 0)
    message(WARNING
      "CMAKE_INSTALL_PREFIX (${CMAKE_INSTALL_PREFIX}) 不在构建树 (${CMAKE_BINARY_DIR}) 内，"
      "已重置为 Flutter 默认的 bundle 目录。若确实需要外部前缀，"
      "请设置 -DLEGAVA_ALLOW_EXTERNAL_INSTALL_PREFIX=ON。")
    set(CMAKE_INSTALL_PREFIX "${BUILD_BUNDLE_DIR}" CACHE PATH "..." FORCE)
  endif()
endif()

set(INSTALL_BUNDLE_DATA_DIR "${CMAKE_INSTALL_PREFIX}/data")
set(INSTALL_BUNDLE_LIB_DIR "${CMAKE_INSTALL_PREFIX}")

install(TARGETS ${BINARY_NAME} RUNTIME DESTINATION "${CMAKE_INSTALL_PREFIX}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"
  COMPONENT Runtime)

install(FILES "${FLUTTER_LIBRARY}" DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
  COMPONENT Runtime)

# Rust 同步 HTTP 库（rust/legava_http）
# 由 tool/build_rust.ps1 复制到 windows/ 目录，这里随 Bundle 一起安装，
# 保证运行时 LoadLibrary 能在 exe 同目录找到它。
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/legava_http.dll")
  install(FILES "${CMAKE_CURRENT_SOURCE_DIR}/legava_http.dll"
    DESTINATION "${INSTALL_BUNDLE_LIB_DIR}"
    COMPONENT Runtime)
endif()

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

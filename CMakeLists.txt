# Builds SwiftSprite as shared Swift libraries for a system image (Buildroot and
# the like), where Swift modules live in the compiler's resource directory and
# programs link them like the system's own libraries.
#
# SwiftPM (Package.swift) stays the way to develop and test SwiftSprite.
# swift-math (its own CMake build installs SwiftMath), swift-png, swift-freetype,
# swift-harfbuzz, SDL3Swift (with CSDL3Mixer, unless SPRITE_BUILD_SDL is off) and
# swift-argument-parser are the installed ones, found where the compiler finds its own modules, or in search
# paths given in CMAKE_Swift_FLAGS; FFmpeg by pkg-config.

cmake_minimum_required(VERSION 3.22...4.2)

if(POLICY CMP0157)
  # Swift's new build model: modules are emitted on their own, in parallel.
  cmake_policy(SET CMP0157 NEW)
endif()

project(SwiftSprite
  LANGUAGES Swift)

option(BUILD_SHARED_LIBS "Build shared libraries" ON)
option(SPRITE_BUILD_SDL "Build SpriteSDL and SpriteAudio, over SDL3Swift" ON)
option(SPRITE_BUILD_VIDEO "Build SpriteVideo, over FFmpeg, with SPRITE_BUILD_SDL" ON)
option(SPRITE_BUILD_VIEWER "Build sprite-viewer, with SPRITE_BUILD_VIDEO" ON)

if(SPRITE_BUILD_VIDEO AND NOT SPRITE_BUILD_SDL)
  message(FATAL_ERROR "SPRITE_BUILD_VIDEO needs SPRITE_BUILD_SDL")
endif()

set(CMAKE_Swift_LANGUAGE_VERSION 6)

set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/lib)
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/lib)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
set(CMAKE_Swift_MODULE_DIRECTORY ${CMAKE_BINARY_DIR}/swift)

list(APPEND CMAKE_MODULE_PATH ${PROJECT_SOURCE_DIR}/cmake/modules)
include(SwiftSpriteSupport)

find_package(PkgConfig REQUIRED)

add_subdirectory(Sources)
if(SPRITE_BUILD_VIEWER AND SPRITE_BUILD_VIDEO)
  add_subdirectory(Tools)
endif()

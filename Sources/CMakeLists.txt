sprite_add_library(SpriteMath)

sprite_add_library(SpriteCore)
target_link_libraries(SpriteCore PUBLIC SpriteMath)

sprite_add_library(Physics2D)

sprite_add_library(SpritePhysics)
target_link_libraries(SpritePhysics PUBLIC SpriteMath SpriteCore Physics2D)

sprite_add_library(SpriteGraph)
# Main-actor unless marked otherwise; an Embedded build, which has no main actor, leaves this out.
target_compile_options(SpriteGraph PRIVATE "SHELL:-default-isolation MainActor")
target_link_libraries(SpriteGraph PUBLIC SpriteMath SpriteCore SpritePhysics)

sprite_add_library(SpriteFormats)
target_link_libraries(SpriteFormats PUBLIC SpriteCore SpriteGraph SpritePhysics PNG)

sprite_add_library(SpriteText)
target_link_libraries(SpriteText PUBLIC SpriteCore SpriteGraph FreeTypeSwift HarfBuzzSwift)

sprite_add_library(SpriteSDL)
target_link_libraries(SpriteSDL PUBLIC SpriteCore SDL3Swift)

# CSDL3Mixer comes from the installed SDL package, beside SDL3Swift.
sprite_add_library(SpriteAudio)
target_link_libraries(SpriteAudio PUBLIC SpriteGraph SDL3Swift)

if(SPRITE_BUILD_VIDEO)
  pkg_check_modules(CFFmpeg_PC REQUIRED IMPORTED_TARGET
    libavformat libavcodec libswscale libswresample libavutil)
  add_library(CSpriteFFmpeg INTERFACE)
  target_include_directories(CSpriteFFmpeg INTERFACE ${CMAKE_CURRENT_SOURCE_DIR}/CSpriteFFmpeg)
  target_link_libraries(CSpriteFFmpeg INTERFACE PkgConfig::CFFmpeg_PC)
  install(FILES CSpriteFFmpeg/module.modulemap CSpriteFFmpeg/shim.h
    DESTINATION ${SPRITE_INSTALL_CMODULEDIR}/CSpriteFFmpeg)

  sprite_add_library(SpriteVideo)
  target_link_libraries(SpriteVideo PUBLIC
    SpriteCore SpriteGraph SpriteAudio CSpriteFFmpeg SDL3Swift)
endif()

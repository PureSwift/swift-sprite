sprite_add_library(SpriteCore)

sprite_add_c_module(CBox2D box2d)
sprite_add_library(SpritePhysics)
target_link_libraries(SpritePhysics PUBLIC SpriteCore CBox2D)

sprite_add_library(SpriteGraph)
target_link_libraries(SpriteGraph PUBLIC SpriteCore SpritePhysics)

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
  add_library(CFFmpeg INTERFACE)
  target_include_directories(CFFmpeg INTERFACE ${CMAKE_CURRENT_SOURCE_DIR}/CFFmpeg)
  target_link_libraries(CFFmpeg INTERFACE PkgConfig::CFFmpeg_PC)
  install(FILES CFFmpeg/module.modulemap CFFmpeg/shim.h
    DESTINATION ${SPRITE_INSTALL_CMODULEDIR}/CFFmpeg)

  sprite_add_library(SpriteVideo)
  target_link_libraries(SpriteVideo PUBLIC
    SpriteCore SpriteGraph SpriteAudio CFFmpeg SDL3Swift)
endif()

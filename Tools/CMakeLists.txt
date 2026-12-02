file(GLOB_RECURSE sources CONFIGURE_DEPENDS
  ${CMAKE_CURRENT_SOURCE_DIR}/sprite-viewer/*.swift)
add_executable(sprite-viewer ${sources})
# A module name is an identifier: sprite_viewer, as SwiftPM names it.
set_target_properties(sprite-viewer PROPERTIES Swift_MODULE_NAME sprite_viewer)
target_compile_options(sprite-viewer PRIVATE -parse-as-library ${SPRITE_SWIFT_FEATURES})
target_link_libraries(sprite-viewer PRIVATE
  SpriteCore SpriteGraph SpritePhysics SpriteSDL SpriteFormats SpriteText
  SpriteAudio SpriteVideo SDL3Swift ArgumentParser)
install(TARGETS sprite-viewer RUNTIME DESTINATION bin)

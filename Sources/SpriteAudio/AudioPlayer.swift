//
//  AudioPlayer.swift
//  SpriteAudio
//

import SDL3Swift
import SDL3Mixer

/// Plays sound effects on the default audio device through SDL_mixer, which decodes WAV, AIFF,
/// MP3, Ogg Vorbis and FLAC. Sounds are decoded when loaded, and each play mixes a new
/// instance, so a sound can overlap itself as SpriteKit's sound actions do.
@MainActor public final class AudioPlayer {

    /// Extensions SDL_mixer decodes, tried in order for a sound named without one.
    public static let fileExtensions = ["wav", "mp3", "ogg", "flac", "aiff", "aif"]

    private let mixer: SDLMixer
    private var sounds: [String: Sound] = [:]

    /// Opens the default playback device. Throws when no audio device is available.
    public init() throws {
        try SDL.initialize(subSystems: [.audio])
        try SDL.initializeMixer()
        mixer = try SDLMixer()
    }

    /// The decoded sound in a file, loaded once per path.
    public func sound(contentsOfFile path: String) throws -> Sound {
        if let sound = sounds[path] { return sound }
        let sound = Sound(audio: try SDLAudio(mixer: mixer, contentsOfFile: path, predecode: true))
        sounds[path] = sound
        return sound
    }

    /// Starts the sound and returns at once; overlapping plays mix.
    public func play(_ sound: Sound) throws {
        try mixer.play(sound.audio)
    }

    /// A decoded sound, ready to play.
    @MainActor public final class Sound {
        fileprivate let audio: SDLAudio

        fileprivate init(audio: SDLAudio) {
            self.audio = audio
        }
    }
}

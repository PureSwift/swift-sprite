//
//  AudioPlayer.swift
//  SpriteAudio
//

import CSDL3Mixer
import SDL3Swift

/// Plays sound effects on the default audio device through SDL_mixer, which decodes WAV, AIFF,
/// MP3, Ogg Vorbis and FLAC. Sounds are decoded when loaded, and each play mixes a new
/// instance, so a sound can overlap itself as SpriteKit's sound actions do.
@MainActor public final class AudioPlayer {

    /// Extensions SDL_mixer decodes, tried in order for a sound named without one.
    public static let fileExtensions = ["wav", "mp3", "ogg", "flac", "aiff", "aif"]

    package let mixer: OpaquePointer
    private var sounds: [String: Sound] = [:]

    /// Opens the default playback device. Throws when no audio device is available.
    public init() throws {
        try SDL.initialize(subSystems: [.audio])
        guard MIX_Init() else { throw AudioError.sdl("MIX_Init") }
        guard let mixer = MIX_CreateMixerDevice(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, nil) else {
            throw AudioError.sdl("MIX_CreateMixerDevice")
        }
        self.mixer = mixer
    }

    isolated deinit {
        sounds.removeAll()
        MIX_DestroyMixer(mixer)
    }

    /// The decoded sound in a file, loaded once per path.
    public func sound(contentsOfFile path: String) throws -> Sound {
        if let sound = sounds[path] { return sound }
        guard let audio = MIX_LoadAudio(mixer, path, true) else { throw AudioError.sdl("MIX_LoadAudio") }
        let sound = Sound(audio: audio)
        sounds[path] = sound
        return sound
    }

    /// Starts the sound and returns at once; overlapping plays mix.
    public func play(_ sound: Sound) throws {
        guard MIX_PlayAudio(mixer, sound.audio) else { throw AudioError.sdl("MIX_PlayAudio") }
    }

    /// A decoded sound, ready to play.
    public final class Sound: @unchecked Sendable {
        let audio: OpaquePointer

        init(audio: OpaquePointer) {
            self.audio = audio
        }

        deinit {
            MIX_DestroyAudio(audio)
        }
    }
}

/// An SDL or SDL_mixer call failed.
public struct AudioError: Error, CustomStringConvertible {
    public let description: String

    static func sdl(_ function: String) -> AudioError {
        AudioError(description: "\(function): \(String(cString: SDL_GetError()))")
    }
}

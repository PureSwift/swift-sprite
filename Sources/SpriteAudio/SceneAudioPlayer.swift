//
//  SceneAudioPlayer.swift
//  SpriteAudio
//

import CSDL3Mixer
import SDL3Swift
import SpriteGraph

/// Plays a scene's ``AudioNode``s through an ``AudioPlayer``, one SDL_mixer track per node.
/// Set it as the scene's `audioOutput` and keep a reference to it.
@MainActor public final class SceneAudioPlayer: SceneAudioOutput {

    public let player: AudioPlayer

    /// The path of a sound file named by an audio node, or `nil` if there is none.
    private let soundFile: (String) -> String?

    private struct Voice {
        let track: OpaquePointer
        var startCount = 0
        var isStarted = false
    }

    private var voices: [ObjectIdentifier: Voice] = [:]
    private var sounds: [String: AudioPlayer.Sound?] = [:]

    /// - Parameter soundFile: Finds the file for an audio node's file name; it is asked once per name.
    public init(player: AudioPlayer, soundFile: @escaping (String) -> String?) {
        self.player = player
        self.soundFile = soundFile
    }

    isolated deinit {
        for voice in voices.values {
            MIX_StopTrack(voice.track, 0)
            MIX_DestroyTrack(voice.track)
        }
    }

    public func hasFinished(_ voice: AudioVoice) -> Bool {
        guard let playing = voices[voice.id], playing.isStarted, playing.startCount == voice.startCount else {
            return false
        }
        return !MIX_TrackPlaying(playing.track) && !MIX_TrackPaused(playing.track)
    }

    /// Whether a node's track is playing or paused; `nil` without a track.
    func trackState(of id: ObjectIdentifier) -> (playing: Bool, paused: Bool)? {
        voices[id].map { (MIX_TrackPlaying($0.track), MIX_TrackPaused($0.track)) }
    }

    public func update(_ current: [AudioVoice]) {
        let present = Set(current.map(\.id))
        for (id, voice) in voices where !present.contains(id) {
            // The node left the scene.
            MIX_StopTrack(voice.track, 0)
            MIX_DestroyTrack(voice.track)
            voices[id] = nil
        }
        for audio in current {
            guard let sound = sound(named: audio.fileName) else { continue }
            var voice: Voice
            if let existing = voices[audio.id] {
                voice = existing
            } else {
                guard let track = MIX_CreateTrack(player.mixer) else { continue }
                MIX_SetTrackAudio(track, sound.audio)
                voice = Voice(track: track)
            }
            let track = voice.track
            MIX_SetTrackGain(track, audio.gain)
            var gains = MIX_StereoGains(left: min(1, 1 - audio.pan), right: min(1, 1 + audio.pan))
            MIX_SetTrackStereo(track, &gains)
            MIX_SetTrackFrequencyRatio(track, max(0.01, min(100, audio.playbackRate)))
            switch audio.state {
            case .playing:
                if !voice.isStarted || voice.startCount != audio.startCount {
                    let options = SDL_CreateProperties()
                    SDL_SetNumberProperty(options, MIX_PROP_PLAY_LOOPS_NUMBER, audio.loops ? -1 : 0)
                    MIX_PlayTrack(track, options)
                    SDL_DestroyProperties(options)
                    voice.isStarted = true
                    voice.startCount = audio.startCount
                } else if MIX_TrackPaused(track) {
                    MIX_ResumeTrack(track)
                }
            case .paused:
                if MIX_TrackPlaying(track) { MIX_PauseTrack(track) }
            case .stopped:
                if voice.isStarted {
                    MIX_StopTrack(track, 0)
                    voice.isStarted = false
                }
            }
            voices[audio.id] = voice
        }
    }

    private func sound(named name: String) -> AudioPlayer.Sound? {
        if let sound = sounds[name] { return sound }
        let sound = soundFile(name).flatMap { try? player.sound(contentsOfFile: $0) }
        sounds[name] = sound
        return sound
    }
}

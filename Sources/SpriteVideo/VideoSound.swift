//
//  VideoSound.swift
//  SpriteVideo
//

import CSDL3Mixer
import SDL3Swift
import SpriteAudio
import SpriteGraph

/// Plays a video's sound on its own SDL_mixer track, kept at the video node's time.
///
/// The track reads from an audio stream topped up each frame. When the sound heard drifts
/// from the node's time, as after a seek or a stall, the stream starts again at the node's time.
@MainActor final class VideoSound {

    /// How far the sound may drift from the video before it starts again at the video's time.
    static let tolerance = 0.15

    /// How much sound to keep queued ahead, in seconds of the video.
    static let lead = 0.25

    private let decoder: VideoSoundDecoder
    private let track: OpaquePointer
    private let stream: OpaquePointer
    private let bytesPerSecond: Double
    /// The video time where the queued samples end.
    private(set) var queuedEnd = 0.0
    private var isStarted = false
    private var isFinished = false

    /// The sound of a video file, or `nil` if it has none that can be played.
    init?(path: String, player: AudioPlayer) throws {
        var spec = SDL_AudioSpec()
        guard MIX_GetMixerFormat(player.mixer, &spec) else { return nil }
        let channels = Int(max(1, min(spec.channels, 2)))
        let sampleRate = Int(spec.freq > 0 ? spec.freq : 48000)
        guard let decoder = try VideoSoundDecoder(path: path, sampleRate: sampleRate, channels: channels) else {
            return nil
        }
        var source = SDL_AudioSpec(format: SDL_AUDIO_F32, channels: Int32(channels), freq: Int32(sampleRate))
        guard let stream = SDL_CreateAudioStream(&source, &source) else { return nil }
        guard let track = MIX_CreateTrack(player.mixer) else {
            SDL_DestroyAudioStream(stream)
            return nil
        }
        MIX_SetTrackAudioStream(track, stream)
        self.decoder = decoder
        self.track = track
        self.stream = stream
        bytesPerSecond = Double(sampleRate * channels * MemoryLayout<Float>.size)
    }

    isolated deinit {
        MIX_StopTrack(track, 0)
        MIX_DestroyTrack(track)
        SDL_DestroyAudioStream(stream)
    }

    /// Whether the track is playing, for tests.
    var isPlaying: Bool { MIX_TrackPlaying(track) && !MIX_TrackPaused(track) }

    /// Plays the sound at a video node's time, or pauses it.
    func update(_ playback: VideoPlayback) throws {
        guard playback.isPlaying else {
            if MIX_TrackPlaying(track) { MIX_PauseTrack(track) }
            return
        }
        MIX_SetTrackFrequencyRatio(track, max(0.01, min(100, playback.rate)))
        var queued = Double(SDL_GetAudioStreamQueued(stream)) / bytesPerSecond
        if !isStarted || abs(queuedEnd - queued - playback.time) > Self.tolerance {
            SDL_ClearAudioStream(stream)
            try decoder.seek(to: playback.time)
            queuedEnd = playback.time
            queued = 0
            isFinished = false
        }
        while !isFinished, queued < Self.lead {
            guard let (time, samples) = try decoder.next() else {
                isFinished = true
                break
            }
            samples.withUnsafeBytes { bytes in
                _ = SDL_PutAudioStreamData(stream, bytes.baseAddress, Int32(bytes.count))
            }
            let seconds = Double(samples.count * MemoryLayout<Float>.size) / bytesPerSecond
            queuedEnd = time + seconds
            queued += seconds
        }
        if !isStarted {
            let options = SDL_CreateProperties()
            // The stream runs dry between top-ups without stopping the track.
            SDL_SetBooleanProperty(options, MIX_PROP_PLAY_HALT_WHEN_EXHAUSTED_BOOLEAN, false)
            MIX_PlayTrack(track, options)
            SDL_DestroyProperties(options)
            isStarted = true
        } else if MIX_TrackPaused(track) {
            MIX_ResumeTrack(track)
        }
    }
}

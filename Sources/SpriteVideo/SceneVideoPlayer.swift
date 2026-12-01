//
//  SceneVideoPlayer.swift
//  SpriteVideo
//

import SpriteAudio
import SpriteCore
import SpriteGraph

/// Shows a scene's ``VideoNode``s, decoding each node's video with a ``VideoDecoder`` into a
/// texture of a render backend, and with an audio player, plays their sound. Set it as the
/// scene's `videoOutput` and keep a reference to it.
@MainActor public final class SceneVideoPlayer: SceneVideoOutput {

    public let backend: any SpriteRenderBackend

    /// Plays the videos' sound; without one, videos are silent.
    public let audio: AudioPlayer?

    /// The path of a video file named by a video node, or `nil` if there is none.
    private let videoFile: (String) -> String?

    private struct Video {
        let decoder: VideoDecoder
        var texture: Texture?
        var sound: VideoSound?
    }

    private var videos: [ObjectIdentifier: Video] = [:]
    // Nodes whose video couldn't be opened, so it isn't tried again each frame.
    private var failed: Set<ObjectIdentifier> = []

    /// - Parameters:
    ///   - audio: Plays the videos' sound.
    ///   - videoFile: Finds the file for a video node's file name.
    public init(backend: any SpriteRenderBackend, audio: AudioPlayer? = nil, videoFile: @escaping (String) -> String?) {
        self.backend = backend
        self.audio = audio
        self.videoFile = videoFile
    }

    isolated deinit {
        for video in videos.values {
            if let texture = video.texture { backend.destroyTexture(texture) }
        }
    }

    /// A node's sound, for tests.
    func sound(of id: ObjectIdentifier) -> VideoSound? {
        videos[id]?.sound
    }

    public func update(_ current: [VideoPlayback]) -> [ObjectIdentifier: VideoFrame] {
        let present = Set(current.map(\.id))
        for (id, video) in videos where !present.contains(id) {
            // The node left the scene.
            if let texture = video.texture { backend.destroyTexture(texture) }
            videos[id] = nil
        }
        failed.formIntersection(present)
        var frames: [ObjectIdentifier: VideoFrame] = [:]
        for playback in current where !failed.contains(playback.id) {
            var video: Video
            if let existing = videos[playback.id] {
                video = existing
            } else {
                guard let path = videoFile(playback.fileName), let decoder = try? VideoDecoder(path: path) else {
                    failed.insert(playback.id)
                    continue
                }
                video = Video(decoder: decoder)
                // A video plays without sound when its sound can't be played.
                if let audio { video.sound = (try? VideoSound(path: path, player: audio)) ?? nil }
            }
            if let sound = video.sound {
                do { try sound.update(playback) } catch { video.sound = nil }
            }
            do {
                if let pixels = try video.decoder.frame(at: playback.time) {
                    if let texture = video.texture {
                        try backend.updateTexture(texture, with: pixels)
                    } else {
                        video.texture = try backend.makeTexture(pixels, filtering: .linear)
                    }
                    if let texture = video.texture {
                        frames[playback.id] = VideoFrame(texture: texture, size: video.decoder.displaySize,
                            duration: video.decoder.duration)
                    }
                }
            } catch {
                failed.insert(playback.id)
            }
            videos[playback.id] = video
        }
        return frames
    }
}

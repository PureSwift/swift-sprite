//
//  VideoNode.swift
//  SpriteGraph
//

import SpriteCore

/// A node that shows a video, like SpriteKit's `SKVideoNode`.
///
/// The scene describes its video nodes to its ``Scene/videoOutput`` at the end of each frame,
/// and the output gives each one the frame for its ``currentTime``; SpriteVideo's
/// `SceneVideoPlayer` decodes them with FFmpeg, and plays their sound. As in SpriteKit, a node shows the video's
/// first frame once it is in a scene, takes the video's size unless it was given one, and
/// keeps the last frame once the video ends. Playback time advances with the scene's updates,
/// following the node's inherited pause and speed.
@export(interface)
open class VideoNode: Sprite {

    /// The video file, resolved by the video output.
    public let fileName: String

    /// Whether ``currentTime`` is advancing.
    public private(set) var isPlaying = false

    /// Seconds into the video of the frame shown. Setting it seeks.
    public var currentTime: Double = 0 {
        didSet { currentTime = max(0, duration.map { min(currentTime, $0) } ?? currentTime) }
    }

    /// The video's length in seconds, once the video output has opened it.
    public private(set) var duration: Double?

    private var hasSize = false
    private var isSizingToVideo = false

    open override var size: Vector2 {
        didSet { if !isSizingToVideo { hasSize = true } }
    }

    public init(fileNamed fileName: String) {
        self.fileName = fileName
        super.init(texture: nil, color: .white, size: nil)
    }

    /// Starts the video, or plays it again from the start if it ended.
    public func play() {
        if let duration, currentTime >= duration { currentTime = 0 }
        isPlaying = true
    }

    public func pause() {
        isPlaying = false
    }

    @export(interface)
    override func simulate(seconds: Double) {
        guard isPlaying, seconds > 0 else { return }
        currentTime += seconds
        if let duration, currentTime >= duration { isPlaying = false }
    }

    @export(interface)
    open override func draw(in context: inout RenderContext) {
        // Nothing shows until the video output gives the node a frame.
        guard texture != nil else { return }
        super.draw(in: &context)
    }

    /// Shows a frame from the video output.
    func show(_ frame: VideoFrame) {
        texture = frame.texture
        duration = frame.duration
        currentTime = min(currentTime, frame.duration)
        if currentTime >= frame.duration { isPlaying = false }
        if !hasSize {
            isSizingToVideo = true
            size = frame.size
            isSizingToVideo = false
        }
    }
}

/// Where a video node is in its video this frame.
nonisolated public struct VideoPlayback: Hashable, Sendable {
    /// Identifies the node across frames.
    public var id: ObjectIdentifier
    public var fileName: String
    /// Seconds into the video.
    public var time: Double
    /// Whether the time is advancing: the node is playing, and neither it nor an ancestor is
    /// paused.
    public var isPlaying: Bool
    /// How fast the time advances: the product of the node's speed and its ancestors'.
    public var rate: Float

    public init(id: ObjectIdentifier, fileName: String, time: Double, isPlaying: Bool = false, rate: Float = 1) {
        self.id = id
        self.fileName = fileName
        self.time = time
        self.isPlaying = isPlaying
        self.rate = rate
    }
}

/// The frame a video output shows for a video node.
nonisolated public struct VideoFrame: Hashable, Sendable {
    public var texture: Texture
    /// The video's display size in points, which can differ from the texture's pixel size.
    public var size: Vector2
    /// The video's length in seconds.
    public var duration: Double

    public init(texture: Texture, size: Vector2, duration: Double) {
        self.texture = texture
        self.size = size
        self.duration = duration
    }
}

/// Shows a scene's video nodes. The scene calls it at the end of each frame with every video
/// node in its tree; a node missing from the list has left the scene, and its video can close.
public protocol SceneVideoOutput: AnyObject {

    /// The frame to show for each video, by ``VideoPlayback/id``; a video missing from the
    /// result shows nothing new.
    func update(_ videos: [VideoPlayback]) -> [ObjectIdentifier: VideoFrame]
}

extension Scene {

    /// Gives the scene's video nodes their frames from ``videoOutput``.
    @export(interface)
    func updateVideo() {
        guard let videoOutput else { return }
        var nodes: [ObjectIdentifier: VideoNode] = [:]
        var videos: [VideoPlayback] = []
        enumerateDescendants { node, _ in
            guard let video = node as? VideoNode else { return }
            let id = ObjectIdentifier(video)
            nodes[id] = video
            var isPaused = false
            var rate: Float = 1
            var ancestor: Node? = video
            while let current = ancestor {
                isPaused = isPaused || current.isPaused
                rate *= current.speed
                ancestor = current.parent
            }
            videos.append(VideoPlayback(id: id, fileName: video.fileName, time: video.currentTime,
                isPlaying: video.isPlaying && !isPaused && rate > 0, rate: rate))
        }
        for (id, frame) in videoOutput.update(videos) {
            nodes[id]?.show(frame)
        }
    }
}

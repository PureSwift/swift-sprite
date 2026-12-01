//
//  VideoNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct VideoNodeTests {

    /// Records what the scene asks for, and answers with a frame for each video.
    final class RecordingOutput: SceneVideoOutput {
        var frames: [[VideoPlayback]] = []
        var size: Vector2 = [64, 48]
        var duration = 1.0
        func update(_ videos: [VideoPlayback]) -> [ObjectIdentifier: VideoFrame] {
            frames.append(videos)
            let texture = Texture(id: TextureID(rawValue: 7), textureSize: size)
            return Dictionary(uniqueKeysWithValues: videos.map {
                ($0.id, VideoFrame(texture: texture, size: size, duration: duration))
            })
        }
        var last: [VideoPlayback] { frames.last ?? [] }
    }

    func makeScene() -> (Scene, RecordingOutput) {
        let scene = Scene(size: [800, 600])
        let output = RecordingOutput()
        scene.videoOutput = output
        return (scene, output)
    }

    func step(_ scene: Scene, seconds: Double = 0.1, frames: Int = 1) {
        for _ in 0 ..< frames { scene.advance(by: .seconds(seconds)) }
    }

    @Test func showsTheFirstFrameAtTheVideosSize() {
        let (scene, output) = makeScene()
        let video = VideoNode(fileNamed: "intro.mp4")
        scene.addChild(video)
        #expect(video.size == .zero)
        #expect(scene.makeFrame(viewportSize: [800, 600]).vertices.isEmpty)
        step(scene)
        #expect(output.last == [VideoPlayback(id: ObjectIdentifier(video), fileName: "intro.mp4", time: 0)])
        #expect(video.size == [64, 48])
        #expect(video.duration == 1)
        #expect(scene.makeFrame(viewportSize: [800, 600]).vertices.count == 4)
    }

    @Test func keepsASizeItWasGiven() {
        let (scene, _) = makeScene()
        let video = VideoNode(fileNamed: "intro.mp4")
        video.size = [20, 30]
        scene.addChild(video)
        step(scene)
        #expect(video.size == [20, 30])
    }

    @Test func drawsNothingWithoutAFrame() {
        let scene = Scene(size: [800, 600])
        let video = VideoNode(fileNamed: "intro.mp4")
        video.size = [20, 30]
        scene.addChild(video)
        step(scene)
        #expect(scene.makeFrame(viewportSize: [800, 600]).vertices.isEmpty)
    }

    @Test func playsWithTheScenesTime() {
        let (scene, output) = makeScene()
        let video = VideoNode(fileNamed: "intro.mp4")
        scene.addChild(video)
        step(scene, frames: 2)
        #expect(video.currentTime == 0)
        video.play()
        step(scene, frames: 3)
        #expect(abs(video.currentTime - 0.3) < 1e-9)
        #expect(abs((output.last.first?.time ?? 0) - 0.3) < 1e-9)
        video.pause()
        step(scene, frames: 3)
        #expect(abs(video.currentTime - 0.3) < 1e-9)
    }

    @Test func followsInheritedPauseAndSpeed() {
        let (scene, _) = makeScene()
        let parent = Node()
        let video = VideoNode(fileNamed: "intro.mp4")
        parent.addChild(video)
        scene.addChild(parent)
        video.play()
        parent.speed = 2
        step(scene)
        #expect(abs(video.currentTime - 0.2) < 1e-9)
        parent.isPaused = true
        step(scene)
        #expect(abs(video.currentTime - 0.2) < 1e-9)
    }

    @Test func tellsTheOutputWhetherAndHowFastItPlays() {
        let (scene, output) = makeScene()
        let parent = Node()
        let video = VideoNode(fileNamed: "intro.mp4")
        parent.addChild(video)
        scene.addChild(parent)
        step(scene)
        #expect(output.last.first.map { !$0.isPlaying && $0.rate == 1 } == true)
        video.play()
        parent.speed = 2
        video.speed = 0.75
        step(scene)
        #expect(output.last.first.map { $0.isPlaying && $0.rate == 1.5 } == true)
        parent.isPaused = true
        step(scene)
        #expect(output.last.first?.isPlaying == false)
        parent.isPaused = false
        parent.speed = 0
        step(scene)
        #expect(output.last.first?.isPlaying == false)
    }

    @Test func holdsTheLastFrameAndPlaysAgainFromTheStart() {
        let (scene, _) = makeScene()
        let video = VideoNode(fileNamed: "intro.mp4")
        scene.addChild(video)
        video.play()
        step(scene, seconds: 0.4, frames: 4)
        #expect(video.currentTime == 1)
        #expect(!video.isPlaying)
        video.play()
        #expect(video.currentTime == 0)
        #expect(video.isPlaying)
    }

    @Test func seeksWithinTheVideo() {
        let (scene, output) = makeScene()
        let video = VideoNode(fileNamed: "intro.mp4")
        scene.addChild(video)
        step(scene)
        video.currentTime = 0.5
        step(scene)
        #expect(output.last.first?.time == 0.5)
        video.currentTime = 4
        #expect(video.currentTime == 1)
    }

    @Test func leavesTheOutputWhenRemoved() {
        let (scene, output) = makeScene()
        let video = VideoNode(fileNamed: "intro.mp4")
        scene.addChild(video)
        step(scene)
        video.removeFromParent()
        step(scene)
        #expect(output.last.isEmpty)
    }
}

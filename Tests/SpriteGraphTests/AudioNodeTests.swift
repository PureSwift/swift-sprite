//
//  AudioNodeTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct AudioNodeTests {

    /// Records what the scene asks for, and reports finished voices on request.
    final class RecordingOutput: SceneAudioOutput {
        var frames: [[AudioVoice]] = []
        var finished: Set<ObjectIdentifier> = []
        func update(_ voices: [AudioVoice]) { frames.append(voices) }
        func hasFinished(_ voice: AudioVoice) -> Bool { finished.contains(voice.id) }
        var last: [AudioVoice] { frames.last ?? [] }
    }

    func makeScene() -> (Scene, RecordingOutput) {
        let scene = Scene(size: [800, 600])
        let output = RecordingOutput()
        scene.audioOutput = output
        return (scene, output)
    }

    func step(_ scene: Scene, frames: Int = 1) {
        for _ in 0 ..< frames { scene.advance(by: .seconds(1.0 / 60)) }
    }

    @Test func loopingSoundsStartOnTheirOwn() throws {
        let (scene, output) = makeScene()
        let music = AudioNode(fileNamed: "music.mp3")
        let alarm = AudioNode(fileNamed: "alarm.wav")
        alarm.autoplayLooped = false
        scene.addChild(music)
        scene.addChild(alarm)
        step(scene)
        let voices = output.last
        #expect(voices.count == 2)
        let musicVoice = try #require(voices.first { $0.fileName == "music.mp3" })
        #expect(musicVoice.state == .playing && musicVoice.loops && musicVoice.startCount == 1)
        #expect(musicVoice.gain == 1 && musicVoice.pan == 0 && musicVoice.playbackRate == 1)
        #expect(voices.first { $0.fileName == "alarm.wav" }?.state == .stopped)
        // Stopped by hand, a looping sound doesn't restart on its own.
        music.stop()
        step(scene)
        #expect(output.last.first { $0.fileName == "music.mp3" }?.state == .stopped)
    }

    @Test func actionsControlPlaybackAndMix() throws {
        let (scene, output) = makeScene()
        let alarm = AudioNode(fileNamed: "alarm.wav")
        alarm.autoplayLooped = false
        scene.addChild(alarm)
        alarm.run(.sequence([.play(), .wait(for: .seconds(0.1)), .pause(), .wait(for: .seconds(0.1)), .play(),
            .wait(for: .seconds(0.1)), .stop(), .play()]))
        var states: [AudioNode.State] = []
        var starts: [Int] = []
        for _ in 0 ..< 24 {
            step(scene)
            states.append(output.last[0].state)
            starts.append(output.last[0].startCount)
        }
        #expect(states.first == .playing && states.contains(.paused) && states.last == .playing)
        // Resuming continues the same start; stopping and playing again starts anew.
        #expect(starts.first == 1 && starts.last == 2)

        alarm.run(.group([.changeVolume(to: 0.5, duration: .seconds(1)), .stereoPan(by: -0.5, duration: .seconds(1)),
            .changePlaybackRate(to: 2, duration: .seconds(1))]))
        step(scene, frames: 30)
        let halfway = output.last[0]
        #expect(abs(halfway.gain - 0.75) < 0.02 && abs(halfway.pan + 0.25) < 0.02 && abs(halfway.playbackRate - 1.5) < 0.02)
        step(scene, frames: 31)
        let done = output.last[0]
        #expect(done.gain == 0.5 && abs(done.pan + 0.5) < 0.0001 && done.playbackRate == 2)
    }

    @Test func positionRelativeToTheListenerSetsPanAndVolume() throws {
        let (scene, output) = makeScene()
        let listener = Node()
        listener.position = [400, 300]
        scene.addChild(listener)
        func source(at position: Vector2, positional: Bool = true) -> AudioNode {
            let node = AudioNode(fileNamed: "hum.wav")
            node.position = position
            node.isPositional = positional
            scene.addChild(node)
            return node
        }
        let near = source(at: [500, 300])
        let right = source(at: [800, 300])
        let far = source(at: [400, 700])
        let flat = source(at: [800, 300], positional: false)
        step(scene)
        // Without a listener, nothing is positional.
        #expect(output.last.allSatisfy { $0.gain == 1 && $0.pan == 0 })
        scene.listener = listener
        step(scene)
        func voice(_ node: AudioNode) throws -> AudioVoice { try #require(output.last.first { $0.id == ObjectIdentifier(node) }) }
        // Within the reference distance (200) at full volume; panned by half the scene's width.
        #expect(try voice(near).gain == 1 && abs(voice(near).pan - 0.25) < 0.0001)
        #expect(try voice(right).gain == 0.5 && voice(right).pan == 1)
        #expect(try voice(far).gain == 0.5 && voice(far).pan == 0)
        #expect(try voice(flat).gain == 1 && voice(flat).pan == 0)
    }

    @Test func nodesLeavingTheSceneOrFinishingStop() throws {
        let (scene, output) = makeScene()
        let once = AudioNode(fileNamed: "chime.wav")
        once.autoplayLooped = false
        let loop = AudioNode(fileNamed: "loop.wav")
        scene.addChild(once)
        scene.addChild(loop)
        once.play()
        step(scene)
        #expect(output.last.count == 2)
        output.finished = [ObjectIdentifier(once), ObjectIdentifier(loop)]
        step(scene)
        // A sound played once stops when the output says it finished; looping sounds don't.
        #expect(once.state == .stopped && loop.state == .playing)
        loop.removeFromParent()
        step(scene)
        #expect(output.last.map(\.fileName) == ["chime.wav"])
    }
}

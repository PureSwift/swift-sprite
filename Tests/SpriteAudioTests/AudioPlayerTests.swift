import Foundation
import Testing
import SpriteGraph
@testable import SpriteAudio

/// `Fixtures/beep.wav` is a tenth of a second of 440 Hz, generated for these tests.
@Suite(.serialized) struct AudioPlayerTests {

    static let beep = Bundle.module.url(forResource: "beep", withExtension: "wav", subdirectory: "Fixtures")!.path

    init() {
        // A device that discards samples, so tests run without audio hardware.
        setenv("SDL_AUDIO_DRIVER", "dummy", 1)
    }

    @MainActor @Test func playsDecodedSounds() throws {
        let player = try AudioPlayer()
        let sound = try player.sound(contentsOfFile: Self.beep)
        #expect(try player.sound(contentsOfFile: Self.beep) === sound)
        // Plays overlap rather than restart.
        try player.play(sound)
        try player.play(sound)
    }

    @MainActor @Test func rejectsFilesItCannotDecode() throws {
        let player = try AudioPlayer()
        #expect(throws: (any Error).self) { try player.sound(contentsOfFile: "/nonexistent/beep.wav") }
        let text = URL(fileURLWithPath: #filePath).path
        #expect(throws: (any Error).self) { try player.sound(contentsOfFile: text) }
    }

    @MainActor @Test func scenePlayerDrivesOneTrackPerNode() async throws {
        let player = try AudioPlayer()
        var lookups: [String] = []
        let scenePlayer = SceneAudioPlayer(player: player) { name in
            lookups.append(name)
            return name == "beep.wav" ? Self.beep : nil
        }
        let node = AudioNode(fileNamed: "beep.wav")
        var voice = AudioVoice(id: ObjectIdentifier(node), fileName: "beep.wav", state: .playing, startCount: 1,
            loops: true, gain: 0.5, pan: -0.5, playbackRate: 1)
        scenePlayer.update([voice])
        #expect(scenePlayer.trackState(of: voice.id).map { $0.playing && !$0.paused } == true)
        voice.state = .paused
        scenePlayer.update([voice])
        #expect(scenePlayer.trackState(of: voice.id).map { $0.paused } == true)
        voice.state = .playing
        scenePlayer.update([voice])
        #expect(scenePlayer.trackState(of: voice.id).map { $0.playing && !$0.paused } == true)
        voice.state = .stopped
        scenePlayer.update([voice])
        #expect(scenePlayer.trackState(of: voice.id).map { !$0.playing } == true)

        // A sound played once finishes; one that isn't found is skipped, asked for once.
        let other = AudioNode(fileNamed: "missing.wav")
        let missing = AudioVoice(id: ObjectIdentifier(other), fileName: "missing.wav", state: .playing,
            startCount: 1, loops: false, gain: 1, pan: 0, playbackRate: 1)
        voice.state = .playing
        voice.startCount = 2
        voice.loops = false
        scenePlayer.update([voice, missing])
        scenePlayer.update([voice, missing])
        #expect(scenePlayer.trackState(of: missing.id) == nil)
        #expect(lookups == ["beep.wav", "missing.wav"])
        let deadline = ContinuousClock.now + .seconds(2)
        while !scenePlayer.hasFinished(voice), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        #expect(scenePlayer.hasFinished(voice))
        // A node gone from the list loses its track.
        scenePlayer.update([])
        #expect(scenePlayer.trackState(of: voice.id) == nil)
    }
}

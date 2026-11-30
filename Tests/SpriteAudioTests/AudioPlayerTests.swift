import Foundation
import Testing
import SpriteAudio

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
}

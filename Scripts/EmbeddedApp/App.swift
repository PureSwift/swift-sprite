import SpriteCore
import SpriteGraph
import SpritePhysics

// An app that runs: it makes nodes as an app does, outside SpriteGraph, and checks what
// SpriteGraph's own code does with them. Linking alone doesn't show that an app's copy of a
// class's metadata lost the methods SpriteGraph calls, or that a cast in SpriteGraph doesn't
// recognize the app's nodes. Scripts/build-embedded.sh runs it on Linux.

final class Game: Scene {
    var updates = 0
    override func update(_ deltaTime: Duration) { updates += 1 }
}

final class Output: SceneAudioOutput {
    var files: [String] = []
    func update(_ voices: [AudioVoice]) {
        files = []
        for voice in voices { files.append(voice.fileName) }
    }
    func hasFinished(_ voice: AudioVoice) -> Bool { false }
}

@main struct EmbeddedApp {

    static func check(_ condition: Bool, _ what: String) {
        // An -Osize trap doesn't say why.
        if !condition {
            print("an Embedded app: " + what)
            fatalError()
        }
    }

    static func main() {
        let game = Game(size: [100, 100])
        let layer = Node()
        game.addChild(layer)
        let sprite = Sprite(color: .red, size: [10, 10])
        layer.addChild(sprite)
        let body = PhysicsBody(circleOfRadius: 5)
        body.affectedByGravity = false
        sprite.physicsBody = body
        let output = Output()
        game.audioOutput = output
        let sound = AudioNode(fileNamed: "theme.wav")
        sound.isPositional = false
        game.addChild(sound)

        game.moveToView(ofSize: [100, 100])
        game.advance(by: .milliseconds(16))
        check(game.updates == 1, "its scene subclass isn't updated")
        check(body.node === sprite, "a body doesn't find its node")
        check(output.files == ["theme.wav"], "the scene doesn't find its audio node")
        let frame = game.makeFrame(viewportSize: [100, 100])
        check(frame.vertices.count == 4, "its sprite in its node doesn't draw")
        print("an Embedded app runs")
    }
}

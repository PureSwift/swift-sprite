//
//  ScenePresenterTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

/// What a view does around a scene, with the presentation order recorded from SpriteKit's
/// `SKView.presentScene(_:)` and `presentScene(_:transition:)` on macOS.
@MainActor @Suite struct ScenePresenterTests {

    final class Log {
        var events = [String]()
    }

    /// Draws nothing; writes what it's asked to do in the log.
    final class Backend: SpriteRenderBackend {
        var drawableSize: Vector2 = [200, 100]
        let log: Log
        var renders = [(frame: SpriteFrame, clearColor: Color)]()
        var textures = 0
        var destroyed = 0
        init(log: Log) { self.log = log }
        func makeTexture(_ pixels: PixelBuffer, filtering: TextureFiltering) throws -> Texture {
            Texture(id: TextureID(rawValue: 1), textureSize: pixels.size)
        }
        func updateTexture(_ texture: Texture, with pixels: PixelBuffer) throws { }
        func destroyTexture(_ texture: Texture) { destroyed += 1 }
        func render(_ frame: SpriteFrame, clearColor: Color) throws {
            log.events.append("render")
            renders.append((frame, clearColor))
        }
        func makeTexture(rendering frame: SpriteFrame, size: Vector2, clearColor: Color) throws -> Texture {
            textures += 1
            return Texture(id: TextureID(rawValue: UInt32(textures)), textureSize: size)
        }
    }

    final class LoggedScene: Scene {
        let tag: String
        let log: Log
        init(_ tag: String, log: Log, size: Vector2 = [50, 50]) {
            self.tag = tag
            self.log = log
            super.init(size: size)
        }
        override func update(_ deltaTime: Duration) { log.events.append("\(tag).update") }
        override func didEvaluateActions() { log.events.append("\(tag).didEvaluateActions") }
        override func didSimulatePhysics() { log.events.append("\(tag).didSimulatePhysics") }
        override func didApplyConstraints() { log.events.append("\(tag).didApplyConstraints") }
        override func didFinishUpdate() { log.events.append("\(tag).didFinishUpdate") }
        override func didMove(toViewOfSize size: Vector2) { log.events.append("\(tag).didMove") }
        override func willMoveFromView() { log.events.append("\(tag).willMove") }
    }

    private func make() -> (ScenePresenter, Backend, Log) {
        let log = Log()
        let backend = Backend(log: log)
        return (ScenePresenter(backend: backend), backend, log)
    }

    @Test func framesRunInSpriteKitsOrder() throws {
        let (presenter, _, log) = make()
        let scene = LoggedScene("A", log: log)
        presenter.presentScene(scene)
        log.events = []
        try presenter.renderFrame(atTime: 0)
        try presenter.renderFrame(atTime: 1.0 / 60)
        let frame = ["A.update", "A.didEvaluateActions", "A.didSimulatePhysics", "A.didApplyConstraints",
                     "A.didFinishUpdate", "render"]
        #expect(log.events == frame + frame)
    }

    @Test func actionsRunBetweenUpdateAndDidEvaluateActions() throws {
        let (presenter, _, log) = make()
        let scene = LoggedScene("A", log: log)
        let node = Node()
        scene.addChild(node)
        node.run(.move(to: [10, 0], duration: .seconds(1)))
        presenter.presentScene(scene)
        try presenter.renderFrame(atTime: 0)
        try presenter.renderFrame(atTime: 0.5)
        #expect(abs(node.position.x - 5) < 1e-3)
    }

    @Test func presentingOrdersWillMoveBeforeDidMove() {
        // Measured: present A, then B -> A.didMove, A.willMove, B.didMove.
        let (presenter, _, log) = make()
        let a = LoggedScene("A", log: log), b = LoggedScene("B", log: log)
        presenter.presentScene(a)
        presenter.presentScene(b)
        #expect(log.events == ["A.didMove", "A.willMove", "B.didMove"])
        #expect(presenter.scene === b)
        // Measured: presenting the shown scene again moves it out and in.
        log.events = []
        presenter.presentScene(b)
        #expect(log.events == ["B.willMove", "B.didMove"])
        // Measured: presenting nil moves the scene out and shows nothing.
        log.events = []
        presenter.presentScene(nil)
        #expect(log.events == ["B.willMove"])
        #expect(presenter.scene == nil)
    }

    @Test func transitionMovesInAtOnceAndOutAtTheEnd() throws {
        // Measured: with a transition the new scene gets didMove at once, the shown scene stays
        // shown and its willMove waits.
        let (presenter, _, log) = make()
        let a = LoggedScene("A", log: log), b = LoggedScene("B", log: log)
        presenter.presentScene(a)
        log.events = []
        presenter.presentScene(b, transition: .crossFade(duration: 1))
        #expect(log.events == ["B.didMove"])
        #expect(presenter.scene === a)
        #expect(presenter.isTransitioning)
        try presenter.renderFrame(atTime: 0)
        try presenter.renderFrame(atTime: 1.5)
        #expect(log.events.filter { $0.hasSuffix("willMove") } == ["A.willMove"])
        #expect(presenter.scene === b)
        #expect(!presenter.isTransitioning)
    }

    @Test func presentingOverATransitionDropsItWithoutWillMove() {
        // Measured: B shown, C presented with a fade, then A -> B.willMove, A.didMove; C never
        // gets willMove.
        let (presenter, _, log) = make()
        let a = LoggedScene("A", log: log), b = LoggedScene("B", log: log), c = LoggedScene("C", log: log)
        presenter.presentScene(b)
        presenter.presentScene(c, transition: .fade(duration: 1))
        log.events = []
        presenter.presentScene(a)
        #expect(log.events == ["B.willMove", "A.didMove"])
        #expect(presenter.scene === a)
        #expect(!presenter.isTransitioning)
    }

    @Test func resizeFillSceneTakesTheViewSizeBeforeDidMove() {
        // Measured: a resizeFill scene was 200 x 100 in didMove of a 200 x 100 view.
        let (presenter, _, _) = make()
        final class Sized: Scene {
            var sizeInDidMove: Vector2?
            override func didMove(toViewOfSize size: Vector2) { sizeInDidMove = self.size }
        }
        let scene = Sized(size: [50, 50])
        scene.scaleMode = .resizeFill
        presenter.presentScene(scene)
        #expect(scene.sizeInDidMove == [200, 100])
    }

    @Test func aPausedPresenterStillDrawsButDoesNotAdvance() throws {
        let (presenter, backend, log) = make()
        let scene = LoggedScene("A", log: log)
        presenter.presentScene(scene)
        presenter.isPaused = true
        log.events = []
        try presenter.renderFrame(atTime: 0)
        try presenter.renderFrame(atTime: 1)
        #expect(log.events == ["render", "render"])
        #expect(backend.renders.count == 2)
        // Unpausing doesn't catch up on the paused time.
        presenter.isPaused = false
        let node = Node()
        scene.addChild(node)
        node.run(.move(to: [10, 0], duration: .seconds(1)))
        try presenter.renderFrame(atTime: 1 + 1.0 / 60)
        #expect(node.position.x < 1)
    }

    @Test func preferredFrameRateSkipsEarlyCalls() throws {
        let (presenter, _, log) = make()
        presenter.presentScene(LoggedScene("A", log: log))
        presenter.preferredFramesPerSecond = 10
        #expect(try presenter.renderFrame(atTime: 0))
        #expect(try !presenter.renderFrame(atTime: 0.05))
        #expect(try presenter.renderFrame(atTime: 0.1))
        #expect(try !presenter.renderFrame(atTime: 0.15))
        #expect(try presenter.renderFrame(atTime: 0.2))
        #expect(presenter.currentTime == 0.2)
        #expect(log.events.filter { $0 == "render" }.count == 3)
    }

    @Test func transitionScenesAreHeldWhilePaused() throws {
        let (presenter, backend, log) = make()
        let a = LoggedScene("A", log: log), b = LoggedScene("B", log: log)
        presenter.presentScene(a)
        presenter.presentScene(b, transition: .crossFade(duration: 1))
        log.events = []
        try presenter.renderFrame(atTime: 0)
        try presenter.renderFrame(atTime: 0.5)
        // Both scenes are paused by default, so neither runs; the frame blends their images.
        #expect(log.events == ["render", "render"])
        #expect(backend.textures == 4)
        #expect(backend.destroyed == 4)
    }

    @Test func unpausedTransitionScenesAdvance() throws {
        let (presenter, _, log) = make()
        let a = LoggedScene("A", log: log), b = LoggedScene("B", log: log)
        presenter.presentScene(a)
        var transition = Transition.crossFade(duration: 1)
        transition.pausesOutgoingScene = false
        transition.pausesIncomingScene = false
        presenter.presentScene(b, transition: transition)
        log.events = []
        try presenter.renderFrame(atTime: 0)
        #expect(log.events.contains("A.update") && log.events.contains("B.update"))
    }

    @Test func aTransitionFromNothingEnds() throws {
        let (presenter, _, log) = make()
        let b = LoggedScene("B", log: log)
        presenter.presentScene(b, transition: .doorway(duration: 0.5))
        try presenter.renderFrame(atTime: 0)
        try presenter.renderFrame(atTime: 1)
        #expect(presenter.scene === b)
    }

    @Test func hitTestUsesTheShownSceneAndView() throws {
        let (presenter, _, log) = make()
        let scene = LoggedScene("A", log: log, size: [100, 50])
        scene.scaleMode = .fill
        let node = Sprite(color: .red, size: [10, 10])
        node.position = [50, 25]
        node.isUserInteractionEnabled = true
        scene.addChild(node)
        presenter.presentScene(scene)
        // A 200 x 100 view shows the scene at twice its size.
        #expect(presenter.hitTest(atViewPoint: [100, 50]) === node)
        #expect(presenter.hitTest(atViewPoint: [10, 10]) === scene)
    }
}

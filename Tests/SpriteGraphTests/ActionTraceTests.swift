//
//  ActionTraceTests.swift
//  SpriteGraphTests
//

import Testing
import SpriteCore
@testable import SpriteGraph

@MainActor @Suite struct ActionTraceTests {

    @Test func leafActionsNameTheirKindAndDuration() {
        #expect(Action.move(by: [1, 0], duration: .seconds(2)).description == "move 2.0s")
        #expect(Action.fadeOut(duration: .seconds(0.5)).description == "fade 0.5s")
        #expect(Action.hide.description == "hide")
        #expect(Action.unhide.description == "unhide")
        #expect(Action.run { _ in }.description == "block")
        #expect(Action.removeFromParent().description == "remove")
    }

    @Test func compositesListTheirChildren() {
        let action = Action.sequence([
            .wait(for: .seconds(1)),
            .group([.scale(to: 2, duration: .seconds(1)), .hide]),
            .repeat(.rotate(by: 1, duration: .seconds(1)), count: 3),
            .repeatForever(.run { _ in }),
        ])
        #expect(action.description == "sequence [wait 1.0s, group [scale 1.0s, hide], repeat 3 (rotate 1.0s), forever (block)]")
    }

    @Test func runningWithTracingOffStillQueuesTheAction() {
        let node = Node()
        node.run(.wait(for: .seconds(1)), withKey: "idle")
        #expect(node.action(forKey: "idle") != nil)
    }
}

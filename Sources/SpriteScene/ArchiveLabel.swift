//
//  ArchiveLabel.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph

/// A label's archived `NSAttributedString`: its text in runs of font, color, kerning and
/// paragraph style.
nonisolated package struct ArchiveAttributedText: Equatable, Sendable {

    nonisolated package struct Run: Equatable, Sendable {
        package var text: String
        /// The PostScript name of the run's font.
        package var fontName: String
        package var fontSize: Float
        package var color: Color
        package var kern: Float
        package var alignment: Label.HorizontalAlignment?
        package var lineSpacing: Float

        package init(text: String, fontName: String, fontSize: Float, color: Color, kern: Float,
                     alignment: Label.HorizontalAlignment?, lineSpacing: Float) {
            self.text = text
            self.fontName = fontName
            self.fontSize = fontSize
            self.color = color
            self.kern = kern
            self.alignment = alignment
            self.lineSpacing = lineSpacing
        }
    }

    package var runs: [Run]

    /// Attributes the label doesn't draw, by name.
    package var ignoredAttributes: [String]

    /// Named system colors, drawn with the components the archive keeps for them: the system's
    /// own vary with its appearance.
    package var systemColors: [String]

    /// Text without a font draws in Helvetica at 12 points, and without a color in black.
    package static let defaultFont = (name: "Helvetica", size: Float(12))

    package init(runs: [Run], ignoredAttributes: [String] = [], systemColors: [String] = []) {
        self.runs = runs
        self.ignoredAttributes = ignoredAttributes
        self.systemColors = systemColors
    }
}

/// An archived `SKLightNode`'s settings.
nonisolated package struct ArchiveLight: Equatable, Sendable {
    package var isEnabled: Bool
    package var lightColor: Color
    package var ambientColor: Color
    package var shadowColor: Color
    package var falloff: Float
    package var categoryBitMask: UInt32

    package init(isEnabled: Bool, lightColor: Color, ambientColor: Color, shadowColor: Color, falloff: Float,
                 categoryBitMask: UInt32) {
        self.isEnabled = isEnabled
        self.lightColor = lightColor
        self.ambientColor = ambientColor
        self.shadowColor = shadowColor
        self.falloff = falloff
        self.categoryBitMask = categoryBitMask
    }
}

extension ArchiveLight {

    package func apply(to light: LightNode) {
        light.isEnabled = isEnabled
        light.lightColor = lightColor
        light.ambientColor = ambientColor
        light.shadowColor = shadowColor
        light.falloff = falloff
        light.categoryBitMask = categoryBitMask
    }
}

/// An archived texture: what it names, and the part of it a node draws.
nonisolated public struct ArchiveTexture: Equatable, Sendable {
    /// What the texture names.
    public var reference: SpriteKitSceneArchive.TextureReference
    /// The part of it that is drawn, in unit coordinates.
    public var rect: Rect

    public init(reference: SpriteKitSceneArchive.TextureReference, rect: Rect) {
        self.reference = reference
        self.rect = rect
    }
}

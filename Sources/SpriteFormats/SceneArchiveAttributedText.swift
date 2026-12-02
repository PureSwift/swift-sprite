import Foundation
import SpriteCore
import SpriteGraph

/// A label's archived `NSAttributedString`: its text in runs of font, color, kerning and
/// paragraph style.
struct ArchiveAttributedText: Sendable {

    struct Run: Sendable {
        var text: String
        /// The PostScript name of the run's font.
        var fontName: String
        var fontSize: Float
        var color: Color
        var kern: Float
        var alignment: Label.HorizontalAlignment?
        var lineSpacing: Float
    }

    var runs: [Run]

    /// Attributes the label doesn't draw, by name.
    var ignoredAttributes: [String]

    /// Named system colors, drawn with the components the archive keeps for them: the system's
    /// own vary with its appearance.
    var systemColors: [String]

    /// Text without a font draws in Helvetica at 12 points, and without a color in black.
    static let defaultFont = (name: "Helvetica", size: Float(12))

    init(_ value: PropertyValue, graph: KeyedArchive) throws {
        let fields = try graph.dictionary(value)
        guard try graph.className(fields).hasSuffix("AttributedString") else {
            throw SceneArchiveError.unsupported("Attributed text class")
        }
        let text = try Self.string(fields["NSString"], graph: graph)
        // One attribute dictionary for all the text, or a list of them with the lengths, in
        // UTF-16 units, and indices of its runs.
        let dictionaries: [[String: PropertyValue]]
        var spans: [(length: Int, attributes: Int)] = []
        if try graph.isNull(fields["NSAttributeInfo"]) {
            dictionaries = [try Self.dictionary(fields["NSAttributes"], graph: graph)]
            spans = [(text.utf16.count, 0)]
        } else {
            dictionaries = try graph.array(fields["NSAttributes"]).map { try Self.dictionary($0, graph: graph) }
            let info = try graph.dictionary(fields["NSAttributeInfo"])
            guard case let .data(data) = try graph.resolve(info["NS.data"]) else {
                throw SceneArchiveError.invalid("Attributed text run information")
            }
            var numbers: [Int] = []
            var value = 0, shift = 0
            for byte in data {
                guard shift < 56 else { throw SceneArchiveError.invalid("Attributed text run information") }
                value |= Int(byte & 0x7F) << shift
                if byte & 0x80 == 0 {
                    numbers.append(value)
                    value = 0
                    shift = 0
                } else {
                    shift += 7
                }
            }
            guard shift == 0, numbers.count % 2 == 0 else { throw SceneArchiveError.invalid("Attributed text run information") }
            spans = stride(from: 0, to: numbers.count, by: 2).map { (numbers[$0], numbers[$0 + 1]) }
        }
        guard spans.allSatisfy({ $0.attributes < dictionaries.count && $0.length >= 0 }),
              spans.reduce(0, { $0 + $1.length }) == text.utf16.count else {
            throw SceneArchiveError.invalid("Attributed text runs don't cover the text")
        }
        var runs: [Run] = []
        var ignored = Set<String>()
        var systemColors = Set<String>()
        let utf16 = Array(text.utf16)
        var start = 0
        for span in spans {
            let attributes = dictionaries[span.attributes]
            var run = Run(text: String(decoding: utf16[start ..< start + span.length], as: UTF16.self),
                fontName: Self.defaultFont.name, fontSize: Self.defaultFont.size, color: .black, kern: 0,
                alignment: nil, lineSpacing: 0)
            start += span.length
            for (key, value) in attributes {
                switch key {
                case "NSFont":
                    let font = try graph.dictionary(value)
                    guard let name = try graph.string(font["NSName"]), !name.isEmpty else {
                        throw SceneArchiveError.invalid("Attributed text font name")
                    }
                    run.fontName = name
                    run.fontSize = try graph.number(font["NSSize"], default: 12)
                    guard run.fontSize > 0 else { throw SceneArchiveError.invalid("Attributed text font size") }
                case "NSColor":
                    run.color = try Self.color(value, graph: graph)
                    let color = try graph.dictionary(value)
                    if try graph.number(color["NSColorSpace"], default: -1) == 6 {
                        systemColors.insert(try graph.string(color["NSColorName"]) ?? "unnamed")
                    }
                case "NSKern":
                    run.kern = try graph.number(value, default: 0)
                case "NSParagraphStyle":
                    let style = try graph.dictionary(value)
                    // AppKit's values: left, right, center, justified, natural.
                    switch try graph.number(style["NSAlignment"], default: 4) {
                    case 1: run.alignment = .right
                    case 2: run.alignment = .center
                    case 3: run.alignment = nil; ignored.insert("justified alignment")
                    default: run.alignment = nil
                    }
                    run.lineSpacing = try graph.number(style["NSLineSpacing"], default: 0)
                    for other in ["NSMinLineHeight", "NSMaxLineHeight", "NSLineHeightMultiple", "NSParagraphSpacing",
                                  "NSParagraphSpacingBefore", "NSFirstLineHeadIndent", "NSHeadIndent", "NSTailIndent"]
                    where try graph.number(style[other], default: 0) != 0 {
                        ignored.insert(other)
                    }
                default:
                    ignored.insert(key)
                }
            }
            if !run.text.isEmpty { runs.append(run) }
        }
        self.runs = runs
        ignoredAttributes = ignored.sorted()
        self.systemColors = systemColors.sorted()
    }

    private static func string(_ value: PropertyValue?, graph: KeyedArchive) throws -> String {
        let resolved = try graph.resolve(value)
        if let string = resolved.string { return string }
        let fields = try graph.dictionary(resolved)
        guard let string = try graph.string(fields["NS.string"]) else { throw SceneArchiveError.invalid("Attributed text string") }
        return string
    }

    private static func dictionary(_ value: PropertyValue?, graph: KeyedArchive) throws -> [String: PropertyValue] {
        let fields = try graph.dictionary(value)
        let keys = try graph.array(fields["NS.keys"]), objects = try graph.array(fields["NS.objects"])
        guard keys.count == objects.count else { throw SceneArchiveError.invalid("Attributed text attributes") }
        var result: [String: PropertyValue] = [:]
        for (key, object) in zip(keys, objects) {
            guard let name = try graph.string(key) else { throw SceneArchiveError.invalid("Attributed text attribute name") }
            result[name] = object
        }
        return result
    }

    /// An `NSColor`'s components: a catalog color's own color, or the components of a color in a
    /// custom space such as sRGB, or else its RGB or white values.
    static func color(_ value: PropertyValue, graph: KeyedArchive, depth: Int = 0) throws -> Color {
        let fields = try graph.dictionary(value)
        guard try graph.className(fields) == "NSColor", depth < 4 else {
            throw SceneArchiveError.unsupported("Attributed text color class")
        }
        let space = try graph.number(fields["NSColorSpace"], default: -1)
        if space == 6, let nested = fields["NSColor"] {
            return try color(nested, graph: graph, depth: depth + 1)
        }
        func numbers(_ key: String) throws -> [Float]? {
            guard case let .data(data) = try graph.resolve(fields[key]), data.count <= 256,
                  let text = String(data: data, encoding: .utf8) else { return nil }
            let parts = text.trimmingCharacters(in: CharacterSet(charactersIn: "\0")).split(whereSeparator: \.isWhitespace)
            let values = parts.compactMap { Float($0) }
            guard values.count == parts.count, values.allSatisfy({ $0.isFinite }) else {
                throw SceneArchiveError.invalid("Attributed text color components")
            }
            return values.map { min(max($0, 0), 1) }
        }
        let gray = space == 3 || space == 4
        if fields["NSCustomColorSpace"] != nil, let components = try numbers("NSComponents") {
            if gray, components.count == 2 {
                return Color(red: components[0], green: components[0], blue: components[0], alpha: components[1])
            }
            if !gray, components.count == 4 {
                return Color(red: components[0], green: components[1], blue: components[2], alpha: components[3])
            }
        }
        guard let values = try numbers(gray ? "NSWhite" : "NSRGB") else {
            throw SceneArchiveError.unsupported("Attributed text color space")
        }
        let channels = gray ? 1 : 3
        guard values.count == channels || values.count == channels + 1 else {
            throw SceneArchiveError.invalid("Attributed text color components")
        }
        let alpha = values.count > channels ? values[channels] : 1
        return gray ? Color(red: values[0], green: values[0], blue: values[0], alpha: alpha)
            : Color(red: values[0], green: values[1], blue: values[2], alpha: alpha)
    }
}

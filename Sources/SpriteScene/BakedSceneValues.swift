//
//  BakedSceneValues.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph
import SpritePhysics

// The engine's values in baked scene archives.

nonisolated extension BakedSceneWriter {

    mutating func write(_ value: PixelBuffer) {
        write(count: value.width)
        write(count: value.height)
        bytes += value.pixels
    }

    mutating func write(_ path: Path) {
        write(count: path.elements.count)
        for element in path.elements {
            switch element {
            case let .move(point):
                write(UInt8(0))
                write(point)
            case let .line(point):
                write(UInt8(1))
                write(point)
            case let .quadCurve(point, control):
                write(UInt8(2))
                write(point)
                write(control)
            case let .curve(point, control1, control2):
                write(UInt8(3))
                write(point)
                write(control1)
                write(control2)
            case .close:
                write(UInt8(4))
            }
        }
    }

    mutating func write(_ shape: PhysicsShape) {
        switch shape {
        case let .circle(radius, center):
            write(UInt8(0))
            write(radius)
            write(center)
        case let .rectangle(size, center):
            write(UInt8(1))
            write(size)
            write(center)
        case let .polygon(points):
            write(UInt8(2))
            write(vectors: points)
        case let .edge(start, end):
            write(UInt8(3))
            write(start)
            write(end)
        case let .edgeChain(points):
            write(UInt8(4))
            write(vectors: points)
        case let .edgeLoop(points):
            write(UInt8(5))
            write(vectors: points)
        case let .compound(shapes):
            write(UInt8(6))
            write(count: shapes.count)
            for shape in shapes { write(shape) }
        }
    }

    mutating func write(_ region: PhysicsFieldRegion) {
        switch region {
        case .infinite:
            write(UInt8(0))
        case let .circle(radius):
            write(UInt8(1))
            write(radius)
        case let .rectangle(size):
            write(UInt8(2))
            write(size)
        case let .path(path):
            write(UInt8(3))
            write(path)
        case let .inverse(region):
            write(UInt8(4))
            write(region)
        case let .union(a, b):
            write(UInt8(5))
            write(a)
            write(b)
        case let .intersection(a, b):
            write(UInt8(6))
            write(a)
            write(b)
        case let .difference(a, b):
            write(UInt8(7))
            write(a)
            write(b)
        }
    }

    mutating func write<Value>(_ sequence: KeyframeSequence<Value>?, value: (inout Self, Value) -> Void) {
        write(sequence != nil)
        guard let sequence else { return }
        switch sequence.interpolationMode {
        case .linear: write(UInt8(0))
        case .spline: write(UInt8(1))
        case .step: write(UInt8(2))
        }
        switch sequence.repeatMode {
        case .clamp: write(UInt8(0))
        case .loop: write(UInt8(1))
        }
        write(count: sequence.keyframes.count)
        for keyframe in sequence.keyframes {
            write(keyframe.time)
            value(&self, keyframe.value)
        }
    }

    mutating func write(_ grid: WarpGeometryGrid) {
        write(count: grid.columns)
        write(count: grid.rows)
        write(vectors: grid.sourcePositions)
        write(vectors: grid.destinationPositions)
    }

    mutating func write(_ filter: EffectFilter) {
        switch filter {
        case let .gaussianBlur(radius):
            write(UInt8(0))
            write(radius)
        case let .colorControls(saturation, brightness, contrast):
            write(UInt8(1))
            write(saturation)
            write(brightness)
            write(contrast)
        case .colorInvert:
            write(UInt8(2))
        case let .exposureAdjust(ev):
            write(UInt8(3))
            write(ev)
        case let .gammaAdjust(power):
            write(UInt8(4))
            write(power)
        case let .colorMatrix(red, green, blue, alpha, bias):
            write(UInt8(5))
            write(red)
            write(green)
            write(blue)
            write(alpha)
            write(bias)
        }
    }

    mutating func write(_ value: UserDataValue) {
        switch value {
        case let .bool(value):
            write(UInt8(0))
            write(value)
        case let .number(value):
            write(UInt8(1))
            write(value)
        case let .string(value):
            write(UInt8(2))
            write(value)
        case let .color(value):
            write(UInt8(3))
            write(value)
        case let .data(value):
            write(UInt8(4))
            write(count: value.count)
            bytes += value
        case let .array(values):
            write(UInt8(5))
            write(count: values.count)
            for value in values { write(value) }
        case let .dictionary(values):
            write(UInt8(6))
            write(userData: values)
        }
    }

    mutating func write(userData values: [String: UserDataValue]) {
        write(count: values.count)
        for key in values.keys.sorted() {
            write(key)
            write(values[key]!)
        }
    }

    /// A value a shader uniform holds; archives hold textures as ``ArchiveTexture``s instead.
    mutating func write(_ value: ShaderValue) {
        switch value {
        case let .float(value):
            write(UInt8(0))
            write(value)
        case let .vector2(value):
            write(UInt8(1))
            write(value)
        case let .vector3(value):
            write(UInt8(2))
            write(value)
        case let .vector4(value):
            write(UInt8(3))
            write(value)
        case let .matrix2(values):
            write(UInt8(4))
            write(floats: values)
        case let .matrix3(values):
            write(UInt8(5))
            write(floats: values)
        case let .matrix4(values):
            write(UInt8(6))
            write(floats: values)
        case .texture:
            preconditionFailure("Archived shader uniforms hold textures as archive textures")
        }
    }

    mutating func write(_ type: ShaderValueType) {
        switch type {
        case .float: write(UInt8(0))
        case .vector2: write(UInt8(1))
        case .vector3: write(UInt8(2))
        case .vector4: write(UInt8(3))
        case .matrix2: write(UInt8(4))
        case .matrix3: write(UInt8(5))
        case .matrix4: write(UInt8(6))
        case .texture: write(UInt8(7))
        }
    }

    mutating func write(_ range: ConstraintRange) {
        write(range.lowerLimit)
        write(range.upperLimit)
    }

    mutating func write(_ mode: BlendMode) {
        switch mode {
        case .alpha: write(UInt8(0))
        case .add: write(UInt8(1))
        case .multiply: write(UInt8(2))
        case .replace: write(UInt8(3))
        case .screen: write(UInt8(4))
        }
    }

    mutating func write(_ filtering: TextureFiltering) {
        write(UInt8(filtering == .nearest ? 0 : 1))
    }

    mutating func write(_ mode: Action.TimingMode) {
        switch mode {
        case .linear: write(UInt8(0))
        case .easeIn: write(UInt8(1))
        case .easeOut: write(UInt8(2))
        case .easeInEaseOut: write(UInt8(3))
        }
    }

    mutating func write(_ layout: TileMap.Layout) {
        switch layout {
        case .grid: write(UInt8(0))
        case .isometric: write(UInt8(1))
        case .hexagonalFlat: write(UInt8(2))
        case .hexagonalPointy: write(UInt8(3))
        }
    }

    mutating func write(_ alignment: Label.HorizontalAlignment) {
        switch alignment {
        case .left: write(UInt8(0))
        case .center: write(UInt8(1))
        case .right: write(UInt8(2))
        }
    }
}

nonisolated extension BakedSceneReader {

    mutating func readPixelBuffer() throws(SceneArchiveError) -> PixelBuffer {
        let width = try readInt(), height = try readInt()
        guard width <= 16384, height <= 16384, width * height * 4 <= remaining else {
            throw .invalid("Invalid image in a baked scene archive")
        }
        var pixels: [UInt8] = []
        pixels.reserveCapacity(width * height * 4)
        for _ in 0 ..< width * height * 4 { pixels.append(try readUInt8()) }
        return PixelBuffer(width: width, height: height, pixels: pixels)
    }

    mutating func readPath() throws(SceneArchiveError) -> Path {
        var path = Path()
        for _ in 0 ..< (try readCount(elementSize: 1)) {
            switch try readCase(5) {
            case 0: path.move(to: try readVector())
            case 1: path.addLine(to: try readVector())
            case 2:
                let point = try readVector()
                path.addQuadCurve(to: point, control: try readVector())
            case 3:
                let point = try readVector(), control1 = try readVector()
                path.addCurve(to: point, control1: control1, control2: try readVector())
            default: path.closeSubpath()
            }
        }
        return path
    }

    mutating func readPhysicsShape() throws(SceneArchiveError) -> PhysicsShape {
        try nest()
        defer { unnest() }
        switch try readCase(7) {
        case 0:
            let radius = try readFloat()
            return .circle(radius: radius, center: try readVector())
        case 1:
            let size = try readVector()
            return .rectangle(size: size, center: try readVector())
        case 2: return .polygon(try readVectors())
        case 3:
            let start = try readVector()
            return .edge(from: start, to: try readVector())
        case 4: return .edgeChain(try readVectors())
        case 5: return .edgeLoop(try readVectors())
        default:
            var shapes: [PhysicsShape] = []
            for _ in 0 ..< (try readCount(elementSize: 1)) { shapes.append(try readPhysicsShape()) }
            return .compound(shapes)
        }
    }

    mutating func readFieldRegion() throws(SceneArchiveError) -> PhysicsFieldRegion {
        try nest()
        defer { unnest() }
        switch try readCase(8) {
        case 0: return .infinite
        case 1: return .circle(radius: try readFloat())
        case 2: return .rectangle(size: try readVector())
        case 3: return .path(try readPath())
        case 4: return .inverse(try readFieldRegion())
        case 5:
            let a = try readFieldRegion()
            return .union(a, try readFieldRegion())
        case 6:
            let a = try readFieldRegion()
            return .intersection(a, try readFieldRegion())
        default:
            let a = try readFieldRegion()
            return .difference(a, try readFieldRegion())
        }
    }

    mutating func readKeyframes<Value>(
        _ value: (inout Self) throws(SceneArchiveError) -> Value
    ) throws(SceneArchiveError) -> KeyframeSequence<Value>? {
        guard try readBool() else { return nil }
        let interpolation: KeyframeSequence<Value>.InterpolationMode
        switch try readCase(3) {
        case 0: interpolation = .linear
        case 1: interpolation = .spline
        default: interpolation = .step
        }
        let repeating: KeyframeSequence<Value>.RepeatMode = try readCase(2) == 0 ? .clamp : .loop
        let count = try readCount(elementSize: 8)
        guard count > 0 else { throw .invalid("Empty keyframe sequence in a baked scene archive") }
        var keyframes: [KeyframeSequence<Value>.Keyframe] = []
        for _ in 0 ..< count {
            let time = try readFloat()
            keyframes.append(.init(time: time, value: try value(&self)))
        }
        return KeyframeSequence(keyframes, interpolationMode: interpolation, repeatMode: repeating)
    }

    mutating func readWarpGrid() throws(SceneArchiveError) -> WarpGeometryGrid {
        let columns = try readInt(), rows = try readInt()
        let source = try readVectors(), destination = try readVectors()
        guard let grid = WarpGeometryGrid(columns: columns, rows: rows, sourcePositions: source,
                                          destinationPositions: destination) else {
            throw .invalid("Invalid warp grid in a baked scene archive")
        }
        return grid
    }

    mutating func readEffectFilter() throws(SceneArchiveError) -> EffectFilter {
        switch try readCase(6) {
        case 0: return .gaussianBlur(radius: try readFloat())
        case 1:
            let saturation = try readFloat(), brightness = try readFloat()
            return .colorControls(saturation: saturation, brightness: brightness, contrast: try readFloat())
        case 2: return .colorInvert
        case 3: return .exposureAdjust(ev: try readFloat())
        case 4: return .gammaAdjust(power: try readFloat())
        default:
            let red = try readVector4(), green = try readVector4(), blue = try readVector4(), alpha = try readVector4()
            return .colorMatrix(red: red, green: green, blue: blue, alpha: alpha, bias: try readVector4())
        }
    }

    mutating func readUserDataValue() throws(SceneArchiveError) -> UserDataValue {
        try nest()
        defer { unnest() }
        switch try readCase(7) {
        case 0: return .bool(try readBool())
        case 1: return .number(try readDouble())
        case 2: return .string(try readString())
        case 3: return .color(try readColor())
        case 4:
            var data: [UInt8] = []
            for _ in 0 ..< (try readCount(elementSize: 1)) { data.append(try readUInt8()) }
            return .data(data)
        case 5:
            var values: [UserDataValue] = []
            for _ in 0 ..< (try readCount(elementSize: 1)) { values.append(try readUserDataValue()) }
            return .array(values)
        default: return .dictionary(try readUserData())
        }
    }

    mutating func readUserData() throws(SceneArchiveError) -> [String: UserDataValue] {
        var values: [String: UserDataValue] = [:]
        for _ in 0 ..< (try readCount(elementSize: 5)) {
            let key = try readString()
            values[key] = try readUserDataValue()
        }
        return values
    }

    mutating func readShaderValue() throws(SceneArchiveError) -> ShaderValue {
        func matrix(_ count: Int, _ reader: inout Self) throws(SceneArchiveError) -> [Float] {
            let values = try reader.readFloats()
            guard values.count == count else { throw .invalid("Invalid shader matrix in a baked scene archive") }
            return values
        }
        switch try readCase(7) {
        case 0: return .float(try readFloat())
        case 1: return .vector2(try readVector())
        case 2: return .vector3(try readVector3())
        case 3: return .vector4(try readVector4())
        case 4: return .matrix2(try matrix(4, &self))
        case 5: return .matrix3(try matrix(9, &self))
        default: return .matrix4(try matrix(16, &self))
        }
    }

    mutating func readShaderValueType() throws(SceneArchiveError) -> ShaderValueType {
        switch try readCase(8) {
        case 0: .float
        case 1: .vector2
        case 2: .vector3
        case 3: .vector4
        case 4: .matrix2
        case 5: .matrix3
        case 6: .matrix4
        default: .texture
        }
    }

    mutating func readConstraintRange() throws(SceneArchiveError) -> ConstraintRange {
        let lower = try readFloat()
        return ConstraintRange(lowerLimit: lower, upperLimit: try readFloat())
    }

    mutating func readBlendMode() throws(SceneArchiveError) -> BlendMode {
        switch try readCase(5) {
        case 0: .alpha
        case 1: .add
        case 2: .multiply
        case 3: .replace
        default: .screen
        }
    }

    mutating func readFiltering() throws(SceneArchiveError) -> TextureFiltering {
        try readCase(2) == 0 ? .nearest : .linear
    }

    mutating func readTimingMode() throws(SceneArchiveError) -> Action.TimingMode {
        switch try readCase(4) {
        case 0: .linear
        case 1: .easeIn
        case 2: .easeOut
        default: .easeInEaseOut
        }
    }

    mutating func readLayout() throws(SceneArchiveError) -> TileMap.Layout {
        switch try readCase(4) {
        case 0: .grid
        case 1: .isometric
        case 2: .hexagonalFlat
        default: .hexagonalPointy
        }
    }

    mutating func readHorizontalAlignment() throws(SceneArchiveError) -> Label.HorizontalAlignment {
        switch try readCase(3) {
        case 0: .left
        case 1: .center
        default: .right
        }
    }
}

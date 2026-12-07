//
//  BakedSceneFormat.swift
//  SpriteScene
//

import SpriteCore
import SpriteGraph
import SpritePhysics

/// Writes the baked form of scene archives: little-endian, a four-byte magic, a `u16` version and
/// a reserved `u16`, then the archive's values in the order they're declared.
///
/// - A count or an archive object ID is a `u32`.
/// - A string is a `u32` byte count and its UTF-8.
/// - An optional is a `u8`, 0 or 1, then the value when it's 1.
/// - An enum is a `u8` case, then the case's values.
/// - A `Float` is its IEEE bits; a `Double` and a `Duration`'s two halves are 64 bits.
/// - Dictionaries are written in key order, and sets in order, so the bytes are stable.
nonisolated struct BakedSceneWriter {

    static let version: UInt16 = 1

    var bytes: [UInt8] = []

    init(magic: [UInt8]) {
        bytes = magic
        write(Self.version)
        write(UInt16(0))
    }

    mutating func write(_ value: UInt8) { bytes.append(value) }

    mutating func write(_ value: UInt16) {
        bytes.append(UInt8(truncatingIfNeeded: value))
        bytes.append(UInt8(truncatingIfNeeded: value >> 8))
    }

    mutating func write(_ value: UInt32) {
        for shift in stride(from: 0, to: 32, by: 8) { bytes.append(UInt8(truncatingIfNeeded: value >> UInt32(shift))) }
    }

    mutating func write(_ value: UInt64) {
        for shift in stride(from: 0, to: 64, by: 8) { bytes.append(UInt8(truncatingIfNeeded: value >> UInt64(shift))) }
    }

    mutating func write(_ value: Int64) { write(UInt64(bitPattern: value)) }

    mutating func write(_ value: Bool) { write(UInt8(value ? 1 : 0)) }

    mutating func write(_ value: Float) { write(value.bitPattern) }

    mutating func write(_ value: Double) { write(value.bitPattern) }

    /// A count, an index or an archive object ID.
    mutating func write(count value: Int) {
        precondition(value >= 0 && value <= Int(UInt32.max), "Value doesn't fit a baked scene archive")
        write(UInt32(value))
    }

    mutating func write(_ value: String) {
        let utf8 = Array(value.utf8)
        write(count: utf8.count)
        bytes += utf8
    }

    mutating func write(_ value: Vector2) {
        write(value.x)
        write(value.y)
    }

    mutating func write(_ value: SIMD3<Float>) {
        write(value.x)
        write(value.y)
        write(value.z)
    }

    mutating func write(_ value: SIMD4<Float>) {
        write(value.x)
        write(value.y)
        write(value.z)
        write(value.w)
    }

    mutating func write(_ value: Rect) {
        write(value.origin)
        write(value.size)
    }

    mutating func write(_ value: Color) {
        write(value.red)
        write(value.green)
        write(value.blue)
        write(value.alpha)
    }

    mutating func write(_ value: Duration) {
        let components = value.components
        write(components.seconds)
        write(components.attoseconds)
    }

    mutating func write(floats values: [Float]) {
        write(count: values.count)
        for value in values { write(value) }
    }

    mutating func write(vectors values: [Vector2]) {
        write(count: values.count)
        for value in values { write(value) }
    }

    mutating func write(strings values: [String]) {
        write(count: values.count)
        for value in values { write(value) }
    }

    mutating func write(optional value: String?) {
        write(value != nil)
        if let value { write(value) }
    }

    mutating func write(optionalCount value: Int?) {
        write(value != nil)
        if let value { write(count: value) }
    }
}

/// Reads what ``BakedSceneWriter`` wrote, checking each count against the bytes left, so a
/// damaged file fails instead of allocating or reading past its end.
nonisolated struct BakedSceneReader {

    let bytes: [UInt8]
    private(set) var offset: Int
    /// How deeply nested actions, shapes, regions and values are: limited, so a damaged file
    /// can't overflow the stack.
    private var depth = 0

    init(_ bytes: [UInt8], magic: [UInt8]) throws(SceneArchiveError) {
        guard bytes.count >= magic.count + 4, Array(bytes[0 ..< magic.count]) == magic else {
            throw .invalid("Not a baked scene archive")
        }
        self.bytes = bytes
        offset = magic.count
        let version = try readUInt16()
        guard version == BakedSceneWriter.version else {
            throw .unsupported("Baked scene archive version \(version)")
        }
        _ = try readUInt16()
    }

    var remaining: Int { bytes.count - offset }

    func finish() throws(SceneArchiveError) {
        guard offset == bytes.count else { throw .invalid("Trailing bytes after a baked scene archive") }
    }

    mutating func nest() throws(SceneArchiveError) {
        depth += 1
        guard depth <= 64 else { throw .invalid("Baked scene archive nested too deeply") }
    }

    mutating func unnest() { depth -= 1 }

    private mutating func take(_ count: Int) throws(SceneArchiveError) -> ArraySlice<UInt8> {
        guard count <= remaining else { throw .invalid("Truncated baked scene archive") }
        defer { offset += count }
        return bytes[offset ..< offset + count]
    }

    mutating func readUInt8() throws(SceneArchiveError) -> UInt8 {
        try take(1).first!
    }

    mutating func readUInt16() throws(SceneArchiveError) -> UInt16 {
        let part = try take(2)
        return UInt16(part[part.startIndex]) | UInt16(part[part.startIndex + 1]) << 8
    }

    mutating func readUInt32() throws(SceneArchiveError) -> UInt32 {
        var value: UInt32 = 0
        for (index, byte) in try take(4).enumerated() { value |= UInt32(byte) << UInt32(index * 8) }
        return value
    }

    mutating func readUInt64() throws(SceneArchiveError) -> UInt64 {
        var value: UInt64 = 0
        for (index, byte) in try take(8).enumerated() { value |= UInt64(byte) << UInt64(index * 8) }
        return value
    }

    mutating func readInt64() throws(SceneArchiveError) -> Int64 { Int64(bitPattern: try readUInt64()) }

    mutating func readBool() throws(SceneArchiveError) -> Bool {
        switch try readUInt8() {
        case 0: return false
        case 1: return true
        default: throw .invalid("Invalid flag in a baked scene archive")
        }
    }

    mutating func readFloat() throws(SceneArchiveError) -> Float { Float(bitPattern: try readUInt32()) }

    mutating func readDouble() throws(SceneArchiveError) -> Double { Double(bitPattern: try readUInt64()) }

    /// An index or an archive object ID.
    mutating func readInt() throws(SceneArchiveError) -> Int { Int(try readUInt32()) }

    /// A count of elements that take at least `elementSize` bytes each.
    mutating func readCount(elementSize: Int) throws(SceneArchiveError) -> Int {
        let count = Int(try readUInt32())
        guard count <= remaining / max(elementSize, 1) else { throw .invalid("Truncated baked scene archive") }
        return count
    }

    /// A case of an enum with `cases` cases.
    mutating func readCase(_ cases: UInt8) throws(SceneArchiveError) -> UInt8 {
        let value = try readUInt8()
        guard value < cases else { throw .invalid("Unknown case in a baked scene archive") }
        return value
    }

    mutating func readString() throws(SceneArchiveError) -> String {
        let count = try readCount(elementSize: 1)
        return String(decoding: try take(count), as: UTF8.self)
    }

    mutating func readVector() throws(SceneArchiveError) -> Vector2 {
        Vector2(try readFloat(), try readFloat())
    }

    mutating func readVector3() throws(SceneArchiveError) -> SIMD3<Float> {
        SIMD3(try readFloat(), try readFloat(), try readFloat())
    }

    mutating func readVector4() throws(SceneArchiveError) -> SIMD4<Float> {
        SIMD4(try readFloat(), try readFloat(), try readFloat(), try readFloat())
    }

    mutating func readRect() throws(SceneArchiveError) -> Rect {
        let origin = try readVector(), size = try readVector()
        return Rect(x: origin.x, y: origin.y, width: size.x, height: size.y)
    }

    mutating func readColor() throws(SceneArchiveError) -> Color {
        Color(red: try readFloat(), green: try readFloat(), blue: try readFloat(), alpha: try readFloat())
    }

    mutating func readDuration() throws(SceneArchiveError) -> Duration {
        Duration(secondsComponent: try readInt64(), attosecondsComponent: try readInt64())
    }

    mutating func readFloats() throws(SceneArchiveError) -> [Float] {
        let count = try readCount(elementSize: 4)
        var values: [Float] = []
        for _ in 0 ..< count { values.append(try readFloat()) }
        return values
    }

    mutating func readVectors() throws(SceneArchiveError) -> [Vector2] {
        let count = try readCount(elementSize: 8)
        var values: [Vector2] = []
        for _ in 0 ..< count { values.append(try readVector()) }
        return values
    }

    mutating func readStrings() throws(SceneArchiveError) -> [String] {
        let count = try readCount(elementSize: 4)
        var values: [String] = []
        for _ in 0 ..< count { values.append(try readString()) }
        return values
    }

    mutating func readOptionalString() throws(SceneArchiveError) -> String? {
        try readBool() ? try readString() : nil
    }

    mutating func readOptionalInt() throws(SceneArchiveError) -> Int? {
        try readBool() ? try readInt() : nil
    }
}

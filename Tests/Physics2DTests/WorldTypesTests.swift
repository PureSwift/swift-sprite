//
//  WorldTypesTests.swift
//  Physics2DTests
//
//  The world's public types against Box2D's, and ports of Box2D's
//  test_bitset.c, test_table.c, test_id.c and test_container.c.
//

import Testing
@testable import Physics2D

@Suite struct WorldTypesTests {

    // MARK: Layouts

    @Test func worldTypesKeepBox2DsLayout() {
        for (name, _, stride, cStride, alignment, cAlignment) in C.worldLayouts {
            #expect(stride == cStride, "\(name): stride \(stride), C's \(cStride)")
            #expect(alignment == cAlignment, "\(name): alignment \(alignment), C's \(cAlignment)")
        }
    }

    @Test func worldTypesKeepFieldOffsets() {
        for (name, offset, cOffset) in C.worldOffsets {
            #expect(offset != nil && offset == cOffset, "\(name): offset \(String(describing: offset)), C's \(String(describing: cOffset))")
        }
    }

    @Test func enumValuesAreBox2Ds() {
        for (name, value, cValue) in C.worldEnumValues {
            #expect(value == cValue, "\(name): \(value), C's \(cValue)")
        }
    }

    /// A union stores its largest member; the others are views of it.
    @Test func unionsStoreTheirLargestMember() {
        let shape = MemoryLayout<b2Polygon>.size
        #expect(MemoryLayout<b2Capsule>.size <= shape)
        #expect(MemoryLayout<b2Circle>.size <= shape)
        #expect(MemoryLayout<b2Segment>.size <= shape)
        #expect(MemoryLayout<b2ChainSegment>.size <= shape)

        let joint = MemoryLayout<b2MotorJoint>.size
        #expect(MemoryLayout<b2DistanceJoint>.size <= joint)
        #expect(MemoryLayout<b2MoverJoint>.size <= joint)
        #expect(MemoryLayout<b2PogoJoint>.size <= joint)
        #expect(MemoryLayout<b2PrismaticJoint>.size <= joint)
        #expect(MemoryLayout<b2RevoluteJoint>.size <= joint)
        #expect(MemoryLayout<b2WeldJoint>.size <= joint)
        #expect(MemoryLayout<b2WheelJoint>.size <= joint)
    }

    @Test func unionViewsShareStorage() {
        var shape = b2Shape()
        shape.circle = b2Circle(center: b2Vec2(x: 1, y: 2), radius: 3)
        #expect(shape.circle.radius == 3)
        withUnsafeMutablePointer(to: &shape) { p in
            #expect(p.circle.pointee.center.y == 2)
            p.capsule.pointee.radius = 4
        }
        #expect(shape.capsule.radius == 4)

        var sim = b2JointSim()
        sim.wheelJoint.hertz = 5
        #expect(sim.wheelJoint.hertz == 5)
        withUnsafeMutablePointer(to: &sim) { p in
            #expect(p.wheelJoint.pointee.hertz == 5)
        }
    }

    // MARK: Defaults

    @Test func defaultsAreBox2Ds() {
        for (name, value, cValue) in C.defaults() {
            let leaves = Self.leaves(value)
            let cLeaves = Self.leaves(cValue)
            #expect(leaves.count == cLeaves.count, "\(name): \(leaves.count) fields, C's \(cLeaves.count)")
            for (leaf, cLeaf) in zip(leaves, cLeaves) {
                #expect(leaf == cLeaf, "\(name).\(leaf.path): \(leaf.value), C's \(cLeaf.value)")
            }
        }
    }

    @Test func defaultChainMaterialIsBox2Ds() {
        let def = b2DefaultChainDef()
        let cDef = C.defaults().first { $0.0 == "b2DefaultChainDef" }!.2 as! b2ChainDef
        #expect(def.materialCount == cDef.materialCount)
        let material = def.materials!.pointee
        let cMaterial = cDef.materials!.pointee
        #expect(Self.leaves(material) == Self.leaves(cMaterial))
    }

    struct Leaf: Equatable {
        var path: String
        var value: String
    }

    /// Every field of a value, by path. A float is its bits; a pointer or a
    /// function is only whether it is nil, as Box2D's and the port's point
    /// to different places. C's padding isn't compared.
    static func leaves(_ value: Any, _ path: String = "") -> [Leaf] {
        let mirror = Mirror(reflecting: value)
        if let f = value as? Float {
            return [Leaf(path: path, value: f.isNaN ? "nan" : "\(f) (\(String(f.bitPattern, radix: 16)))")]
        }
        let typeName = "\(type(of: value))"
        if mirror.displayStyle == .optional {
            guard let child = mirror.children.first else {
                return [Leaf(path: path, value: "nil")]
            }
            let inner = "\(type(of: child.value))"
            if inner.hasPrefix("Unsafe") || inner.contains("->") || inner.hasPrefix("OpaquePointer") {
                return [Leaf(path: path, value: "non-nil")]
            }
            return leaves(child.value, path)
        }
        if typeName.hasPrefix("Unsafe") || typeName.contains("->") {
            return [Leaf(path: path, value: "non-nil")]
        }
        if mirror.children.isEmpty {
            return [Leaf(path: path, value: "\(value)")]
        }
        var result: [Leaf] = []
        for (index, child) in mirror.children.enumerated() where child.label != "_tailPadding" {
            let name = child.label ?? "\(index)"
            result += leaves(child.value, path.isEmpty ? name : "\(path).\(name)")
        }
        return result
    }

    // MARK: test_bitset.c

    @Test func bitSet() {
        let count = 169
        var bitSet = b2CreateBitSet(count)
        b2SetBitCountAndClear(&bitSet, count)
        var values = [Bool](repeating: false, count: count)

        var i1: Int32 = 0
        var i2: Int32 = 1
        b2SetBit(&bitSet, i1)
        values[Int(i1)] = true

        while i2 < count {
            b2SetBit(&bitSet, i2)
            values[Int(i2)] = true
            let next = i1 + i2
            i1 = i2
            i2 = next
        }

        for i in 0 ..< count {
            #expect(b2GetBit(bitSet, i) == values[i], "bit \(i)")
        }

        b2DestroyBitSet(&bitSet)
    }

    // MARK: test_table.c

    @Test func tableHelpers() {
        let power = b2BoundingPowerOf2(3008)
        #expect(power == 12)
        #expect(b2RoundUpPowerOf2(3008) == 1 << power)
    }

    @Test func basicHashSet() {
        var set = b2CreateSet(16)
        #expect(b2GetSetCount(set) == 0)
        #expect(b2GetSetCapacity(set) == 16)
        b2DestroySet(&set)
        #expect(set.items == nil)
        #expect(set.count == 0)
        #expect(set.capacity == 0)
    }

    @Test func hashSetCapacity() {
        for (requested, capacity) in [(Int32(1), Int32(16)), (15, 16), (32, 32), (33, 64)] {
            var set = b2CreateSet(requested)
            #expect(b2GetSetCapacity(set) == capacity, "b2CreateSet(\(requested))")
            b2DestroySet(&set)
        }
    }

    @Test func hashSetAddRemove() {
        var set = b2CreateSet(16)

        #expect(b2AddKey(&set, 42) == false)
        #expect(b2GetSetCount(set) == 1)
        #expect(b2AddKey(&set, 123) == false)
        #expect(b2GetSetCount(set) == 2)

        #expect(b2AddKey(&set, 42) == true)
        #expect(b2GetSetCount(set) == 2)

        #expect(b2ContainsKey(set, 42))
        #expect(b2ContainsKey(set, 123))
        #expect(!b2ContainsKey(set, 999))

        #expect(b2RemoveKey(&set, 42) == true)
        #expect(b2GetSetCount(set) == 1)
        #expect(!b2ContainsKey(set, 42))
        #expect(b2ContainsKey(set, 123))

        #expect(b2RemoveKey(&set, 999) == false)
        #expect(b2GetSetCount(set) == 1)

        #expect(b2RemoveKey(&set, 42) == false)
        #expect(b2GetSetCount(set) == 1)

        b2DestroySet(&set)
    }

    @Test func hashSetClear() {
        var set = b2CreateSet(16)
        b2AddKey(&set, 10)
        b2AddKey(&set, 20)
        b2AddKey(&set, 30)
        #expect(b2GetSetCount(set) == 3)

        b2ClearSet(&set)
        #expect(b2GetSetCount(set) == 0)
        #expect(!b2ContainsKey(set, 10))
        #expect(!b2ContainsKey(set, 20))
        #expect(!b2ContainsKey(set, 30))

        b2AddKey(&set, 40)
        #expect(b2GetSetCount(set) == 1)
        #expect(b2ContainsKey(set, 40))
        b2DestroySet(&set)
    }

    @Test func hashSetGrowth() {
        var set = b2CreateSet(16)
        let initialCapacity = b2GetSetCapacity(set)
        for i: UInt64 in 0 ..< 8 {
            b2AddKey(&set, i + 1)
        }
        #expect(b2GetSetCapacity(set) >= initialCapacity)
        #expect(b2GetSetCount(set) == 8)
        for i: UInt64 in 1 ... 8 {
            #expect(b2ContainsKey(set, i))
        }
        b2DestroySet(&set)
    }

    @Test func hashSetEdgeCases() {
        var set = b2CreateSet(16)

        let largeKey: UInt64 = 0xFFFF_FFFF_FFFF_FFFF - 1
        b2AddKey(&set, largeKey)
        #expect(b2ContainsKey(set, largeKey))
        #expect(b2GetSetCount(set) == 1)

        let key1: UInt64 = 0x0123_4567_89AB_CDEF
        let key2: UInt64 = 0x0987_6543_21FE_DCBA
        b2AddKey(&set, key1)
        b2AddKey(&set, key2)
        #expect(b2ContainsKey(set, key1))
        #expect(b2ContainsKey(set, key2))

        for i: UInt64 in 0x1000 ..< 0x1010 {
            b2AddKey(&set, i)
        }
        for i: UInt64 in 0x1000 ..< 0x1010 {
            #expect(b2ContainsKey(set, i))
        }
        b2DestroySet(&set)
    }

    @Test func hashSetRemovalReorganization() {
        var set = b2CreateSet(16)
        let keys: [UInt64] = [100, 116, 132, 148, 164]
        for key in keys {
            b2AddKey(&set, key)
        }
        for key in keys {
            #expect(b2ContainsKey(set, key))
        }

        b2RemoveKey(&set, keys[2])
        #expect(!b2ContainsKey(set, keys[2]))
        for (i, key) in keys.enumerated() where i != 2 {
            #expect(b2ContainsKey(set, key))
        }
        b2DestroySet(&set)
    }

    @Test func hashSetStress() {
        var set = b2CreateSet(32)
        let testSize = 1000
        let keys = (0 ..< testSize).map { UInt64($0 * 7 + 13) }

        for key in keys {
            #expect(b2AddKey(&set, key) == false)
        }
        #expect(b2GetSetCount(set) == Int32(testSize))
        for key in keys {
            #expect(b2ContainsKey(set, key))
        }

        var removedCount: Int32 = 0
        for i in stride(from: 0, to: testSize, by: 2) {
            #expect(b2RemoveKey(&set, keys[i]))
            removedCount += 1
        }
        #expect(b2GetSetCount(set) == Int32(testSize) - removedCount)

        for i in 0 ..< testSize {
            #expect(b2ContainsKey(set, keys[i]) == (i % 2 == 1))
        }
        b2DestroySet(&set)
    }

    @Test func hashSetShapePairKey() {
        var set = b2CreateSet(16)

        let key1 = B2_SHAPE_PAIR_KEY(5, 10)
        let key2 = B2_SHAPE_PAIR_KEY(10, 5)
        #expect(key1 == key2)

        b2AddKey(&set, key1)
        #expect(b2ContainsKey(set, key1))
        #expect(b2ContainsKey(set, key2))

        let key3 = B2_SHAPE_PAIR_KEY(1, 2)
        let key4 = B2_SHAPE_PAIR_KEY(2, 3)
        #expect(key3 != key4)

        b2AddKey(&set, key3)
        b2AddKey(&set, key4)
        #expect(b2GetSetCount(set) == 3)
        b2DestroySet(&set)
    }

    @Test func hashSetBytes() {
        var set = b2CreateSet(32)
        let expectedBytes = 32 * Int32(MemoryLayout<b2SetItem>.size)
        #expect(b2GetHashSetBytes(set) == expectedBytes)

        b2AddKey(&set, 100)
        b2AddKey(&set, 200)
        #expect(b2GetHashSetBytes(set) == expectedBytes)
        b2DestroySet(&set)
    }

    @Test func hashSet() {
        let n: Int32 = 317
        let itemCount = (n * n - n) / 2
        var removed = [Bool](repeating: false, count: Int(itemCount))

        var set = b2CreateSet(16)

        var failures = 0
        for i in 0 ..< n {
            for j in i + 1 ..< n {
                if b2AddKey(&set, B2_SHAPE_PAIR_KEY(i, j)) {
                    failures += 1
                }
            }
        }
        #expect(failures == 0)
        #expect(b2GetSetCount(set) == itemCount)

        var k = 0
        var removeCount: Int32 = 0
        for i in 0 ..< n {
            for j in i + 1 ..< n {
                if j == i + 1 {
                    let size1 = b2GetSetCount(set)
                    #expect(b2RemoveKey(&set, B2_SHAPE_PAIR_KEY(i, j)))
                    #expect(b2GetSetCount(set) == size1 - 1)
                    removed[k] = true
                    removeCount += 1
                } else {
                    removed[k] = false
                }
                k += 1
            }
        }
        #expect(b2GetSetCount(set) == itemCount - removeCount)

        k = 0
        failures = 0
        for i in 0 ..< n {
            for j in i + 1 ..< n {
                if !(b2ContainsKey(set, B2_SHAPE_PAIR_KEY(j, i)) || removed[k]) {
                    failures += 1
                }
                k += 1
            }
        }
        #expect(failures == 0)

        for i in 0 ..< n {
            for j in i + 1 ..< n {
                b2RemoveKey(&set, B2_SHAPE_PAIR_KEY(i, j))
            }
        }
        #expect(b2GetSetCount(set) == 0)
        b2DestroySet(&set)
    }

    // MARK: test_id.c

    @Test func ids() {
        let a: UInt32 = 0x0123_4567
        #expect(b2StoreWorldId(b2LoadWorldId(a)) == a)

        let x: UInt64 = 0x0123_4567_89AB_CDEF
        #expect(b2StoreBodyId(b2LoadBodyId(x)) == x)
        #expect(b2StoreShapeId(b2LoadShapeId(x)) == x)
        #expect(b2StoreChainId(b2LoadChainId(x)) == x)
        #expect(b2StoreJointId(b2LoadJointId(x)) == x)

        // Not in test_id.c: the contact id's three words.
        var words = FixedArray3<UInt32>(repeating: 0)
        words[0] = 0x0123_4567
        words[1] = 0x89AB
        words[2] = 0xCDEF_0123
        var stored = FixedArray3<UInt32>(repeating: 0)
        b2StoreContactId(b2LoadContactId(words), &stored)
        #expect(stored[0] == words[0] && stored[1] == words[1] && stored[2] == words[2])
    }

    // MARK: test_container.c

    struct Foo {
        var a: Int32
        var b: Float
    }

    struct Bar {
        var a: b2Array<Int32>
    }

    @Test func containerCreateDestroy() {
        var a = b2Array<Int32>()
        b2Array_Create(&a)
        b2Array_Destroy(&a)
    }

    @Test func containerAccess() {
        var a = b2Array<Int32>()
        b2Array_Create(&a)
        b2Array_Push(&a, 42)
        #expect(b2Array_Get(a, 0).pointee == 42)
        b2Array_Destroy(&a)
    }

    @Test func containerIteration() {
        var a = b2Array<Int32>()
        b2Array_Push(&a, 1)
        b2Array_Push(&a, 2)
        b2Array_Push(&a, 3)
        var sum: Int32 = 0
        for i in 0 ..< a.count {
            sum += a[i]
        }
        #expect(sum == 6)
        b2Array_Destroy(&a)
    }

    @Test func containerArrayOfStruct() {
        var a = b2Array<Foo>()
        b2Array_Create(&a)
        b2Array_Push(&a, Foo(a: 1, b: 5))
        b2Array_Push(&a, Foo(a: 2, b: 6))
        b2Array_Push(&a, Foo(a: 3, b: 7))
        var sum1: Int32 = 0
        var sum2: Float = 0
        for i in 0 ..< a.count {
            sum1 += a[i].a
            sum2 += a[i].b
        }
        #expect(sum1 == 6)
        #expect(sum2 == 18)
        b2Array_Destroy(&a)
    }

    @Test func containerStructWithArray() {
        var a = Bar(a: b2Array())
        b2Array_Create(&a.a)
        b2Array_Push(&a.a, 1)
        b2Array_Push(&a.a, 2)
        b2Array_Push(&a.a, 3)
        var sum1: Int32 = 0
        for i in 0 ..< a.a.count {
            sum1 += a.a.data![Int(i)]
        }
        #expect(sum1 == 6)
        b2Array_Destroy(&a.a)
    }

    @Test func containerEmplace() {
        var a = b2Array<UInt64>()
        for i in 0 ..< 100 {
            let j = b2Array_Emplace(&a)
            j.pointee = UInt64(i)
        }
        var sum: UInt64 = 0
        for i in 0 ..< a.count {
            sum += a[i]
        }
        #expect(sum == 100 * 99 / 2)
        b2Array_Destroy(&a)
    }

    @Test func containerRemove() {
        var a = b2Array<Int16>()
        let n: Int32 = 10
        b2Array_Reserve(&a, n)
        #expect(a.capacity == n && a.count == 0)
        for i in 0 ..< n {
            b2Array_Push(&a, Int16(i))
        }
        #expect(a.count == n)
        var sum: Int32 = 0
        for _ in 0 ..< n {
            sum += b2Array_RemoveSwap(&a, 0)
        }
        #expect(sum == n * (n - 1) / 2 - 1)
        b2Array_Destroy(&a)
    }

    @Test func containerPop() {
        var a = b2Array<UInt8>()
        let n: Int32 = 100
        b2Array_Resize(&a, n)
        #expect(a.capacity == n && a.count == n)
        for i in 0 ..< n {
            b2Array_Push(&a, UInt8(i))
        }
        var sum = 0
        for _ in 0 ..< n {
            sum += Int(b2Array_Pop(&a))
        }
        #expect(sum == 100 * 99 / 2)
        b2Array_Destroy(&a)
    }

    @Test func containerEmptyArrayProperties() {
        var a = b2Array<Int32>()
        b2Array_Create(&a)
        #expect(a.count == 0)
        b2Array_Destroy(&a)
        #expect(a.count == 0)
        #expect(a.capacity == 0)
        #expect(a.data == nil)
    }

    @Test func containerReserveNoop() {
        var a = b2Array<Int32>()
        b2Array_Reserve(&a, 16)
        #expect(a.capacity >= 16)
        let oldCapacity = a.capacity
        b2Array_Reserve(&a, 8)
        #expect(a.capacity == oldCapacity)
        b2Array_Reserve(&a, oldCapacity)
        #expect(a.capacity == oldCapacity)
        b2Array_Destroy(&a)
    }

    @Test func containerResizeDown() {
        var a = b2Array<Int32>()
        for i: Int32 in 0 ..< 10 {
            b2Array_Push(&a, i * 10)
        }
        #expect(a.count == 10)
        b2Array_Resize(&a, 5)
        #expect(a.count == 5)
        for i: Int32 in 0 ..< 5 {
            #expect(b2Array_Get(a, i).pointee == i * 10)
        }
        b2Array_Destroy(&a)
    }

    @Test func containerResizeUp() {
        var a = b2Array<Int32>()
        b2Array_Resize(&a, 10)
        #expect(a.count == 10)
        #expect(a.capacity >= 10)
        for i: Int32 in 0 ..< 10 {
            a[i] = i + 1
        }
        b2Array_Resize(&a, 20)
        #expect(a.count == 20)
        for i: Int32 in 0 ..< 10 {
            #expect(a[i] == i + 1)
        }
        b2Array_Destroy(&a)
    }

    @Test func containerPopOrder() {
        var a = b2Array<Int32>()
        b2Array_Push(&a, 10)
        b2Array_Push(&a, 20)
        b2Array_Push(&a, 30)
        #expect(b2Array_Pop(&a) == 30)
        #expect(a.count == 2)
        #expect(b2Array_Pop(&a) == 20)
        #expect(a.count == 1)
        #expect(b2Array_Pop(&a) == 10)
        #expect(a.count == 0)
        b2Array_Destroy(&a)
    }

    @Test func containerRemoveSwapContents() {
        var a = b2Array<Int32>()
        b2Array_Push(&a, 100)
        b2Array_Push(&a, 200)
        b2Array_Push(&a, 300)
        b2Array_Push(&a, 400)

        b2Array_RemoveSwap(&a, 1)
        #expect(a.count == 3)
        #expect(b2Array_Get(a, 0).pointee == 100)
        #expect(b2Array_Get(a, 1).pointee == 400)
        #expect(b2Array_Get(a, 2).pointee == 300)

        b2Array_RemoveSwap(&a, 2)
        #expect(a.count == 2)
        #expect(b2Array_Get(a, 0).pointee == 100)
        #expect(b2Array_Get(a, 1).pointee == 400)

        b2Array_RemoveSwap(&a, 0)
        #expect(a.count == 1)
        #expect(b2Array_Get(a, 0).pointee == 400)

        b2Array_RemoveSwap(&a, 0)
        #expect(a.count == 0)
        b2Array_Destroy(&a)
    }

    @Test func containerRemoveSwapAllFromEnd() {
        var a = b2Array<Int32>()
        b2Array_Push(&a, 1)
        b2Array_Push(&a, 2)
        b2Array_Push(&a, 3)

        b2Array_RemoveSwap(&a, a.count - 1)
        #expect(a.count == 2)
        #expect(b2Array_Get(a, 0).pointee == 1)
        #expect(b2Array_Get(a, 1).pointee == 2)

        b2Array_RemoveSwap(&a, a.count - 1)
        #expect(a.count == 1)
        #expect(b2Array_Get(a, 0).pointee == 1)

        b2Array_RemoveSwap(&a, a.count - 1)
        #expect(a.count == 0)
        b2Array_Destroy(&a)
    }

    @Test func containerGrowthIntegrity() {
        var a = b2Array<Int32>()
        for i: Int32 in 0 ..< 1000 {
            b2Array_Push(&a, i)
        }
        #expect(a.count == 1000)
        #expect(a.capacity >= 1000)
        var wrong = 0
        for i: Int32 in 0 ..< 1000 where b2Array_Get(a, i).pointee != i {
            wrong += 1
        }
        #expect(wrong == 0)
        b2Array_Destroy(&a)
    }

    @Test func containerInterleavedPushPop() {
        var a = b2Array<Int32>()
        b2Array_Push(&a, 1)
        b2Array_Push(&a, 2)
        #expect(b2Array_Pop(&a) == 2)
        #expect(a.count == 1)
        b2Array_Push(&a, 3)
        b2Array_Push(&a, 4)
        #expect(a.count == 3)
        #expect(b2Array_Pop(&a) == 4)
        #expect(b2Array_Pop(&a) == 3)
        #expect(b2Array_Pop(&a) == 1)
        #expect(a.count == 0)

        b2Array_Push(&a, 99)
        #expect(a.count == 1)
        #expect(b2Array_Get(a, 0).pointee == 99)
        b2Array_Destroy(&a)
    }

    @Test func containerEmplaceStruct() {
        var a = b2Array<Foo>()
        for i: Int32 in 0 ..< 50 {
            let f = b2Array_Emplace(&a)
            f.pointee.a = i
            f.pointee.b = Float(i) * 2
        }
        #expect(a.count == 50)
        for i: Int32 in 0 ..< 50 {
            let f = b2Array_Get(a, i)
            #expect(f.pointee.a == i)
            #expect(f.pointee.b == Float(i) * 2)
        }
        b2Array_Destroy(&a)
    }

    @Test func containerPushAfterReserve() {
        var a = b2Array<Int32>()
        b2Array_Reserve(&a, 50)
        #expect(a.count == 0)
        #expect(a.capacity >= 50)
        for i: Int32 in 0 ..< 50 {
            b2Array_Push(&a, i * 3)
        }
        #expect(a.count == 50)
        for i: Int32 in 0 ..< 50 {
            #expect(b2Array_Get(a, i).pointee == i * 3)
        }
        b2Array_Destroy(&a)
    }

    @Test func containerSingleElement() {
        var a = b2Array<Foo>()
        let f = b2Array_Emplace(&a)
        f.pointee.a = 7
        f.pointee.b = 3.14
        #expect(a.count == 1)
        #expect(b2Array_Get(a, 0).pointee.a == 7)
        #expect(b2Array_Get(a, 0).pointee.b == 3.14)
        let popped = b2Array_Pop(&a)
        #expect(popped.a == 7)
        #expect(popped.b == 3.14)
        #expect(a.count == 0)
        b2Array_Destroy(&a)
    }

    @Test func containerCreateN() {
        var a = b2Array<Int32>()
        b2Array_CreateN(&a, 16)
        #expect(a.count == 0)
        #expect(a.capacity == 16)
        #expect(a.data != nil)
        for i: Int32 in 0 ..< 16 {
            b2Array_Push(&a, i * 5)
        }
        #expect(a.count == 16)
        for i: Int32 in 0 ..< 16 {
            #expect(b2Array_Get(a, i).pointee == i * 5)
        }
        b2Array_Destroy(&a)
    }
}

// Physics2D's benchmark as a WASI reactor module, for timing Physics2D under
// a wasm engine (AppRuntime's WasmKit and wasm2c runners). The host keeps the
// time, and runs each scene as physics2d-benchmark does:
//
//     bench_setup(scene)
//     bench_step(0)                      // not timed
//     for step in 1 ..< bench_steps(scene) { bench_step(step) }
//     bench_checksum()                   // physics2d-benchmark's checksum
//     bench_teardown()
//
// Built by Scripts/build-benchmark-wasm.sh.

import Physics2D
import Physics2DBenchmarks

nonisolated(unsafe) var benchmark: Physics2DBenchmark?
nonisolated(unsafe) var worldId = b2_nullWorldId

func scene(_ index: Int32) -> Physics2DBenchmark.Scene? {
    Physics2DBenchmark.Scene(rawValue: index)
}

/// How many scenes there are.
@_expose(wasm, "bench_count")
@c(bench_count)
public func bench_count() -> Int32 {
    Int32(Physics2DBenchmark.Scene.allCases.count)
}

/// The steps a run of scene `index` takes, the first included.
@_expose(wasm, "bench_steps")
@c(bench_steps)
public func bench_steps(_ index: Int32) -> Int32 {
    scene(index).map { Physics2DBenchmark($0).stepCount } ?? 0
}

/// Scene `index`'s name: NUL-terminated UTF-8 in the module's memory, or
/// null if there's no such scene.
@_expose(wasm, "bench_name")
@c(bench_name)
public func bench_name(_ index: Int32) -> UnsafePointer<UInt8>? {
    let name: StaticString
    switch scene(index) {
    case .jointGrid: name = "joint_grid"
    case .largePyramid: name = "large_pyramid"
    case .manyPyramids: name = "many_pyramids"
    case .rain: name = "rain"
    case .smash: name = "smash"
    case .spinner: name = "spinner"
    case .tumbler: name = "tumbler"
    case nil: return nil
    }
    return name.utf8Start
}

/// Makes the world and builds scene `index` in it; 0 if it did.
@_expose(wasm, "bench_setup")
@c(bench_setup)
public func bench_setup(_ index: Int32) -> Int32 {
    guard let scene = scene(index) else { return -1 }
    bench_teardown()
    let made = Physics2DBenchmark(scene)
    benchmark = made
    worldId = b2CreateWorld(made.makeWorldDef())
    made.create(worldId)
    return 0
}

/// Step `stepIndex`: the scene's own work, then 1/60 s in 4 substeps.
@_expose(wasm, "bench_step")
@c(bench_step)
public func bench_step(_ stepIndex: Int32) {
    guard let benchmark else { return }
    benchmark.step(worldId, stepIndex)
    b2World_Step(worldId, 1.0 / 60.0, 4)
}

/// The checksum of the world as it is.
@_expose(wasm, "bench_checksum")
@c(bench_checksum)
public func bench_checksum() -> UInt64 {
    benchmark == nil ? 0 : Physics2DBenchmark.checksum(worldId)
}

/// Destroys the world.
@_expose(wasm, "bench_teardown")
@c(bench_teardown)
public func bench_teardown() {
    if benchmark != nil {
        b2DestroyWorld(worldId)
        benchmark = nil
        worldId = b2_nullWorldId
    }
}

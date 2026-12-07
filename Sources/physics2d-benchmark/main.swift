// Times Box2D's benchmark scenes in Box2D's C library and in Physics2D, each
// as Box2D's benchmark app runs them with one worker, and checks both end in
// the same state.
//
//   swift run -c release physics2d-benchmark [--scene name] [--repeats 4] [--engine swift|box2d] [--steps n]
//
// --steps runs each scene that many steps instead of its own count, to find
// where two engines part.

import CBox2DBenchmarks
import Physics2D
import Physics2DBenchmarks

#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

struct Options {
    var scene: String?
    var repeats = 4
    var engines = ["box2d", "swift"]
    var steps: Int32?
}

func usage() -> Never {
    print("usage: physics2d-benchmark [--scene name] [--repeats n] [--engine swift|box2d] [--steps n]")
    exit(2)
}

var options = Options()
var arguments = CommandLine.arguments.dropFirst()
while let argument = arguments.popFirst() {
    guard let value = arguments.popFirst() else { usage() }
    switch argument {
    case "--scene": options.scene = value
    case "--repeats": options.repeats = max(1, Int(value) ?? 0)
    case "--steps": options.steps = max(1, Int32(value) ?? 0)
    case "--engine":
        guard value == "swift" || value == "box2d" else { usage() }
        options.engines = [value]
    default: usage()
    }
}

/// One run in Physics2D: the milliseconds steps 1..<n took, and the checksum.
func runSwift(_ benchmark: Physics2DBenchmark, _ stepCount: Int32) -> (Double, UInt64) {
    let worldId = b2CreateWorld(benchmark.makeWorldDef())
    benchmark.create(worldId)

    let timeStep: Float = 1.0 / 60.0
    let subStepCount: Int32 = 4

    benchmark.step(worldId, 0)
    b2World_Step(worldId, timeStep, subStepCount)

    let clock = ContinuousClock()
    let start = clock.now
    for stepIndex in 1 ..< stepCount {
        benchmark.step(worldId, stepIndex)
        b2World_Step(worldId, timeStep, subStepCount)
    }
    let elapsed = clock.now - start

    let checksum = Physics2DBenchmark.checksum(worldId)
    b2DestroyWorld(worldId)
    let (seconds, attoseconds) = elapsed.components
    return (Double(seconds) * 1000 + Double(attoseconds) / 1e15, checksum)
}

/// One run in Box2D's C library.
func runBox2D(_ scene: Physics2DBenchmark.Scene, _ stepCount: Int32) -> (Double, UInt64) {
    var checksum: UInt64 = 0
    let ms = BenchmarkRun(scene.rawValue, stepCount, &checksum)
    return (Double(ms), checksum)
}

func machine() -> String {
    #if canImport(Darwin)
    var size = 0
    sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
    var name = [CChar](repeating: 0, count: size)
    sysctlbyname("machdep.cpu.brand_string", &name, &size, nil, 0)
    return String(cString: name)
    #else
    guard let file = fopen("/proc/cpuinfo", "r") else { return "unknown" }
    defer { fclose(file) }
    var line = [CChar](repeating: 0, count: 512)
    while fgets(&line, 512, file) != nil {
        let text = String(cString: line)
        if text.hasPrefix("model name") || text.hasPrefix("Model") {
            return String(text.split(separator: ":", maxSplits: 1).last ?? "").trimmingCharacters()
        }
    }
    return "unknown"
    #endif
}

extension String {
    func trimmingCharacters() -> String {
        String(drop { $0 == " " || $0 == "\t" }.reversed().drop { $0 == "\n" || $0 == " " }.reversed())
    }
}

func pad(_ text: String, _ width: Int) -> String {
    text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
}

func format(_ ms: Double) -> String {
    let tenths = Int((ms * 10).rounded())
    return "\(tenths / 10).\(tenths % 10)"
}

func ratio(_ value: Double) -> String {
    guard value.isFinite else { return "-" }
    let hundredths = Int((value * 100).rounded())
    let fraction = hundredths % 100
    return "\(hundredths / 100).\(fraction < 10 ? "0" : "")\(fraction)x"
}

func hex(_ value: UInt64) -> String {
    let digits = String(value, radix: 16)
    return String(repeating: "0", count: 16 - digits.count) + digits
}

#if DEBUG
let build = "debug"
#else
let build = "release"
#endif

print("machine: \(machine())")
print("build: \(build), one worker, minimum of \(options.repeats) runs")
print()
print(pad("scene", 16) + pad("steps", 8) + options.engines.map { pad($0 == "box2d" ? "Box2D ms" : "Physics2D ms", 14) }.joined()
      + (options.engines.count == 2 ? pad("ratio", 8) + "checksum" : "checksum"))

var mismatch = false
var found = false
for benchmark in Physics2DBenchmark.all() where options.scene == nil || benchmark.name == options.scene {
    found = true
    let stepCount = options.steps ?? benchmark.stepCount
    var times: [String: Double] = [:]
    var checksums: [String: UInt64] = [:]
    for engine in options.engines {
        var best = Double.infinity
        for _ in 0 ..< options.repeats {
            let (ms, checksum) = engine == "swift"
                ? runSwift(Physics2DBenchmark(benchmark.scene), stepCount)
                : runBox2D(benchmark.scene, stepCount)
            best = min(best, ms)
            if let earlier = checksums[engine], earlier != checksum {
                print("\(benchmark.name): \(engine) isn't deterministic: \(hex(earlier)) then \(hex(checksum))")
                mismatch = true
            }
            checksums[engine] = checksum
        }
        times[engine] = best
    }
    var row = pad(benchmark.name, 16) + pad("\(stepCount)", 8)
    for engine in options.engines {
        row += pad(format(times[engine]!), 14)
    }
    if options.engines.count == 2 {
        row += pad(ratio(times["swift"]! / times["box2d"]!), 8)
        if checksums["swift"] == checksums["box2d"] {
            row += "same \(hex(checksums["swift"]!))"
        } else {
            row += "DIFFERENT: Box2D \(hex(checksums["box2d"]!)), Physics2D \(hex(checksums["swift"]!))"
            mismatch = true
        }
    } else {
        row += hex(checksums[options.engines[0]]!)
    }
    print(row)
}

if !found {
    print("no scene named \(options.scene ?? "")")
    exit(2)
}
exit(mismatch ? 1 : 0)

# Porting phases

How the port of Box2D was split. Phase 1 ported collision. Phase 2 ported the
world, and the sections below record what it left to phases 3 and 4. Phases 3
and 4 (the solver and the joints) then landed together, because `b2Solve`
calls into the joint code: every function listed under (a) and (b) is now
ported. Not ported: Box2D's 8-wide (AVX2) contact solver, which it builds only
for x86-64 with AVX2; the 4-wide solver runs everywhere, as on arm64, with its
min, max and clamp following NEON's bits.

Phase 2 ports Box2D's world: `physics_world.c`, `body.c`, `shape.c`, `contact.c`,
`broad_phase.c`, `sensor.c`, `island.c`, `solver_set.c`, `constraint_graph.c`
and the generic part of `joint.c`. The C source is the checkout at
`Perry/.build/checkouts/box2d` (3.2.0 headers, with pogo and mover joints).

Phase 2 also ported:

- the public types (`types.h`, `id.h`, the defaults of `types.c` and the joint
  def defaults of `joint.c`);
- the bookkeeping (`core`, `container`, `id_pool`, `table`, `bitset`,
  `arena_allocator`, the atomics and bit operations of `platform.h`/`core.h`,
  and `b2ParallelFor`, which runs serially);
- the internal headers' types and inline functions (`World/*Types.swift`,
  including `solver.h`'s step types and `contact_solver.h`'s constraint types).

Throughout, `world` is `UnsafeMutablePointer<b2World>`. Entities such as
`b2Body*` are `UnsafeMutablePointer<b2Body>`. Self-contained structures (the
broad phase, the graph, bit sets, pools, sets, arrays and trees) are `inout`.
A pointer that can be NULL is an Optional.

Left out everywhere: recording, replay and snapshot (`world->recording`,
`b2World_StartRecording`, `b2World_StopRecording`, `b2HashWorldState`), timers
and Tracy markers (profile fields stay zero), the task scheduler (tasks run
inline), and `b2World_DumpMemoryStats` (it needs `fopen`).

Added, not in Box2D: `b2World_SetContactResponseCallback`, whose callback says
which bodies of a contact the contact moves, as SpriteKit's one-sided collision
masks need. A body it leaves out is solved as if it had infinite mass, and a
bullet doesn't stop at a shape that can't move it. Without a callback every
step gives Box2D's results.

## (a) Phase 3: `solver.c`, `contact_solver.c`

Phase 3 owns every function of `solver.c` and `contact_solver.c`, which
includes:

- `b2Solve` and its stages
- the continuous collision functions (`b2SolveContinuous`, `b2FinalizeBodiesTask`, ...)
- `b2PrepareContacts_*`, `b2WarmStartContacts_*`, `b2SolveContacts_*`,
  `b2ApplyRestitution_*`, `b2StoreImpulses_*` and `b2PushContacts_*`
- `b2GetWideContactConstraintByteCount`
- the SIMD float-wide code, scalar only

It also owns these functions of `physics_world.c`, which only step the world:

| C function | Why |
|---|---|
| `b2World_Step` | calls `b2Solve`, `b2Collide` |
| `static b2Collide` | the narrow phase driver of a step |
| `static b2CollideTask` | the `b2ParallelFor` body of `b2Collide` |
| `static b2RelativeCos`, `static b2ResolveContactBodySim` | helpers of `b2CollideTask` |
| `static b2AddNonTouchingContact`, `static b2RemoveNonTouchingContact` | used only by `b2Collide`'s update loop |

The only phase 2 function that calls into phase 3 is `b2World_Step`, through
`b2Solve(world, &context)`.

Phase 3 calls these phase 2 functions, all ported:

- `b2ComputeShapeAABB`, `b2ComputeShapeExtent`, `b2GetShapeCentroid` and
  `b2MakeShapeDistanceProxy` (shape)
- `b2ShouldBodiesCollide` (body)
- `b2SplitIslandTask` (island)
- `b2TrySleepIsland` (solver set)
- `b2ValidateBroadphase` and `b2ValidateNoEnlarged` (broad phase)
- `b2ValidateSolverSets` (world)

`b2World_Step` also calls `b2UpdateBroadPhasePairs`, `b2GetWorldFromId`,
`b2UpdateContact` (through `b2CollideTask`), `b2LinkContact`/`b2UnlinkContact`,
`b2AddContactToGraph`/`b2RemoveContactFromGraph`, `b2GetBodySim` and
`b2MakeSoft`.

Phase 3 also calls the joint dispatchers of phase 4: `b2PrepareJointsTask`,
`b2WarmStartJointsTask`, `b2SolveJointsTask` and the three `*_Overflow`
functions.

Signatures for phase 3:

```swift
func b2Solve(_ world: UnsafeMutablePointer<b2World>, _ stepContext: UnsafeMutablePointer<b2StepContext>)
func b2GetWideContactConstraintByteCount(_ simdWidth: Int32) -> Int32
func b2PrepareContacts_Overflow(_ context: UnsafeMutablePointer<b2StepContext>)     // and WarmStart, Push, Solve,
func b2PrepareContacts_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>) // ApplyRestitution
func b2StoreImpulses_Wide(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>, _ workerIndex: Int32)
public func b2World_Step(_ worldId: b2WorldId, _ timeStep: Float, _ subStepCount: Int32)
```

## (b) Phase 4: the per-type joint files

Phase 4 owns every function of these files:

- `distance_joint.c`, `motor_joint.c`, `mover_joint.c`, `pogo_joint.c`,
  `prismatic_joint.c`, `revolute_joint.c`, `weld_joint.c`, `wheel_joint.c`
- for each type, `b2Prepare*Joint`, `b2WarmStart*Joint`, `b2Solve*Joint`,
  `b2Get*JointForce` and `b2Get*JointTorque`, and `b2Draw*Joint`
- each type's public API (`b2DistanceJoint_SetLength`, ...)

It also owns every phase 2 function that dispatches into per-type joint code:

| C function | File | Calls |
|---|---|---|
| `b2PrepareJoint`, `b2WarmStartJoint`, `b2SolveJoint` | joint.c | `b2Prepare/WarmStart/Solve*Joint` |
| `b2PrepareJoints_Overflow`, `b2WarmStartJoints_Overflow`, `b2SolveJoints_Overflow` | joint.c | the three above |
| `b2PrepareJointsTask`, `b2WarmStartJointsTask`, `b2SolveJointsTask` | joint.c | the three above |
| `static b2GetJointConstraintForce`, `static b2GetJointConstraintTorque` | joint.c | `b2Get*JointForce/Torque` |
| `b2Joint_GetConstraintForce`, `b2Joint_GetConstraintTorque` | joint.c | the two above |
| `b2DrawJoint` | joint.c | `b2Draw*Joint` |
| `b2World_Draw`, `static b2DrawShape`, `static DrawQueryCallback` | physics_world.c | `b2DrawJoint` |

The per-type files call these phase 2 functions, all ported:
`b2GetWorld`, `b2GetJointSimCheckType`, `b2GetBodyTransform`, `b2GetJointFullId`
and `b2GetJointSim`. `b2SolveJointsTask` also calls `b2GetJointReaction`,
which is ported. `b2GetBodySim`, `b2GetBodyState`, `b2MakeSoft`, `b2Softness`
and the `b2JointSim` union views are ported already.

Signatures for phase 4:

```swift
func b2PrepareJoint(_ joint: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>)
func b2WarmStartJoint(_ joint: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>)
func b2SolveJoint(_ joint: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool)
func b2PrepareJoints_Overflow(_ context: UnsafeMutablePointer<b2StepContext>)
func b2WarmStartJoints_Overflow(_ context: UnsafeMutablePointer<b2StepContext>)
func b2SolveJoints_Overflow(_ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool)
func b2PrepareJointsTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>)
func b2WarmStartJointsTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>)
func b2SolveJointsTask(_ block: b2SolverBlock, _ context: UnsafeMutablePointer<b2StepContext>, _ useBias: Bool, _ workerIndex: Int32)
func b2DrawJoint(_ draw: UnsafeMutablePointer<b2DebugDraw>, _ world: UnsafeMutablePointer<b2World>, _ joint: UnsafeMutablePointer<b2Joint>)
func b2PrepareDistanceJoint(_ base: UnsafeMutablePointer<b2JointSim>, _ context: UnsafeMutablePointer<b2StepContext>) // etc.
func b2GetDistanceJointForce(_ world: UnsafeMutablePointer<b2World>, _ base: UnsafeMutablePointer<b2JointSim>) -> b2Vec2
func b2DrawDistanceJoint(_ draw: UnsafeMutablePointer<b2DebugDraw>, _ base: UnsafeMutablePointer<b2JointSim>,
                         _ transformA: b2WorldTransform, _ transformB: b2WorldTransform)            // others add `scale: Float`
public func b2World_Draw(_ worldId: b2WorldId, _ draw: UnsafeMutablePointer<b2DebugDraw>)
```

## (c) Phase 2, by file

Each file ports every function of its C files except those listed under "Leave
out". Statics stay `private` (or `fileprivate`) with C's name. A tree or
`b2ParallelFor` callback that takes a context is a closure or function of the
Swift callback type, and gets its context through `UnsafeMutableRawPointer`.

### A: `physics_world.c` → `PhysicsWorld.swift`

Port:

- `static b2_worlds` → the `b2_worlds` buffer in `World/PhysicsWorldTypes.swift`,
  which already exists
- `b2GetUnlockedWorldFromId` (static), `b2GetWorldFromId`, `b2GetWorld` and
  `b2GetWorldLocked`
- the static functions `b2DefaultAddTaskFcn` (runs the task inline and returns nil)
  and `b2DefaultFinishTaskFcn`, and `b2CreateWorkerContexts` and
  `b2DestroyWorkerContexts` with one worker
- `b2CreateWorld`, which always takes the default (serial) task branch with
  `workerCount` 1; and `b2DestroyWorld`
- `b2ComputeWorldBounds` and `b2World_GetBounds`
- the event getters: `b2World_GetBodyEvents`, `GetSensorEvents`,
  `GetContactEvents` and `GetJointEvents`
- `b2World_IsValid`, `b2Body_IsValid`, `b2Shape_IsValid`, `b2Chain_IsValid`,
  `b2Joint_IsValid` and `b2Contact_IsValid`
- every `b2World_Enable*`, `Is*`, `Set*` and `Get*` setting
- `b2World_EnableSSE2Fallback`, where `simdWidth = flag ? 4 : b2GetSIMDWidth()`
- `b2World_GetProfile` (all zeros), `GetCounters`, `GetMaxCapacity` and `GetAwakeBodyCount`
- `b2World_SetUserData`, `GetUserData`, `SetFrictionCallback`,
  `SetRestitutionCallback`, `SetCustomFilterCallback` and `SetPreSolveCallback`
- `b2World_SetWorkerCount` and `GetWorkerCount`, serial
- `b2World_SetGravity` and `GetGravity`
- the queries: `b2World_OverlapAABB`, `OverlapShape`, `CastRay`,
  `CastRayClosest`, `CastShape`, `CastMover` and `CollideMover`
- the queries' static callbacks: `TreeQueryCallback`, `TreeOverlapCallback`,
  `RayCastCallback`, `b2RayCastClosestFcn`, `ShapeCastCallback`,
  `MoverCastCallback` and `TreeCollideCallback`
- `b2World_Explode` with `ExplosionCallback`, and `b2World_RebuildStaticTree`
- `b2ValidateConnectivity`, `b2ValidateSolverSets` and `b2ValidateContacts`,
  both their `B2_VALIDATE` and empty versions

Leave out:

- (a): `b2World_Step`, `b2Collide`, `b2CollideTask`, `b2RelativeCos`,
  `b2ResolveContactBodySim`, `b2AddNonTouchingContact` and
  `b2RemoveNonTouchingContact`
- (b): `b2World_Draw`, `b2DrawShape` and `DrawQueryCallback`
- `b2World_StartRecording`, `b2World_StopRecording`,
  `b2World_DumpMemoryStats`, and every `world->recording` branch

### B: `body.c` → `Body.swift`

Port everything:

- statics: `b2LimitVelocity`, `b2CreateIslandForBody`, `b2RemoveBodyFromIsland`
  and `b2DestroyBodyContacts`
- internal: `b2RefreshBodyContactIndices`, `b2GetBodyFullId`,
  `b2GetBodyTransformQuick`, `b2GetBodyTransform`, `b2MakeBodyId`,
  `b2SyncBodyFlags`, `b2WakeBody`, `b2UpdateBodyMassData` and
  `b2ShouldBodiesCollide`
- `b2CreateBody` and `b2DestroyBody`
- every public `b2Body_*`, from `b2Body_GetContactCapacity` to
  `b2Body_GetMaxExtentFromOrigin`, including `SetType`, `SetName`/`GetName`
  (`FixedArray11<CChar>`), `Disable`/`Enable`, `SetTargetTransform`,
  `SetMotionLocks`, the force and impulse functions, `WakeTouching`,
  `GetShapes` and `GetJoints`

Leave out: the recording branches only.

### C: `shape.c` → `Shape.swift`

Port everything:

- statics: `b2GetShape`, `b2GetChainShape`, `b2ComputeShapeMargin`,
  `b2UpdateShapeAABBs`, `b2CreateShapeInternal`, `b2IsValidMaterial`,
  `b2IsValidCircle`, `b2IsValidCapsule`, `b2IsValidSegment`,
  `b2IsValidChainSegment`, `b2IsValidPolygon`, `b2CreateShape`,
  `b2DestroyShapeInternal` and `b2ResetProxy`
- the `b2Create*Shape` functions, `b2DestroyShape`, `b2CreateChain`,
  `b2FreeChainData` and `b2DestroyChain`
- `b2Chain_*`
- internal: `b2ComputeShapeAABB`, `b2GetShapeCentroid`, `b2GetShapePerimeter`,
  `b2GetShapeProjectedPerimeter`, `b2ComputeShapeMass`,
  `b2ComputeShapeExtent`, `b2RayCastShape`, `b2ShapeCastShape`,
  `b2CollideMover`, `b2CreateShapeProxy`, `b2DestroyShapeProxy` and
  `b2MakeShapeDistanceProxy`
- every public `b2Shape_*`, through `b2Shape_ApplyWind`

Leave out: the recording branches only. `b2ComputeFatShapeAABB` and
`b2GetShapeRadius` are ported already in `World/ShapeTypes.swift`.

### D: `contact.c`, `broad_phase.c` and `sensor.c` → `Contact.swift`, `BroadPhase.swift` and `Sensor.swift`

`contact.c`, port everything:

- `b2GetContactFullId` (static) and `b2Contact_GetData`
- the twelve static `b2*Manifold` adapters (`b2LocalManifold` from two shapes,
  a `b2Transform` and an `UnsafeMutablePointer<b2SimplexCache>`), and the
  static `b2_contactRegistry[5][5]` table of `{ fcn, primary }`. Port the
  table as a `switch` on the two types, or as a lazily built table of
  `@convention(thin)` functions; keep every entry, NULLs included.
- `b2CanCollide`, `b2CreateContact`, `b2DestroyContact`, `b2GetContactSim` and
  `b2UpdateContact`

`broad_phase.c`, port everything:

- `b2CreateBroadPhase`, `b2DestroyBroadPhase`, `b2BroadPhase_CreateProxy`,
  `b2BroadPhase_DestroyProxy` and `b2BroadPhase_MoveProxy`
- statics: `b2GatherMovedSiblings`, `b2PrefetchHash` (a no-op),
  `b2FlushCandidatePairs`, `b2AddCandidatePair`, `b2TestPair`,
  `b2CollideProxyAndSubtree`, `b2ExpandPair`, `b2CollideCrossPairs`,
  `b2SelfPairsTask`, `b2GatherCrossSeeds`, `b2CrossPairsTask`,
  `b2RadixSortKeys`, `b2UpdateTreesTask` and `b2EnqueueTreeUpdate`
- `b2UpdateBroadPhasePairs`, `b2ValidateBroadphase` and `b2ValidateNoEnlarged`

`b2UpdateTreesTask` goes through `world->enqueueTaskFcn`, which runs inline;
the parallel sections go through `b2ParallelFor`.

`sensor.c`, port everything: `b2SensorQueryCallback`, `b2CompareVisitors` (used with
`qsort`; port that call as an in-place sort by the same comparison, since
visitor shape ids are unique and the order is total), `b2SensorTask`,
`b2OverlapSensors` and `b2DestroySensor`.

### E: `island.c`, `solver_set.c`, `constraint_graph.c` and generic `joint.c` → `Island.swift`, `SolverSet.swift`, `ConstraintGraph.swift` and `Joint.swift`

`island.c`, port everything:

- `b2CreateIsland`, `b2DestroyIsland`, `b2LinkContact`, `b2UnlinkContact`,
  `b2LinkJoint`, `b2UnlinkJoint`, `b2SplitIsland`, `b2SplitIslandTask`
  (context is the world) and `b2ValidateIsland`
- statics: `b2MergeIslands`, `b2AddContactToIsland`, `b2AddJointToIsland`,
  `b2IslandFindParent` and `b2IslandUnion`

`solver_set.c`, port everything: `b2DestroySolverSet`, `b2WakeSolverSet`,
`b2TrySleepIsland`, `b2MergeSolverSets`, `b2RemoveBodySim`, `b2TransferBody`
and `b2TransferJoint`.

`constraint_graph.c`, port everything:

- statics: `b2GetLinearShare`, `b2AssignJointColor` and the
  `b2_graphColors` table
- `b2CreateGraph`, `b2DestroyGraph`, `b2AddContactToGraph`,
  `b2RemoveContactFromGraph`, `b2CreateJointInGraph`, `b2AddJointToGraph`,
  `b2RemoveJointFromGraph` and `b2GetGraphColor`

`joint.c`, port:

- `b2GetJointFullId`, `b2GetJointSim` and `b2GetJointSimCheckType`
- `b2DestroyContactsBetweenBodies` and `b2IsValidJointDef` (statics), and
  `b2CreateJoint`
- `b2CreateDistanceJoint`, `CreateFilterJoint`, `CreateMotorJoint`,
  `CreateMoverJoint`, `CreatePogoJoint`, `CreatePrismaticJoint`,
  `CreateRevoluteJoint`, `CreateWeldJoint` and `CreateWheelJoint`. These fill the
  sim's union through the pointer accessors and call no per-type file.
- `b2DestroyJointInternal` and `b2DestroyJoint`
- `b2Joint_GetType`, `GetBodyA`, `GetBodyB`, `GetWorld`, `Set/GetLocalFrameA`,
  `Set/GetLocalFrameB`, `Set/GetCollideConnected`, `Set/GetUserData` and
  `WakeBodies`
- `b2Joint_GetLinearSeparation` and `GetAngularSeparation`. These switch on the
  type but read only sim fields.
- `b2Joint_Set/GetConstraintTuning`, `Set/GetForceThreshold` and
  `Set/GetTorqueThreshold`
- `b2GetJointReaction`

Leave out:

- the `b2Default*JointDef` functions and `b2DefaultExplosionDef`, which are
  ported in `Types+Defaults.swift`
- everything in (b): `b2PrepareJoint`, `b2WarmStartJoint`, `b2SolveJoint`, the
  `*_Overflow` and `*Task` functions, `b2GetJointConstraintForce/Torque`,
  `b2Joint_GetConstraintForce/Torque` and `b2DrawJoint`

## Benchmark

Box2D's own benchmark scenes, the seven it publishes results for
(`shared/benchmarks.c` in Box2D 3.2.0, at their release sizes), run in both
engines: `Sources/CBox2DBenchmarks` is Box2D's C for them, built against the
installed library, and `Sources/Physics2DBenchmarks` is the same code in
Swift, call for call. `physics2d-benchmark` runs each as Box2D's benchmark app
does with one worker (a world with the scene's capacity and continuous
collision, one untimed step, then steps 1..<n of 1/60 s with 4 substeps, the
minimum of 4 runs), and checks that both end in the same state: a hash of
every body's position and rotation bits, in body order.

    swift run -c release physics2d-benchmark [--scene name] [--repeats 4] [--engine swift|box2d] [--steps n]
    swift build -c release --product physics2d-benchmark --scratch-path .build/osize -Xswiftc -Osize

It needs Box2D 3.2, as `Physics2DTests` does. Box2D's build compiles its C
with `-ffp-contract=off`, so `CBox2DBenchmarks` turns contraction off too
(`#pragma clang fp contract(off)`): with clang's default, a scene's own
`a * b + c` fuses, and smash, spinner and tumbler start from other positions.

On an Apple M4 (macOS 27, Swift 6.4.2, Homebrew's Box2D 3.2.0), in ms; every
scene ends in the same state in both engines:

| Scene | Steps | Box2D | Physics2D `-O` | Ratio | Physics2D `-Osize` |
|---|---:|---:|---:|---:|---:|
| joint_grid | 500 | 1195 | 1251 | 1.05× | 1613 |
| large_pyramid | 500 | 540 | 1138 | 2.11× | 1241 |
| many_pyramids | 200 | 777 | 1686 | 2.17× | 1976 |
| rain | 1000 | 3540 | 4669 | 1.32× | 5146 |
| smash | 300 | 530 | 851 | 1.61× | 952 |
| spinner | 500 | 1813 | 3614 | 1.99× | 4097 |
| tumbler | 750 | 569 | 1004 | 1.76× | 1048 |

Physics2D takes 1.05 to 2.2 times as long as Box2D: least in the joint grid,
most in the scenes of many touching boxes (the pyramids, the spinner). Where
the time goes isn't profiled yet.

`Scripts/build-benchmark-wasm.sh` builds the Swift scenes as a WASI reactor
module, as AppRuntime builds a guest (Embedded Swift, `-Osize`), with
`bench_*` exports for a host to time them under a wasm engine:
`.build/benchmark/Physics2DBenchmark.wasm`. AppRuntime runs it under WasmKit
and wasm2c, and its numbers are in AppRuntime's `Implementation.md`; under
both, every scene ends in the same state as natively.

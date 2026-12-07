// SPDX-FileCopyrightText: 2022 Erin Catto
// SPDX-License-Identifier: MIT

// Box2D 3.2.0's shared/benchmarks.h, cut to the scenes Box2D publishes
// results for, which benchmarks.c here keeps: the scenes, as Box2D's
// benchmark app runs them, for physics2d-benchmark to time against
// Physics2D's port of the same scenes.

#pragma once

#include "box2d/id.h"
#include "box2d/collision.h"
#include "box2d/types.h"

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C"
{
#endif

b2Capacity GetJointGridCapacity( void );
void CreateJointGrid( b2WorldId worldId );

b2Capacity GetLargePyramidCapacity( void );
void CreateLargePyramid( b2WorldId worldId );

b2Capacity GetManyPyramidsCapacity( void );
void CreateManyPyramids( b2WorldId worldId );

b2Capacity GetRainCapacity( void );
void CreateRain( b2WorldId worldId );
float StepRain( b2WorldId worldId, int stepCount );

b2Capacity GetSpinnerCapacity( void );
void CreateSpinner( b2WorldId worldId );
float StepSpinner( b2WorldId worldId, int stepCount );

b2Capacity GetSmashCapacity( void );
void CreateSmash( b2WorldId worldId );

b2Capacity GetTumblerCapacity( void );
void CreateTumbler( b2WorldId worldId );

// Not Box2D's: a hash of every body's transform, in body order, which
// Physics2DBenchmarks computes the same way.
uint64_t BenchmarkChecksum( b2WorldId worldId );

// Not Box2D's: one run of scene `scene` (joint_grid, large_pyramid,
// many_pyramids, rain, smash, spinner, tumbler), as Box2D's benchmark app
// makes it with one worker: the milliseconds steps 1..<stepCount took, and the
// checksum after the last.
float BenchmarkRun( int scene, int stepCount, uint64_t* checksum );

#ifdef __cplusplus
}
#endif

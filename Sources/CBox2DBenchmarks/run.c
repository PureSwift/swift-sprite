// Not Box2D's: one run of a scene, as Box2D's benchmark app (benchmark/main.c)
// makes it with one worker, for physics2d-benchmark to time.

#include "benchmarks.h"

#include "box2d/box2d.h"

typedef struct Scene
{
	b2Capacity ( *capacityFcn )( void );
	void ( *createFcn )( b2WorldId worldId );
	float ( *stepFcn )( b2WorldId worldId, int stepCount );
} Scene;

static const Scene scenes[] = {
	{ GetJointGridCapacity, CreateJointGrid, NULL },
	{ GetLargePyramidCapacity, CreateLargePyramid, NULL },
	{ GetManyPyramidsCapacity, CreateManyPyramids, NULL },
	{ GetRainCapacity, CreateRain, StepRain },
	{ GetSmashCapacity, CreateSmash, NULL },
	{ GetSpinnerCapacity, CreateSpinner, StepSpinner },
	{ GetTumblerCapacity, CreateTumbler, NULL },
};

float BenchmarkRun( int scene, int stepCount, uint64_t* checksum )
{
	const Scene* benchmark = scenes + scene;

	b2WorldDef worldDef = b2DefaultWorldDef();
	worldDef.enableContinuous = true;
	worldDef.workerCount = 1;
	worldDef.capacity = benchmark->capacityFcn();

	b2WorldId worldId = b2CreateWorld( &worldDef );
	benchmark->createFcn( worldId );

	float timeStep = 1.0f / 60.0f;
	int subStepCount = 4;

	// Initial step can be expensive and skew benchmark
	if ( benchmark->stepFcn != NULL )
	{
		benchmark->stepFcn( worldId, 0 );
	}
	b2World_Step( worldId, timeStep, subStepCount );

	uint64_t ticks = b2GetTicks();
	for ( int stepIndex = 1; stepIndex < stepCount; ++stepIndex )
	{
		if ( benchmark->stepFcn != NULL )
		{
			benchmark->stepFcn( worldId, stepIndex );
		}
		b2World_Step( worldId, timeStep, subStepCount );
	}
	float ms = b2GetMilliseconds( ticks );

	*checksum = BenchmarkChecksum( worldId );
	b2DestroyWorld( worldId );
	return ms;
}

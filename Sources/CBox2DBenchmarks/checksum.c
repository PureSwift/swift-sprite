// Not Box2D's: the state a benchmark ends in, as a number both engines
// compute the same way. Every body with a shape is found through the
// broad-phase, then hashed in body order (FNV-1a over the bits of its
// position and rotation), so the C library and Physics2D give the same
// value when they step the same.

#include "benchmarks.h"

#include "box2d/box2d.h"

#include <stdlib.h>
#include <string.h>

typedef struct Bodies
{
	b2BodyId* ids;
	int count;
	int capacity;
} Bodies;

static bool CollectBody( b2ShapeId shapeId, void* context )
{
	Bodies* bodies = context;
	if ( bodies->count == bodies->capacity )
	{
		bodies->capacity = bodies->capacity == 0 ? 1024 : 2 * bodies->capacity;
		bodies->ids = realloc( bodies->ids, bodies->capacity * sizeof( b2BodyId ) );
	}
	bodies->ids[bodies->count++] = b2Shape_GetBody( shapeId );
	return true;
}

static int CompareBodies( const void* a, const void* b )
{
	int32_t ia = ( (const b2BodyId*)a )->index1, ib = ( (const b2BodyId*)b )->index1;
	return ( ia > ib ) - ( ia < ib );
}

static uint64_t Mix( uint64_t hash, float value )
{
	uint32_t bits;
	memcpy( &bits, &value, sizeof( bits ) );
	for ( int i = 0; i < 4; ++i )
	{
		hash ^= ( bits >> ( 8 * i ) ) & 0xFF;
		hash *= 0x100000001b3ULL;
	}
	return hash;
}

uint64_t BenchmarkChecksum( b2WorldId worldId )
{
	Bodies bodies = { 0 };
	b2AABB everywhere = { { -1.0e6f, -1.0e6f }, { 1.0e6f, 1.0e6f } };
	b2QueryFilter filter = { UINT64_MAX, UINT64_MAX };
	b2World_OverlapAABB( worldId, b2Pos_zero, everywhere, filter, CollectBody, &bodies );
	qsort( bodies.ids, bodies.count, sizeof( b2BodyId ), CompareBodies );

	uint64_t hash = 0xcbf29ce484222325ULL;
	int32_t last = 0;
	for ( int i = 0; i < bodies.count; ++i )
	{
		if ( bodies.ids[i].index1 == last )
		{
			continue;
		}
		last = bodies.ids[i].index1;
		b2WorldTransform transform = b2Body_GetTransform( bodies.ids[i] );
		hash = Mix( hash, transform.p.x );
		hash = Mix( hash, transform.p.y );
		hash = Mix( hash, transform.q.c );
		hash = Mix( hash, transform.q.s );
	}
	free( bodies.ids );
	return hash;
}

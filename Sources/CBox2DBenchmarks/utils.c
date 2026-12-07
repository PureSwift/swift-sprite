// SPDX-FileCopyrightText: 2023 Erin Catto
// SPDX-License-Identifier: MIT

// The part of Box2D 3.2.0's shared/utils.c that human.c needs: the random
// generator's seed. None of the benchmark's scenes draws a random number.

#include "utils.h"

uint32_t g_randomSeed = RAND_SEED;

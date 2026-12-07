// Box2D's build compiles its C with -ffp-contract=off, so a multiply and an
// add stay two roundings, as they are in Swift; clang otherwise fuses them.
// Box2D's own file is in upstream/, as Box2D wrote it.
#pragma clang fp contract(off)

#include "upstream/benchmarks.c"

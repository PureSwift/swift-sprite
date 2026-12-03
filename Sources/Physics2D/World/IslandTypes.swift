//
//  IslandTypes.swift
//  Physics2D
//
//  The types of Box2D's island.h. The functions of island.c are in
//  Pending/Island.swift. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

/// Cached contact data stored in the island for fast contiguous iteration.
/// Avoids touching b2Contact during union-find in b2SplitIsland.
struct b2ContactLink {
    var contactId: Int32 = 0
    var bodyIdA: Int32 = 0
    var bodyIdB: Int32 = 0
}

/// Cached joint data stored in the island for fast contiguous iteration.
struct b2JointLink {
    var jointId: Int32 = 0
    var bodyIdA: Int32 = 0
    var bodyIdB: Int32 = 0
}

/// Persistent island for awake bodies, joints, and contacts.
/// Contacts are touching.
/// Contacts and joints may connect to static bodies, but static bodies are not in the island.
/// https://en.wikipedia.org/wiki/Component_(graph_theory)
/// https://en.wikipedia.org/wiki/Dynamic_connectivity
struct b2Island {
    /// index of solver set stored in b2World
    /// may be B2_NULL_INDEX
    var setIndex: Int32 = 0

    /// island index within set
    /// may be B2_NULL_INDEX
    var localIndex: Int32 = 0

    var islandId: Int32 = 0

    /// Keeps track of how many contacts have been removed from this island.
    /// This is used to determine if an island is a candidate for splitting.
    var constraintRemoveCount: Int32 = 0

    /// I tried using a stack array for this but the data pointer goes out of
    /// sync when the world island array grows.
    var bodies = b2Array<Int32>()

    /// Contacts and joints that belong to this island. May connect to static
    /// bodies not in the island.
    /// Each link has the two body ids so that b2SplitIsland's union-find pass
    /// never needs to touch b2Contact/b2Joint.
    var contacts = b2Array<b2ContactLink>()
    var joints = b2Array<b2JointLink>()
}

/// This is used to move islands across solver sets
struct b2IslandSim {
    var islandId: Int32 = 0
}

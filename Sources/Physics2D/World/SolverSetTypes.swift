//
//  SolverSetTypes.swift
//  Physics2D
//
//  The types of Box2D's solver_set.h. The functions of solver_set.c are in
//  Pending/SolverSet.swift. SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

// MARK: b2SolverSetType

// The solver set type by index. `int`s, as C uses them as indices.

/// Static set for static bodies and joints between static bodies
let b2_staticSet: Int32 = 0

/// Disabled set for disabled bodies and their joints
let b2_disabledSet: Int32 = 1

/// Awake set for awake bodies and awake non-touching contacts. Awake touching contacts
/// and awake joints live in the constraint graph
let b2_awakeSet: Int32 = 2

/// The index of the first sleeping set. Each island that goes to sleep is put into
/// a sleeping set. This holds all bodies, contacts, and joints from the sleeping island.
/// A separate set for each sleeping island makes it very efficient to wake a single island.
let b2_firstSleepingSet: Int32 = 3

/// This holds solver set data. The following sets are used:
/// - static set for all static bodies and joints between static bodies
/// - active set for all active bodies with body states (no contacts or joints)
/// - disabled set for disabled bodies and their joints
/// - all further sets are sleeping island sets along with their contacts and joints
/// The purpose of solver sets is to achieve high memory locality.
/// https://www.youtube.com/watch?v=nZNd5FjSquk
struct b2SolverSet {
    /// Body array. Empty for unused set.
    var bodySims = b2Array<b2BodySim>()

    /// Body state only exists for active set
    var bodyStates = b2Array<b2BodyState>()

    /// This holds sleeping/disabled joints. Empty for static/active set.
    var jointSims = b2Array<b2JointSim>()

    /// This holds all contacts for sleeping sets.
    /// This holds non-touching contacts for the awake set.
    var contactSims = b2Array<b2ContactSim>()

    /// The awake set has an array of islands. Sleeping sets normally have a single islands. However, joints
    /// created between sleeping sets causes the sets to merge, leaving them with multiple islands. These sleeping
    /// islands will be naturally merged with the set is woken.
    /// The static and disabled sets have no islands.
    /// Islands live in the solver sets to limit the number of islands that need to be considered for sleeping.
    var islandSims = b2Array<b2IslandSim>()

    /// Aligns with b2World::solverSetIdPool. Used to create a stable id for body/contact/joint/islands.
    var setIndex: Int32 = 0
}

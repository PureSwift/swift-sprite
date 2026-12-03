//
//  Physics2D.swift
//  Physics2D
//
//  A port of Box2D v3.2.0 to Swift.
//
//  Box2D: SPDX-FileCopyrightText: 2023 Erin Catto
//  SPDX-License-Identifier: MIT
//

// Box2D v3, ported to Swift.
//
// The port keeps Box2D's names, its data and its order of operations: a
// function here is the C function of the same name, so code written
// against Box2D's C API reads the same, and results are the same bits.
// Swift doesn't fuse a multiply and an add unless asked to, which is how
// Box2D's own build is set (`-ffp-contract=off`), and square roots are
// IEEE 754's, correctly rounded everywhere.
//
// What changes from C:
//
// - A `const T*` argument is a `T`, passed by value; a `T*` that's
//   written is `inout T`. A pointer and a count stay as they are.
// - A fixed C array, such as `b2Vec2 vertices[8]`, is a `FixedArray8`,
//   laid out as the C array is.
// - An `int` is an `Int32` where it's stored or returned, so a type's
//   layout is C's.
// - A C enum is a struct of its raw value, with the constants as globals,
//   as Swift imports a C enum.
// - Box2D's large world mode (`BOX2D_DOUBLE_PRECISION`) and its SIMD paths
//   are left out: a world position is a `b2Vec2`, as in Box2D's default
//   build, and queries run Box2D's scalar code.
//
// Box2D is Copyright (c) 2023 Erin Catto, MIT licensed:
//
// Permission is hereby granted, free of charge, to any person obtaining a
// copy of this software and associated documentation files (the
// "Software"), to deal in the Software without restriction, including
// without limitation the rights to use, copy, modify, merge, publish,
// distribute, sublicense, and/or sell copies of the Software, and to
// permit persons to whom the Software is furnished to do so, subject to
// the following conditions:
//
// The above copyright notice and this permission notice shall be included
// in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS
// OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
// MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
// IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
// CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
// TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
// SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

/// Version numbering scheme. See https://semver.org/
public struct b2Version: Equatable, Sendable {
    /// Significant changes
    public var major: Int32
    /// Incremental changes
    public var minor: Int32
    /// Bug fixes
    public var revision: Int32

    public init(major: Int32 = 0, minor: Int32 = 0, revision: Int32 = 0) {
        self.major = major
        self.minor = minor
        self.revision = revision
    }
}

/// Get the current version of Box2D: the release this is a port of.
public func b2GetVersion() -> b2Version {
    b2Version(major: 3, minor: 2, revision: 0)
}

/// Always false: large world mode isn't ported.
public func b2IsDoublePrecision() -> Bool {
    false
}

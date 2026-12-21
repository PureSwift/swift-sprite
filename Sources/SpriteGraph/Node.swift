//
//  Node.swift
//  SpriteGraph
//

import SpriteCore
import SpritePhysics

/// Base element of the 2D scene tree.
///
/// Coordinates are Y-up. A node's transform is applied as translate → rotate → scale,
/// and `zPosition`, `alpha`, `speed` and `isPaused` accumulate down the hierarchy.
@export(interface)
open class Node {

    // MARK: - Properties

    public var name: String?

    /// The object that wraps this node, such as an adapter's own node class. Set once by the
    /// wrapper; it isn't retained, so the wrapper owns the node and not the other way around.
    #if $Embedded
    public unowned(unsafe) var owner: AnyObject?
    #else
    public weak var owner: AnyObject?
    #endif

    /// Whether ``owner`` is kept alive by this node's parent, as set by ``retainedOwner``.
    private var retainsOwner = false

    /// The objects that wrap children whose ``retainedOwner`` is set, by child.
    private var retainedChildOwners: [ObjectIdentifier: AnyObject] = [:]

    /// A wrapper object that stays alive for as long as this node is in a tree. Setting it also
    /// sets ``owner``; clearing it clears both.
    ///
    /// The parent holds the object, not the node itself, so a wrapper that holds its node
    /// makes no reference cycle: the object lives while the node has a parent, and once the
    /// node is removed, or its tree is let go, only whoever else holds the wrapper keeps it.
    /// A node without a parent doesn't retain it either.
    public var retainedOwner: AnyObject? {
        get { retainsOwner ? owner : nil }
        set {
            parent?.retainedChildOwners[ObjectIdentifier(self)] = nil
            owner = newValue
            retainsOwner = newValue != nil
            if let newValue { parent?.retainedChildOwners[ObjectIdentifier(self)] = newValue }
        }
    }

    /// Whether the node accepts touch and mouse input, which ``Node/hitTest(_:)`` honors.
    /// Nodes start without it, as SpriteKit's do.
    public var isUserInteractionEnabled = false

    /// Called after this node's ``children`` changed: a child was added, removed or put in a
    /// new place in the order, by the app or by the engine itself (an action removing its
    /// node, ``move(toParent:)``, a reference loading). Called once per change, on each node
    /// whose children changed, so moving a node between parents calls both.
    public var onChildrenChange: ((_ parent: Node) -> Void)?

    public var position: Vector2 = .zero

    /// Rotation in radians, counter-clockwise.
    public var zRotation: Float = 0

    public var scale: Vector2 = .one

    /// A further linear map of the node's own coordinates, applied before the scale and the
    /// rotation, so that translate → rotate → scale → this. Only its upper-left 2 by 2 part is
    /// used. An adapter sets it to show a node turned about x or y as seen from the front,
    /// which stretches and shears the node's content and its children.
    public var linearMap: Matrix3x3 = .identity

    /// Draw order relative to the parent; accumulated down the tree.
    public var zPosition: Float = 0

    public var alpha: Float = 1

    public var isHidden = false

    /// Pauses actions on this node and its descendants.
    public var isPaused = false

    /// Unpauses this node and the paused nodes beneath it, as setting `isPaused` to `false` on a
    /// SpriteKit node does (`SKView` does so when it presents a scene): each paused child is
    /// unpaused in turn, and the search stops at children that weren't paused, so a paused node
    /// under a running one stays paused. Scene Editor archives are often saved paused.
    public func resume() {
        isPaused = false
        for child in children where child.isPaused {
            child.resume()
        }
    }

    /// Multiplier applied to actions on this node and its descendants.
    public var speed: Float = 1

    /// Values the app keeps with the node, as `SKNode.userData` holds them; `nil` until set.
    /// Scene archives restore the user data the Scene Editor saved.
    public var userData: [String: UserDataValue]?

    /// Limits on this node's position and rotation, applied in order each frame after actions
    /// and physics.
    public var constraints: [Constraint] = []

    #if $Embedded
    // Get-only, since an Embedded app copies the methods that set it, and they can't call a
    // setter that isn't public.
    public var parent: Node? { _parent.node }

    private var _parent = NodeLink<Node>()
    #else
    public private(set) weak var parent: Node?
    #endif

    public private(set) var children: [Node] = []

    var actions: [RunningAction] = []

    /// Rigid body simulated by the containing scene's ``Scene/physicsWorld``.
    ///
    /// The body follows the node while the node is moved directly (or by actions),
    /// and dynamic bodies write their simulated position and rotation back to the node.
    public var physicsBody: PhysicsBody? {
        didSet {
            guard oldValue !== physicsBody else { return }
            if oldValue?.owner === self {
                oldValue?.owner = nil
                oldValue?.detachedTransform = nil
            }
            physicsBody?.owner = self
            // Until the scene steps, the body is where the node is in the scene.
            #if $Embedded
            // The node clears this when it's freed, so it never runs on a freed node.
            physicsBody?.detachedTransform = { [unowned(unsafe) self] in
                self.transformInScene
            }
            #else
            physicsBody?.detachedTransform = { [weak self] in
                MainActor.assumeIsolated { self?.transformInScene }
            }
            #endif
            physicsSyncedTransform = nil
        }
    }

    /// Where the node is in its scene's coordinates, or `nil` outside a scene.
    private var transformInScene: (position: Vector2, rotation: Float)? {
        guard let scene else { return nil }
        let sceneInverse = scene.worldMatrix.inverse ?? .identity
        return Scene.decompose(sceneInverse * worldMatrix)
    }

    #if $Embedded
    /// Marked when the node is freed, for the ``NodeLink``s that refer to it.
    let lifetime = NodeLifetime()

    deinit {
        lifetime.isAlive = false
        // Embedded Swift has no weak references: the body's owner must be let go by hand.
        if let physicsBody, physicsBody.owner === self {
            physicsBody.owner = nil
            physicsBody.detachedTransform = nil
        }
    }
    #endif

    /// The rotations this node may take as a joint of a reach action, like SpriteKit's
    /// `reachConstraints`. Without them it may turn any way.
    public var reachConstraints: ReachConstraints?

    /// Scene-space transform last exchanged with ``physicsBody``, to detect direct node moves.
    var physicsSyncedTransform: (position: Vector2, rotation: Float)?

    // MARK: - Initialization

    public init() { }

    public convenience init(name: String? = nil, @Node2DBuilder children: () -> [Node] = { [] }) {
        self.init()
        self.name = name
        for child in children() {
            addChild(child)
        }
    }

    // MARK: - Transform

    public var xScale: Float {
        get { scale.x }
        set { scale.x = newValue }
    }

    public var yScale: Float {
        get { scale.y }
        set { scale.y = newValue }
    }

    public var transform: Transform2D {
        get { Transform2D(position: position, rotation: zRotation, scale: scale) }
        set {
            position = newValue.position
            zRotation = newValue.rotation
            scale = newValue.scale
        }
    }

    /// Node-to-parent matrix.
    public var localMatrix: Matrix3x3 {
        linearMap == .identity ? transform.matrix : transform.matrix * linearMap
    }

    /// Node-to-root matrix.
    public var worldMatrix: Matrix3x3 {
        var matrix = localMatrix
        var ancestor = parent
        while let node = ancestor {
            matrix = node.localMatrix * matrix
            ancestor = node.parent
        }
        return matrix
    }

    /// Converts a point in this node's coordinate space to that of `node`.
    public func convert(_ point: Vector2, to node: Node) -> Vector2 {
        let world = worldMatrix.transform(point: point)
        return node.worldMatrix.inverse?.transform(point: world) ?? world
    }

    /// Converts a point in `node`'s coordinate space to this node's.
    public func convert(_ point: Vector2, from node: Node) -> Vector2 {
        node.convert(point, to: self)
    }

    // MARK: - Bounds

    /// Content bounds in this node's own coordinate space, or `nil` if it draws nothing.
    open var localBounds: Rect? {
        nil
    }

    /// Content bounds in the parent's coordinate space.
    public var frame: Rect {
        localBounds?.applying(localMatrix) ?? Rect(origin: position, size: .zero)
    }

    /// Bounds of this node and all descendants in the parent's coordinate space.
    public func calculateAccumulatedFrame() -> Rect {
        var bounds = localBounds
        for child in children {
            let childFrame = child.calculateAccumulatedFrame()
            bounds = bounds?.union(childFrame) ?? childFrame
        }
        return bounds?.applying(localMatrix) ?? Rect(origin: position, size: .zero)
    }

    /// Whether `point`, in the parent's coordinate space, is in the node's accumulated frame,
    /// edges included, as SpriteKit tests it. The frame is axis-aligned, so a turned node
    /// contains the corners of its bounding box, and a node that draws nothing contains its
    /// children's area, or just its position when it has none.
    public func contains(_ point: Vector2) -> Bool {
        calculateAccumulatedFrame().containsIncludingEdges(point)
    }

    /// Visible descendants that contain `point` (in this node's space), topmost first: higher
    /// z positions first, then later in drawing order, so children come before their parents.
    /// As in SpriteKit, hidden nodes and nodes with an alpha of 0 are skipped with their
    /// descendants.
    public func nodes(at point: Vector2) -> [Node] {
        var hits = [(node: Node, z: Float, order: Int)]()
        func visit(_ node: Node, _ point: Vector2, _ z: Float) {
            for child in node.children where !child.isHidden && child.alpha != 0 {
                let childZ = z + child.zPosition
                if child.contains(point) {
                    hits.append((child, childZ, hits.count))
                }
                if let inverse = child.localMatrix.inverse {
                    visit(child, inverse.transform(point: point), childZ)
                }
            }
        }
        visit(self, point, 0)
        return hits.sorted { ($0.z, $0.order) > ($1.z, $1.order) }.map { $0.node }
    }

    /// The topmost visible descendant at `point` (in this node's space), the first of
    /// ``nodes(at:)``, or this node when there is none, like SpriteKit's `atPoint(_:)`.
    public func atPoint(_ point: Vector2) -> Node {
        nodes(at: point).first ?? self
    }

    /// Whether this node's frame and `node`'s overlap or touch, like SpriteKit's
    /// `intersects(_:)`.
    ///
    /// Each node's own ``frame``, without its children's, is compared as an axis-aligned
    /// rectangle in its root's space, as if both roots shared one. A frame without area, such
    /// as that of a node that draws nothing, intersects nothing. Hidden nodes still intersect.
    @export(interface)
    public func intersects(_ node: Node) -> Bool {
        rootFrame.touches(node.rootFrame)
    }

    /// The node's frame in its root's coordinates.
    var rootFrame: Rect {
        parent.map { frame.applying($0.worldMatrix) } ?? frame
    }

    // MARK: - Hierarchy

    /// The scene containing this node, if any.
    public var scene: Scene? {
        var node: Node? = self
        while let current = node {
            if let scene = current as? Scene { return scene }
            node = current.parent
        }
        return nil
    }

    public func addChild(_ node: Node) {
        insertChild(node, at: children.count)
    }

    public func insertChild(_ node: Node, at index: Int) {
        precondition(node !== self, "A node cannot be its own child")
        precondition(!isDescendant(of: node), "Adding an ancestor as a child would create a cycle")
        // Lifted out quietly, so observers see one change for a move within this parent.
        let formerParent = node.parent
        node.detach()
        if node.retainsOwner, let owner = node.owner { retainedChildOwners[ObjectIdentifier(node)] = owner }
        #if $Embedded
        node._parent = NodeLink(self)
        #else
        node.parent = self
        #endif
        // `index` counts the children left once `node` is out of them, and is clamped, so a
        // child can be re-added to its own parent.
        children.insert(node, at: min(max(index, 0), children.count))
        if let formerParent, formerParent !== self { formerParent.onChildrenChange?(formerParent) }
        onChildrenChange?(self)
    }

    /// Adds children built with ``Node2DBuilder`` and returns `self` for chaining.
    @discardableResult
    public func addChildren(@Node2DBuilder _ build: () -> [Node]) -> Self {
        for child in build() {
            addChild(child)
        }
        return self
    }

    public func removeFromParent() {
        guard let parent else { return }
        detach()
        parent.onChildrenChange?(parent)
    }

    /// Takes the node out of its parent's children without telling anyone.
    private func detach() {
        guard let parent else { return }
        parent.children.removeAll { $0 === self }
        parent.retainedChildOwners[ObjectIdentifier(self)] = nil
        #if $Embedded
        _parent = NodeLink()
        #else
        self.parent = nil
        #endif
    }

    /// Moves the node to the end of `newParent`'s children, keeping its position where it
    /// is, like SpriteKit's `move(toParent:)`.
    ///
    /// As in SpriteKit, only the position is converted: the rotation, scale and `zPosition`
    /// are kept as they are, so a node under a turned or scaled parent turns or scales with
    /// its new one. Positions are converted through each node's root, as if both trees
    /// shared one space, and a node without a parent counts its position as already there.
    /// Moving to the node's own parent does nothing. Under a parent scaled to zero, which
    /// has no inverse, the position becomes NaN, as in SpriteKit.
    public func move(toParent newParent: Node) {
        guard newParent !== parent else { return }
        let point = parent?.worldMatrix.transform(point: position) ?? position
        let inverse = newParent.worldMatrix.inverse
        newParent.addChild(self)
        position = inverse?.transform(point: point) ?? Vector2(repeating: .nan)
    }

    public func removeAllChildren() {
        let hadChildren = !children.isEmpty
        defer { if hadChildren { onChildrenChange?(self) } }
        for child in children {
            #if $Embedded
            child._parent = NodeLink()
            #else
            child.parent = nil
            #endif
        }
        children.removeAll()
        retainedChildOwners.removeAll()
    }

    public func isDescendant(of node: Node) -> Bool {
        var ancestor = parent
        while let current = ancestor {
            if current === node { return true }
            ancestor = current.parent
        }
        return false
    }

    /// Returns the first match for a node path, or nil for a missing or invalid path.
    /// Supports root-relative `/`, recursive `//` and current/parent components; other
    /// components are ``NodeNamePattern``s, regular expressions in which `*` and `?` are
    /// wildcards, as in SpriteKit. `.//` searches only this node's descendants.
    /// A leading `//` searches from the tree root, including sibling subtrees.
    public func childNode(withName name: String) -> Node? {
        nodes(matching: name).first
    }

    /// Returns a snapshot of every path match in lookup order, without duplicate nodes.
    /// Uses the same syntax as ``childNode(withName:)``; invalid paths return an empty array.
    /// The snapshot can be iterated while adding or removing nodes from the tree.
    public func nodes(matching name: String) -> [Node] {
        let fromRoot = name.hasPrefix("/")
        let path = fromRoot ? String(name.dropFirst()) : name
        let components = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard components.indices.allSatisfy({ index in
            !components[index].isEmpty || (index + 1 < components.count
                && !components[index + 1].isEmpty
                && components[index + 1] != "." && components[index + 1] != "..")
        }) else { return [] }
        var start = self
        if fromRoot {
            while let parent = start.parent { start = parent }
        }
        var candidates = [start]
        var recursive = false
        for component in components {
            if component.isEmpty {
                recursive = true
                continue
            }
            guard let pattern = NodeNamePattern(component) else { return [] }
            if recursive {
                var matches: [Node] = []
                var seen = Set<ObjectIdentifier>()
                for candidate in candidates {
                    candidate.enumerateDescendants { descendant, _ in
                        if pattern.matches(descendant.name), seen.insert(ObjectIdentifier(descendant)).inserted {
                            matches.append(descendant)
                        }
                    }
                }
                candidates = matches
                recursive = false
                if candidates.isEmpty { return [] }
                continue
            }
            if component == "." { continue }
            if component == ".." {
                var seen = Set<ObjectIdentifier>()
                candidates = candidates.compactMap { $0.parent }.filter { seen.insert(ObjectIdentifier($0)).inserted }
            } else {
                candidates = candidates.flatMap { parent in
                    parent.children.filter { pattern.matches($0.name) }
                }
            }
            if candidates.isEmpty { return [] }
        }
        return candidates
    }

    /// Visits a snapshot of path matches once each, in lookup order.
    /// Set `stop` to true to skip remaining callbacks. Tree edits do not change the
    /// snapshot: removed nodes are still visited, and newly added nodes are excluded.
    /// Invalid or missing paths invoke no callbacks.
    public func enumerateNodes(matching name: String, _ body: (Node, inout Bool) -> Void) {
        let matches = nodes(matching: name)
        var stop = false
        for node in matches {
            body(node, &stop)
            if stop { break }
        }
    }

    /// Visits all descendants depth-first, parents before children.
    public func enumerateDescendants(_ body: (Node, inout Bool) -> Void) {
        var stop = false
        func visit(_ node: Node) {
            for child in node.children {
                body(child, &stop)
                if stop { return }
                visit(child)
                if stop { return }
            }
        }
        visit(self)
    }

    // MARK: - Simulation

    /// Per-frame simulation hook (e.g. particles), called with time scaled by `speed`
    /// and skipped while paused.
    @export(interface)
    func simulate(seconds: Double) { }

    // MARK: - Rendering

    /// Appends this node's own geometry (not its children) to `context`.
    ///
    /// `context` carries the accumulated world transform, alpha and z position.
    @export(interface)
    open func draw(in context: inout RenderContext) { }

    // Not @export(interface): an app's copy of it calls `draw(in:)`, which keeps that entry in
    // the vtables of the app's node subclasses. With the body here alone, the app sees nothing
    // call it and leaves the entry out, and drawing one of its nodes stops the app.
    func render(into context: inout RenderContext, parentTransform: Matrix3x3, parentAlpha: Float, parentZ: Float) {
        guard !isHidden else { return }
        let world = parentTransform * localMatrix
        let accumulatedAlpha = parentAlpha * alpha
        let accumulatedZ = parentZ + zPosition
        context.transform = world
        context.alpha = accumulatedAlpha
        context.zPosition = accumulatedZ
        draw(in: &context)
        for child in children {
            child.render(into: &context, parentTransform: world, parentAlpha: accumulatedAlpha, parentZ: accumulatedZ)
        }
    }
}

nonisolated extension Rect {

    /// Whether `point` is inside or on an edge, as SpriteKit tests nodes.
    func containsIncludingEdges(_ point: Vector2) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    /// Whether both rectangles have area and overlap or share an edge, as SpriteKit tests
    /// nodes.
    func touches(_ other: Rect) -> Bool {
        !isEmpty && !other.isEmpty && minX <= other.maxX && other.minX <= maxX && minY <= other.maxY
            && other.minY <= maxY
    }
}

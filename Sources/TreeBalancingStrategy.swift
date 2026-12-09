//
//  TreeBalancingStrategy.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

/// Controls structural mutations of a binary search tree.
///
/// A tree owns its strategy state and calls the strategy under its write lock.
/// Use node references only during the call, and do not call back into the tree.
/// A strategy instance can be shared across trees, so keep mutable bookkeeping
/// in `State`. Existing-key replacements and missing-key removals bypass the strategy.
public protocol TreeBalancingStrategy: Sendable {
    associatedtype State = Void
    associatedtype NodeMetadata = Void

    /// Whether lookup may change the tree. The tree reads this once at initialization.
    var rebalancesOnAccess: Bool { get }

    /// Returns the root to use after lookup. The key may be absent.
    /// This method runs only when `rebalancesOnAccess` is enabled.
    func access<Key: Comparable, Value>(
        _ key: Key,
        root: BinarySearchTreeNode<Key, Value, NodeMetadata>?,
        count: Int,
        state: inout State
    ) -> BinarySearchTreeNode<Key, Value, NodeMetadata>?

    /// Creates independent state for a new tree.
    func makeState() -> State

    /// Creates metadata for a newly inserted node.
    func makeNodeMetadata() -> NodeMetadata

    /// Inserts a key known to be absent and returns the new root.
    /// `count` is the number of entries after insertion.
    func insert<Key: Comparable, Value>(
        _ node: BinarySearchTreeNode<Key, Value, NodeMetadata>,
        into root: BinarySearchTreeNode<Key, Value, NodeMetadata>?,
        count: Int,
        state: inout State
    ) -> BinarySearchTreeNode<Key, Value, NodeMetadata>

    /// Removes a key known to be present and returns the new root.
    /// `count` is the number of entries after removal.
    func remove<Key: Comparable, Value>(
        _ key: Key,
        from root: BinarySearchTreeNode<Key, Value, NodeMetadata>,
        count: Int,
        state: inout State
    ) -> BinarySearchTreeNode<Key, Value, NodeMetadata>?
}

extension TreeBalancingStrategy {
    public var rebalancesOnAccess: Bool { false }

    public func access<Key: Comparable, Value>(
        _ key: Key,
        root: BinarySearchTreeNode<Key, Value, NodeMetadata>?,
        count: Int,
        state: inout State
    ) -> BinarySearchTreeNode<Key, Value, NodeMetadata>? {
        root
    }
}

extension TreeBalancingStrategy where State == Void {
    public func makeState() {}
}

extension TreeBalancingStrategy where NodeMetadata == Void {
    public func makeNodeMetadata() {}
}

/// Keeps the insertion shape without applying rotations.
public struct UnbalancedTreeStrategy: TreeBalancingStrategy {
    public init() {}

    public func insert<Key: Comparable, Value>(
        _ node: BinarySearchTreeNode<Key, Value, Void>, into root: BinarySearchTreeNode<Key, Value, Void>?,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Void> {
        root?.inserting(node) ?? node
    }

    public func remove<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Void>,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Void>? {
        root.removing(key)
    }
}

extension TreeBalancingStrategy where Self == UnbalancedTreeStrategy {
    public static var unbalanced: Self { Self() }
}

//
//  SplayTreeBalancingStrategy.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

/// Moves an accessed node, or the last node visited on a miss, to the root.
/// Lookup, insertion of a new key, and removal of an existing key take
/// O(log n) amortized time and O(n) worst-case time.
public struct SplayTreeBalancingStrategy: TreeBalancingStrategy {
    public init() {}

    public var rebalancesOnAccess: Bool { true }

    public func access<Key: Comparable, Value>(
        _ key: Key, root: BinarySearchTreeNode<Key, Value, Void>?,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Void>? {
        root.map { splay(key, from: $0) }
    }

    public func insert<Key: Comparable, Value>(
        _ node: BinarySearchTreeNode<Key, Value, Void>, into root: BinarySearchTreeNode<Key, Value, Void>?,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Void> {
        guard let root else { return node }
        let pivot = splay(node.key, from: root)
        if node.key < pivot.key {
            node.left = pivot.left
            node.right = pivot
            pivot.left = nil
        } else {
            node.left = pivot
            node.right = pivot.right
            pivot.right = nil
        }
        return node
    }

    public func remove<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Void>,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Void>? {
        let removed = splay(key, from: root)
        guard let left = removed.left else { return removed.right }

        // All keys on the left are smaller than key, so this splays their maximum.
        let joined = splay(key, from: left)
        joined.right = removed.right
        return joined
    }

    private func splay<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Void>
    ) -> BinarySearchTreeNode<Key, Value, Void> {
        var path: [(node: BinarySearchTreeNode<Key, Value, Void>, goesLeft: Bool)] = []
        var target = root
        while key != target.key {
            let goesLeft = key < target.key
            guard let child = goesLeft ? target.left : target.right else { break }
            path.append((target, goesLeft))
            target = child
        }

        // A splay tree can be skewed, so unwind the path without recursion.
        while let (parent, goesLeft) = path.popLast() {
            guard let (grandparent, parentGoesLeft) = path.popLast() else {
                return rotate(parent, promotingLeft: goesLeft)
            }

            if goesLeft == parentGoesLeft {
                let pivot = rotate(grandparent, promotingLeft: goesLeft)
                target = rotate(pivot, promotingLeft: goesLeft)
            } else {
                let pivot = rotate(parent, promotingLeft: goesLeft)
                if parentGoesLeft {
                    grandparent.left = pivot
                } else {
                    grandparent.right = pivot
                }
                target = rotate(grandparent, promotingLeft: parentGoesLeft)
            }

            if let (ancestor, grandparentGoesLeft) = path.last {
                if grandparentGoesLeft {
                    ancestor.left = target
                } else {
                    ancestor.right = target
                }
            }
        }
        return target
    }

    private func rotate<Key: Comparable, Value>(
        _ node: BinarySearchTreeNode<Key, Value, Void>, promotingLeft: Bool
    ) -> BinarySearchTreeNode<Key, Value, Void> {
        promotingLeft ? node.rotateRight() : node.rotateLeft()
    }
}

extension TreeBalancingStrategy where Self == SplayTreeBalancingStrategy {
    public static var splay: Self { Self() }
}

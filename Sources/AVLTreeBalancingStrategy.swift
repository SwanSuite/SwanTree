//
//  AVLTreeBalancingStrategy.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

/// Keeps the child subtree heights of every node within one level of each other.
public struct AVLTreeBalancingStrategy: TreeBalancingStrategy {
    public init() {}

    public func makeNodeMetadata() -> Int { 1 }

    public func insert<Key: Comparable, Value>(
        _ node: BinarySearchTreeNode<Key, Value, Int>, into root: BinarySearchTreeNode<Key, Value, Int>?,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Int> {
        root?.inserting(node, repairing: balance) ?? node
    }

    public func remove<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Int>,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Int>? {
        root.removing(key, repairing: balance)
    }

    private func balance<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Int>) -> BinarySearchTreeNode<Key, Value, Int> {
        updateHeight(node)
        if balanceFactor(node) > 1, let left = node.left {
            if balanceFactor(left) < 0 {
                node.left = rotateLeft(left)
            }
            return rotateRight(node)
        }
        if balanceFactor(node) < -1, let right = node.right {
            if balanceFactor(right) > 0 {
                node.right = rotateRight(right)
            }
            return rotateLeft(node)
        }
        return node
    }

    private func balanceFactor<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Int>) -> Int {
        (node.left?.metadata ?? 0) - (node.right?.metadata ?? 0)
    }

    private func updateHeight<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Int>) {
        node.metadata = 1 + max(node.left?.metadata ?? 0, node.right?.metadata ?? 0)
    }

    private func rotateLeft<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Int>) -> BinarySearchTreeNode<Key, Value, Int> {
        let pivot = node.rotateLeft()
        updateHeight(node)
        updateHeight(pivot)
        return pivot
    }

    private func rotateRight<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Int>) -> BinarySearchTreeNode<Key, Value, Int> {
        let pivot = node.rotateRight()
        updateHeight(node)
        updateHeight(pivot)
        return pivot
    }
}

extension TreeBalancingStrategy where Self == AVLTreeBalancingStrategy {
    public static var avl: Self { Self() }
}

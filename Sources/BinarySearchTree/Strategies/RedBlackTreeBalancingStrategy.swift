//
//  RedBlackTreeBalancingStrategy.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

/// Maintains a left-leaning red-black tree with logarithmic search, insertion, and removal.
public struct RedBlackTreeBalancingStrategy: TreeBalancingStrategy {
    public init() {}

    public func makeNodeMetadata() -> Bool { true }

    public func insert<Key: Comparable, Value>(
        _ inserted: BinarySearchTreeNode<Key, Value, Bool>, into root: BinarySearchTreeNode<Key, Value, Bool>?,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Bool> {
        let root = insertNode(inserted, into: root)
        root.metadata = false
        return root
    }

    public func remove<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Bool>,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Bool>? {
        if root.left?.metadata != true, root.right?.metadata != true {
            root.metadata = true
        }
        let root = removeNode(key, from: root)
        root?.metadata = false
        return root
    }

    private func insertNode<Key: Comparable, Value>(
        _ inserted: BinarySearchTreeNode<Key, Value, Bool>, into root: BinarySearchTreeNode<Key, Value, Bool>?
    ) -> BinarySearchTreeNode<Key, Value, Bool> {
        guard let root else { return inserted }
        if inserted.key < root.key {
            root.left = insertNode(inserted, into: root.left)
        } else {
            root.right = insertNode(inserted, into: root.right)
        }
        return balance(root)
    }

    private func removeNode<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Bool>
    ) -> BinarySearchTreeNode<Key, Value, Bool>? {
        var node = root
        // Move a red link toward the branch we descend so a leaf can be removed
        // without reducing the number of black links on its path.
        if key < node.key {
            if node.left?.metadata != true, node.left?.left?.metadata != true {
                node = moveRedLeft(node)
            }
            if let left = node.left {
                node.left = removeNode(key, from: left)
            }
        } else {
            if node.left?.metadata == true {
                node = rotateRight(node)
            }
            if key == node.key, node.right == nil {
                return nil
            }
            if node.right?.metadata != true, node.right?.left?.metadata != true {
                node = moveRedRight(node)
            }
            if let right = node.right {
                if key == node.key {
                    var successor = right
                    while let left = successor.left {
                        successor = left
                    }
                    node.replaceEntry(with: successor)
                    node.right = removeNode(successor.key, from: right)
                } else {
                    node.right = removeNode(key, from: right)
                }
            }
        }
        return balance(node)
    }

    private func balance<Key, Value>(_ root: BinarySearchTreeNode<Key, Value, Bool>) -> BinarySearchTreeNode<Key, Value, Bool> {
        var node = root
        if node.right?.metadata == true, node.left?.metadata != true {
            node = rotateLeft(node)
        }
        if node.left?.metadata == true, node.left?.left?.metadata == true {
            node = rotateRight(node)
        }
        if node.left?.metadata == true, node.right?.metadata == true {
            flipColors(node)
        }
        return node
    }

    private func moveRedLeft<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Bool>) -> BinarySearchTreeNode<Key, Value, Bool> {
        flipColors(node)
        guard let right = node.right, right.left?.metadata == true else { return node }
        node.right = rotateRight(right)
        let pivot = rotateLeft(node)
        flipColors(pivot)
        return pivot
    }

    private func moveRedRight<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Bool>) -> BinarySearchTreeNode<Key, Value, Bool> {
        flipColors(node)
        guard node.left?.left?.metadata == true else { return node }
        let pivot = rotateRight(node)
        flipColors(pivot)
        return pivot
    }

    private func flipColors<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Bool>) {
        node.metadata.toggle()
        node.left?.metadata.toggle()
        node.right?.metadata.toggle()
    }

    private func rotateLeft<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Bool>) -> BinarySearchTreeNode<Key, Value, Bool> {
        let pivot = node.rotateLeft()
        pivot.metadata = node.metadata
        node.metadata = true
        return pivot
    }

    private func rotateRight<Key, Value>(_ node: BinarySearchTreeNode<Key, Value, Bool>) -> BinarySearchTreeNode<Key, Value, Bool> {
        let pivot = node.rotateRight()
        pivot.metadata = node.metadata
        node.metadata = true
        return pivot
    }
}

extension TreeBalancingStrategy where Self == RedBlackTreeBalancingStrategy {
    public static var redBlack: Self { Self() }
}

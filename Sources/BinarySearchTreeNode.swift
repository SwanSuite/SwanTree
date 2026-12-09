//
//  BinarySearchTreeNode.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

/// A mutable node supplied to a balancing strategy during a structural update.
///
/// A strategy must preserve key order and return an acyclic tree with one node per key.
public final class BinarySearchTreeNode<Key: Comparable, Value, Metadata> {
    public private(set) var key: Key
    public internal(set) var value: Value
    public var left: BinarySearchTreeNode?
    public var right: BinarySearchTreeNode?
    public var metadata: Metadata

    public init(key: Key, value: Value, metadata: Metadata) {
        self.key = key
        self.value = value
        self.metadata = metadata
    }

    /// Replaces the key-value pair during a structural update.
    public func replaceEntry(with node: BinarySearchTreeNode) {
        key = node.key
        value = node.value
    }

    /// Rotates left and returns the new subtree root. The strategy updates any metadata.
    public func rotateLeft() -> BinarySearchTreeNode {
        guard let pivot = right else { return self }
        right = pivot.left
        pivot.left = self
        return pivot
    }

    /// Rotates right and returns the new subtree root. The strategy updates any metadata.
    public func rotateRight() -> BinarySearchTreeNode {
        guard let pivot = left else { return self }
        left = pivot.right
        pivot.right = self
        return pivot
    }

    /// Inserts an absent key by ordinary BST descent, then repairs ancestors bottom-up.
    public func inserting(_ inserted: BinarySearchTreeNode, repairing repair: (BinarySearchTreeNode) -> BinarySearchTreeNode = { $0 }) -> BinarySearchTreeNode {
        var path: Path = []
        guard find(inserted.key, recording: &path) == nil else { return self }
        return restore(path, replacingWith: inserted, repairing: repair) ?? inserted
    }

    /// Removes a key by ordinary BST descent, then repairs ancestors bottom-up.
    public func removing(_ key: Key, repairing repair: (BinarySearchTreeNode) -> BinarySearchTreeNode = { $0 }) -> BinarySearchTreeNode? {
        var path: Path = []
        guard let node = find(key, recording: &path) else { return self }
        if node.left != nil, let right = node.right {
            path.append((node, false))
            var successor = right
            while let left = successor.left {
                path.append((successor, true))
                successor = left
            }
            node.replaceEntry(with: successor)
            return restore(path, replacingWith: successor.right, repairing: repair)
        }
        return restore(path, replacingWith: node.left ?? node.right, repairing: repair)
    }

    func updateValue(_ value: Value) -> Value {
        let previous = self.value
        self.value = value
        return previous
    }

    func find(_ key: Key) -> BinarySearchTreeNode? {
        var cursor: BinarySearchTreeNode? = self
        while let node = cursor {
            if key == node.key { return node }
            cursor = key < node.key ? node.left : node.right
        }
        return nil
    }

    private typealias Path = [(node: BinarySearchTreeNode, goesLeft: Bool)]

    private func find(_ key: Key, recording path: inout Path) -> BinarySearchTreeNode? {
        var cursor: BinarySearchTreeNode? = self
        while let node = cursor {
            if key == node.key { return node }
            let goesLeft = key < node.key
            path.append((node, goesLeft))
            cursor = goesLeft ? node.left : node.right
        }
        return nil
    }

    private func restore(
        _ path: Path, replacingWith replacement: BinarySearchTreeNode?, repairing repair: (BinarySearchTreeNode) -> BinarySearchTreeNode
    ) -> BinarySearchTreeNode? {
        var subtree = replacement
        for (node, goesLeft) in path.reversed() {
            if goesLeft {
                node.left = subtree
            } else {
                node.right = subtree
            }
            subtree = repair(node)
        }
        return subtree
    }
}


@available(*, deprecated, renamed: "BinarySearchTreeNode")
public typealias TreeNode<Key: Comparable, Value, Metadata> = BinarySearchTreeNode<Key, Value, Metadata>

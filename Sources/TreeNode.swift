//
//  TreeNode.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

/// A mutable node supplied to a balancing strategy during a structural update.
///
/// A strategy must preserve key order and return an acyclic tree with one node per key.
public final class TreeNode<Key: Comparable, Value, Metadata> {
    public private(set) var key: Key
    public internal(set) var value: Value
    public var left: TreeNode?
    public var right: TreeNode?
    public var metadata: Metadata

    public init(key: Key, value: Value, metadata: Metadata) {
        self.key = key
        self.value = value
        self.metadata = metadata
    }

    /// Replaces the key-value pair during a structural update.
    public func replaceEntry(with node: TreeNode) {
        key = node.key
        value = node.value
    }

    /// Rotates left and returns the new subtree root. The strategy updates any metadata.
    public func rotateLeft() -> TreeNode {
        guard let pivot = right else { return self }
        right = pivot.left
        pivot.left = self
        return pivot
    }

    /// Rotates right and returns the new subtree root. The strategy updates any metadata.
    public func rotateRight() -> TreeNode {
        guard let pivot = left else { return self }
        left = pivot.right
        pivot.right = self
        return pivot
    }

    /// Inserts an absent key by ordinary BST descent, then repairs ancestors bottom-up.
    public func inserting(_ inserted: TreeNode, repairing repair: (TreeNode) -> TreeNode = { $0 }) -> TreeNode {
        var path: Path = []
        guard find(inserted.key, recording: &path) == nil else { return self }
        return restore(path, replacingWith: inserted, repairing: repair) ?? inserted
    }

    /// Removes a key by ordinary BST descent, then repairs ancestors bottom-up.
    public func removing(_ key: Key, repairing repair: (TreeNode) -> TreeNode = { $0 }) -> TreeNode? {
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

    func find(_ key: Key) -> TreeNode? {
        var cursor: TreeNode? = self
        while let node = cursor {
            if key == node.key { return node }
            cursor = key < node.key ? node.left : node.right
        }
        return nil
    }

    private typealias Path = [(node: TreeNode, goesLeft: Bool)]

    private func find(_ key: Key, recording path: inout Path) -> TreeNode? {
        var cursor: TreeNode? = self
        while let node = cursor {
            if key == node.key { return node }
            let goesLeft = key < node.key
            path.append((node, goesLeft))
            cursor = goesLeft ? node.left : node.right
        }
        return nil
    }

    private func restore(
        _ path: Path, replacingWith replacement: TreeNode?, repairing repair: (TreeNode) -> TreeNode
    ) -> TreeNode? {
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

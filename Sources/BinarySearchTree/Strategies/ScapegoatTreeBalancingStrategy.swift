//
//  ScapegoatTreeBalancingStrategy.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Darwin

/// Maintains a scapegoat tree with a balance parameter of 2/3.
///
/// Searches take O(log n) in the worst case. Insertions and removals take
/// O(log n) amortized time and can rebuild the entire tree in O(n).
public struct ScapegoatTreeBalancingStrategy: TreeBalancingStrategy {
    public init() {}

    /// Tracks the largest size since the last full rebuild.
    public struct State {
        fileprivate var maximumCount = 0
    }

    public func makeState() -> State { State() }

    public func insert<Key: Comparable, Value>(
        _ inserted: BinarySearchTreeNode<Key, Value, Void>, into root: BinarySearchTreeNode<Key, Value, Void>?,
        count: Int, state: inout State
    ) -> BinarySearchTreeNode<Key, Value, Void> {
        state.maximumCount = max(state.maximumCount, count)
        let depthLimit = log(Double(state.maximumCount)) / log(1.5)
        var path: [BinarySearchTreeNode<Key, Value, Void>] = []
        var cursor = root
        while let node = cursor {
            path.append(node)
            cursor = inserted.key < node.key ? node.left : node.right
        }

        var subtree = inserted
        var findScapegoat = Double(path.count) > depthLimit
        var childCount = 1
        for node in path.reversed() {
            let descendedLeft = inserted.key < node.key
            if descendedLeft {
                node.left = subtree
            } else {
                node.right = subtree
            }
            subtree = node
            if findScapegoat {
                // Count only the sibling. The previous step already counted the changed child.
                let sibling = descendedLeft ? node.right : node.left
                let subtreeCount = 1 + childCount + size(of: sibling)
                if childCount > twoThirds(of: subtreeCount) {
                    subtree = rebuild(node)
                    findScapegoat = false
                }
                childCount = subtreeCount
            }
        }
        return subtree
    }

    public func remove<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Void>,
        count: Int, state: inout State
    ) -> BinarySearchTreeNode<Key, Value, Void>? {
        let root = root.removing(key)
        if count < state.maximumCount - count {
            state.maximumCount = count
            return root.map(rebuild)
        }
        return root
    }

    private func size<Key, Value>(of node: BinarySearchTreeNode<Key, Value, Void>?) -> Int {
        guard let node else { return 0 }
        return 1 + size(of: node.left) + size(of: node.right)
    }

    private func twoThirds(of count: Int) -> Int {
        (count / 3) * 2 + (count % 3) * 2 / 3
    }

    private func rebuild<Key, Value>(_ root: BinarySearchTreeNode<Key, Value, Void>) -> BinarySearchTreeNode<Key, Value, Void> {
        var nodes: [BinarySearchTreeNode<Key, Value, Void>] = []
        collect(root, into: &nodes)
        return build(nodes[...])
    }

    private func collect<Key, Value>(
        _ node: BinarySearchTreeNode<Key, Value, Void>?, into nodes: inout [BinarySearchTreeNode<Key, Value, Void>]
    ) {
        guard let node else { return }
        collect(node.left, into: &nodes)
        nodes.append(node)
        collect(node.right, into: &nodes)
    }

    private func build<Key, Value>(_ nodes: ArraySlice<BinarySearchTreeNode<Key, Value, Void>>) -> BinarySearchTreeNode<Key, Value, Void> {
        let middle = nodes.startIndex + nodes.count / 2
        let root = nodes[middle]
        root.left = middle > nodes.startIndex ? build(nodes[..<middle]) : nil
        let afterMiddle = middle + 1
        root.right = afterMiddle < nodes.endIndex ? build(nodes[afterMiddle...]) : nil
        return root
    }
}

extension TreeBalancingStrategy where Self == ScapegoatTreeBalancingStrategy {
    public static var scapegoat: Self { Self() }
}

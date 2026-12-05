# SwanTree

[![Swift 6](https://img.shields.io/badge/Swift-6-52B1F4.svg)](https://www.swift.org/)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-52B1F4.svg)](https://www.swift.org/documentation/package-manager/)
![Platforms](https://img.shields.io/badge/platforms-macOS_%7C_iOS_%7C_tvOS_%7C_watchOS-lightgrey.svg)
[![MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

[![Русский](https://img.shields.io/badge/Language-%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-52B1F4.svg)](README.ru.md)

SwanTree is a Swift package for ordered key-value storage in a binary search tree. It uses SwanCore for its locking types.

```swift
import SwanCore
import SwanTree

let tree = BinarySearchTree<Int, String, RWLock>()
tree.updateValue("ten", forKey: 10)
tree.updateValue("five", forKey: 5)

let value = tree.value(forKey: 10)
let entries = tree.inOrder()
let removed = tree.removeValue(forKey: 10)
```

Each key has one value. Updating an existing key replaces its value and returns the previous one. `inOrder()` returns an array in ascending key order. Use `forEachInOrder` to visit entries without building an array. The callback runs under the read lock, so avoid calling tree methods from it.

## Balancing strategies

AVL balancing is the default. It keeps search, insertion, and removal at O(log n) in the worst case. Pass `balancing: .redBlack` to use a left-leaning red-black tree with the same worst-case bounds. Pass `balancing: .unbalanced` to omit rotations. An unbalanced tree can take O(n) per operation.

Pass `balancing: .scapegoat` to balance by rebuilding subtrees. Search is O(log n) in the worst case, and insertions and removals are O(log n) amortized. One update can rebuild the entire tree in O(n) under the write lock.

Pass `balancing: .splay` to move the accessed node (or the last node visited on a miss) to the root. Lookup, insertion of a new key, and removal of an existing key take O(log n) amortized time and O(n) worst-case time. Lookups use the write lock because they can change the tree.

## Custom strategies

Custom strategies conform to `TreeBalancingStrategy` and implement `insert` and `remove`. Each method returns the new root and can rotate nodes, recolor them, or rebuild a subtree. The tree handles locking, lookup, and value replacement. A strategy may define its own `State` for each tree and `NodeMetadata` for each node. Both default to `Void`. Strategies that change the tree during lookup can enable `rebalancesOnAccess` and implement `access`. Those lookups acquire the write lock.

```swift
struct BalanceOnlyOnInsert: TreeBalancingStrategy {
    private let avl = AVLTreeBalancingStrategy()

    func makeNodeMetadata() -> Int { avl.makeNodeMetadata() }

    func insert<Key: Comparable, Value>(
        _ node: TreeNode<Key, Value, Int>, into root: TreeNode<Key, Value, Int>?,
        count: Int, state: inout Void
    ) -> TreeNode<Key, Value, Int> {
        avl.insert(node, into: root, count: count, state: &state)
    }

    func remove<Key: Comparable, Value>(
        _ key: Key, from root: TreeNode<Key, Value, Int>,
        count: Int, state: inout Void
    ) -> TreeNode<Key, Value, Int>? {
        root.removing(key) { node in
            node.metadata = 1 + max(node.left?.metadata ?? 0, node.right?.metadata ?? 0)
            return node
        }
    }
}

let customTree = BinarySearchTree<Int, String, RWLock>(balancing: BalanceOnlyOnInsert())
```

Use a synchronizing lock such as `RWLock` when sharing the tree across threads. With `VoidLock`, confine access to one context or synchronize it externally. Keys must retain their sort order while stored in the tree.

## Requirements

Requires Swift 6, macOS 13+, iOS 16+, tvOS 16+, or watchOS 9+.

## Installation

Add the package in Xcode and link the `SwanTree` product, or add this dependency to your Swift package.

```swift
.package(url: "https://github.com/SwanSuite/SwanTree", from: "1.0.0")
```

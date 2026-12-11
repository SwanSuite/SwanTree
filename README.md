# SwanTree

[![Swift 6](https://img.shields.io/badge/Swift-6-F49124.svg)](https://www.swift.org/)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-52B1F4.svg)](https://www.swift.org/documentation/package-manager/)
[![Platforms](https://img.shields.io/badge/platforms-macOS_%7C_iOS_%7C_tvOS_%7C_watchOS-52B1F4.svg)](#requirements)
![Repository Size](https://img.shields.io/github/repo-size/SwanSuite/SwanTree?color=lightgray)
[![GitHub release](https://img.shields.io/github/v/release/SwanSuite/SwanTree?color=52B1F4)](https://github.com/SwanSuite/SwanTree/releases)

[![Русский](https://img.shields.io/badge/Language-%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-52B1F4.svg)](README.ru.md)

## Requirements

Swift 6.0 or later.

| Platform | Minimum version |
| --- | ---: |
| iOS | 13 |
| macOS | 10.15 |
| tvOS | 13 |
| watchOS | 6 |

## Installation

Add the package in Xcode and link the `SwanTree` product, or add this dependency to your Swift package.

```swift
.package(url: "https://github.com/SwanSuite/SwanTree", from: "1.3.0")
```

## Overview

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

## Count active connections by room

Use `updateValue(forKey:inserting:removeIf:)` to count active connections by room, even when events arrive on different threads. The tree holds its write lock throughout each update, including any rebalancing.

```swift
import SwanCore
import SwanTree

let connections = BinarySearchTree<String, Int, RWLock>()

func connected(to room: String) {
    connections.updateValue(forKey: room, inserting: 1) { count in
        count += 1
        return false
    }
}

func disconnected(from room: String) {
    connections.updateValue(forKey: room) { count in
        count -= 1
        return count == 0
    }
}

connected(to: "lobby")
connected(to: "lobby")
precondition(connections.value(forKey: "lobby") == 2)

disconnected(from: "lobby")
precondition(connections.value(forKey: "lobby") == 1)

disconnected(from: "lobby")
precondition(connections.value(forKey: "lobby") == nil)
```

The first connection inserts `1`. The closure runs only for an existing room. Returning `false` keeps the updated count, and returning `true` removes the room. A disconnect for an absent room leaves the tree unchanged.

## Prefix search with Trie

Use `Trie<Key, Value, Lock>` to store values by collection key and find them by element prefix. For example, `Trie<String, Value, Lock>` follows characters and `Trie<[UInt8], Value, Lock>` follows bytes. A bucket stores key suffixes in an array until it exceeds `bucketCapacity`. The trie then groups the entries by their next element. Empty branches are removed when their last key is deleted.

Choose `RWLock` for concurrent reads, `OSAllocatedUnfairLock<Void>` for exclusive access, or `VoidLock` for single-context or externally synchronized use.

The optional normalization closure is applied to keys and queries. Equal normalized keys share one entry. Keep the closure deterministic and safe to call concurrently. Prefix results have unspecified order, and an empty normalized prefix matches every key.

```swift
import Foundation
import SwanCore
import SwanTree

let names = Trie<String, String, RWLock>(bucketCapacity: 8) { key in
    key.folding(options: [.caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
}

names.updateValue("Кот", forKey: "Кот")
names.updateValue("Котик", forKey: "Котик")
names.updateValue("Кит", forKey: "Кит")

let matches = names.values(withPrefix: "КОТ") // "Кот" and "Котик"
```

## Balancing strategies

AVL balancing is the default. It keeps search, insertion, and removal at O(log n) in the worst case. Pass `balancing: .redBlack` to use a left-leaning red-black tree with the same worst-case bounds. Pass `balancing: .unbalanced` to omit rotations. An unbalanced tree can take O(n) per operation.

Pass `balancing: .scapegoat` to balance by rebuilding subtrees. Search is O(log n) in the worst case, and insertions and removals are O(log n) amortized. One update can rebuild the entire tree in O(n) under the write lock.

Pass `balancing: .splay` to move the accessed node (or the last node visited on a miss) to the root. Lookup, insertion of a new key, and removal of an existing key take O(log n) amortized time and O(n) worst-case time. Lookups use the write lock because they can change the tree.

## Custom strategies

`BinarySearchTree.Node<Metadata>` names the node type for a concrete tree. Custom strategies use `BinarySearchTreeNode<Key, Value, Metadata>` in their generic signatures, since nodes are shared across lock types.

Custom strategies conform to `TreeBalancingStrategy` and implement `insert` and `remove`. Each method returns the new root and can rotate nodes, recolor them, or rebuild a subtree. The tree handles locking, lookup, and value replacement. A strategy may define its own `State` for each tree and `NodeMetadata` for each node. Both default to `Void`. Strategies that change the tree during lookup can enable `rebalancesOnAccess` and implement `access`. Those lookups acquire the write lock.

```swift
struct BalanceOnlyOnInsert: TreeBalancingStrategy {
    private let avl = AVLTreeBalancingStrategy()

    func makeNodeMetadata() -> Int { avl.makeNodeMetadata() }

    func insert<Key: Comparable, Value>(
        _ node: BinarySearchTreeNode<Key, Value, Int>, into root: BinarySearchTreeNode<Key, Value, Int>?,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Int> {
        avl.insert(node, into: root, count: count, state: &state)
    }

    func remove<Key: Comparable, Value>(
        _ key: Key, from root: BinarySearchTreeNode<Key, Value, Int>,
        count: Int, state: inout Void
    ) -> BinarySearchTreeNode<Key, Value, Int>? {
        root.removing(key) { node in
            node.metadata = 1 + max(node.left?.metadata ?? 0, node.right?.metadata ?? 0)
            return node
        }
    }
}

let customTree = BinarySearchTree<Int, String, RWLock>(balancing: BalanceOnlyOnInsert())
```

Use a synchronizing lock such as `RWLock` when sharing the tree across threads. With `VoidLock`, confine access to one context or synchronize it externally. Keys must retain their sort order while stored in the tree.

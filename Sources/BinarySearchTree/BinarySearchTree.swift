//
//  BinarySearchTree.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

/// An ordered map with one value per key.
///
/// The lock protects the entire tree. Use a synchronizing lock when sharing the tree across
/// threads. With `VoidLock`, confine the tree to one context or synchronize access externally.
/// Keys must have a stable total order while stored in the tree.
public final class BinarySearchTree<Key: Comparable & Sendable, Value: Sendable, Lock: RWLocking>: @unchecked Sendable {
    /// The strategy used by this tree.
    public let balancing: any TreeBalancingStrategy

    private let lock = Lock()
    /// Whether a lookup can update the tree's shape.
    public let rebalancesOnLookup: Bool
    private let storage: any TreeStorage<Key, Value>

    /// Creates an empty tree. AVL is the default.
    public init(balancing: any TreeBalancingStrategy = .avl) {
        self.balancing = balancing
        self.rebalancesOnLookup = balancing.rebalancesOnAccess
        self.storage = Self.makeStorage(balancing)
    }

    private static func makeStorage<Strategy: TreeBalancingStrategy>(
        _ strategy: Strategy
    ) -> any TreeStorage<Key, Value> {
        StrategyTreeStorage<Key, Value, Strategy>(strategy)
    }

    /// The number of stored key-value pairs.
    public var count: Int {
        lock.readLock()
        defer { lock.unlock() }
        return storage.count
    }

    /// Whether the tree contains no entries.
    public var isEmpty: Bool { count == 0 }

    /// Returns the value for the key, or `nil` if the key is absent.
    public func value(forKey key: Key) -> Value? {
        if rebalancesOnLookup {
            lock.writeLock()
            defer { lock.unlock() }
            return storage.accessValue(forKey: key)
        }

        lock.readLock()
        defer { lock.unlock() }

        return storage.value(forKey: key)
    }

    /// Inserts or replaces a value. Returns the previous value if the key was present.
    @discardableResult
    public func updateValue(_ value: Value, forKey key: Key) -> Value? {
        lock.writeLock()
        defer { lock.unlock() }

        return storage.updateValue(value, forKey: key)
    }

    /// Modifies a stored value in place under the write lock. Returns nil for a missing key.
    /// The callback must not reenter the tree.
    public func withValue<Result>(forKey key: Key, _ body: (inout Value) throws -> Result) rethrows -> Result? {
        lock.writeLock()
        defer { lock.unlock() }
        return try storage.withValue(forKey: key, body)
    }

    /// Updates the entry under one write lock, including any insertion, removal, and rebalancing.
    ///
    /// For an existing key, passes its value to `removeIf` in place and removes the entry
    /// if the callback returns true. Changes made before a throw remain in the stored value.
    /// For a missing key, evaluates `initialValue` and inserts it if present.
    /// Neither callback may reenter the tree.
    public func updateValue(
        forKey key: Key,
        inserting initialValue: @autoclosure () -> Value? = nil,
        removeIf: (inout Value) throws -> Bool
    ) rethrows {
        lock.writeLock()
        defer { lock.unlock() }

        try storage.updateValue(forKey: key, inserting: initialValue, removeIf: removeIf)
    }

    /// Removes the value for the key. Returns `nil` if the key was absent.
    @discardableResult
    public func removeValue(forKey key: Key) -> Value? {
        lock.writeLock()
        defer { lock.unlock() }

        return storage.removeValue(forKey: key)
    }

    /// Returns a snapshot of the entries in ascending key order.
    public func inOrder() -> [(key: Key, value: Value)] {
        lock.readLock()
        defer { lock.unlock() }

        return storage.inOrder()
    }

    /// Visits entries in ascending key order without building a snapshot.
    ///
    /// The callback runs under the read lock. Do not call back into the tree from it.
    public func forEachInOrder(_ body: (Key, Value) throws -> Void) rethrows {
        lock.readLock()
        defer { lock.unlock() }
        try storage.forEachInOrder(body)
    }

    func root<Strategy: TreeBalancingStrategy>(
        using strategy: Strategy.Type
    ) -> Node<Strategy.NodeMetadata>? {
        (storage as? StrategyTreeStorage<Key, Value, Strategy>)?.root
    }
}

extension BinarySearchTree {
    /// A node used by this tree's balancing strategies, independent of its lock.
    public typealias Node<Metadata> = BinarySearchTreeNode<Key, Value, Metadata>
}

private protocol TreeStorage<Key, Value>: AnyObject {
    associatedtype Key
    associatedtype Value

    var count: Int { get }
    func value(forKey key: Key) -> Value?
    func accessValue(forKey key: Key) -> Value?
    func updateValue(_ value: Value, forKey key: Key) -> Value?
    func withValue<Result>(forKey key: Key, _ body: (inout Value) throws -> Result) rethrows -> Result?
    func updateValue(
        forKey key: Key,
        inserting initialValue: () -> Value?,
        removeIf: (inout Value) throws -> Bool
    ) rethrows
    func removeValue(forKey key: Key) -> Value?
    func inOrder() -> [(key: Key, value: Value)]
    func forEachInOrder(_ body: (Key, Value) throws -> Void) rethrows
}

private final class StrategyTreeStorage<Key: Comparable, Value, Strategy: TreeBalancingStrategy>: TreeStorage {
    typealias Node = BinarySearchTreeNode<Key, Value, Strategy.NodeMetadata>

    private let strategy: Strategy
    private var state: Strategy.State
    private(set) var root: Node?
    private(set) var count = 0

    init(_ strategy: Strategy) {
        self.strategy = strategy
        self.state = strategy.makeState()
    }

    func value(forKey key: Key) -> Value? {
        guard let node = root?.find(key) else { return nil }
        return .some(node.value)
    }

    func accessValue(forKey key: Key) -> Value? {
        let value = value(forKey: key)
        root = strategy.access(key, root: root, count: count, state: &state)
        return value
    }

    func updateValue(_ value: Value, forKey key: Key) -> Value? {
        if let node = root?.find(key) {
            return .some(node.updateValue(value))
        }

        insertNewValue(value, forKey: key)
        return nil
    }

    func withValue<Result>(forKey key: Key, _ body: (inout Value) throws -> Result) rethrows -> Result? {
        guard let node = root?.find(key) else { return nil }
        return .some(try body(&node.value))
    }

    func updateValue(
        forKey key: Key,
        inserting initialValue: () -> Value?,
        removeIf: (inout Value) throws -> Bool
    ) rethrows {
        if let root, let node = root.find(key) {
            if try removeIf(&node.value) {
                removeExistingKey(key, from: root)
            }
        } else if let value = initialValue() {
            insertNewValue(value, forKey: key)
        }
    }

    func removeValue(forKey key: Key) -> Value? {
        guard let root, let node = root.find(key) else { return nil }
        let value = node.value
        removeExistingKey(key, from: root)
        return .some(value)
    }

    func inOrder() -> [(key: Key, value: Value)] {
        var entries: [(key: Key, value: Value)] = []
        entries.reserveCapacity(count)
        forEachInOrder { entries.append(($0, $1)) }
        return entries
    }

    func forEachInOrder(_ body: (Key, Value) throws -> Void) rethrows {
        var path: [Node] = []
        var cursor = root
        while cursor != nil || !path.isEmpty {
            if let node = cursor {
                path.append(node)
                cursor = node.left
            } else if let node = path.popLast() {
                try body(node.key, node.value)
                cursor = node.right
            }
        }
    }

    private func insertNewValue(_ value: Value, forKey key: Key) {
        let node = Node(key: key, value: value, metadata: strategy.makeNodeMetadata())
        root = strategy.insert(node, into: root, count: count + 1, state: &state)
        count += 1
    }

    private func removeExistingKey(_ key: Key, from root: Node) {
        self.root = strategy.remove(key, from: root, count: count - 1, state: &state)
        count -= 1
    }

    deinit {
        // Release a skewed tree iteratively to keep ARC teardown off the call stack.
        var pending: [Node] = []
        if let root { pending.append(root) }
        root = nil
        while let node = pending.popLast() {
            if let left = node.left { pending.append(left) }
            if let right = node.right { pending.append(right) }
            node.left = nil
            node.right = nil
        }
    }
}

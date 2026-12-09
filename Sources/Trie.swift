//
//  Trie.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import SwanCore

/// Maps normalized collection keys to values and finds matches by element prefix.
///
/// Unbranched key suffixes are kept in arrays. An array splits by its next element
/// when it grows past the configured capacity. Reads and writes use the selected lock.
/// With `VoidLock`, confine the trie to one context or synchronize access externally.
public final class Trie<Key: Collection & Sendable, Value: Sendable, Lock: RWLocking>: @unchecked Sendable
where Key.Element: Hashable & Sendable, Key.SubSequence: Sendable {
    private typealias Symbol = Key.Element
    private typealias Suffix = Key.SubSequence

    private let lock = Lock()
    private let root = Node()
    private let bucketCapacity: Int
    private let normalize: @Sendable (Key) -> Key
    private var entryCount = 0

    /// The capacity must be positive. Normalization defaults to the identity transform.
    /// The transform runs before acquiring the trie lock. It must return consistent
    /// results for the same input and support concurrent calls.
    public init(
        bucketCapacity: Int = 16,
        normalize: @escaping @Sendable (Key) -> Key = { $0 }
    ) {
        precondition(bucketCapacity > 0, "Bucket capacity must be positive")
        self.bucketCapacity = bucketCapacity
        self.normalize = normalize
    }

    /// The number of distinct normalized keys.
    public var count: Int {
        lock.readLock()
        defer { lock.unlock() }
        return entryCount
    }

    /// Returns the value for the normalized key, or nil if it is absent.
    public func value(forKey key: Key) -> Value? {
        let key = normalize(key)
        lock.readLock()
        defer { lock.unlock() }

        guard let (node, suffix) = findNode(for: key) else { return nil }
        if suffix.isEmpty { return node.value }
        return node.entries.first { $0.suffix.elementsEqual(suffix) }.map { $0.value }
    }

    /// Inserts or replaces a value. Returns the previous value for the normalized key.
    @discardableResult
    public func updateValue(_ value: Value, forKey key: Key) -> Value? {
        var suffix = normalize(key)[...]
        lock.writeLock()
        defer { lock.unlock() }

        var node = root
        while let symbol = suffix.first, !node.children.isEmpty {
            node = node.child(for: symbol)
            suffix = suffix.dropFirst()
        }

        if suffix.isEmpty {
            let previous = node.value
            node.value = .some(value)
            if previous == nil { entryCount += 1 }
            return previous
        }
        if let position = node.entries.firstIndex(where: { $0.suffix.elementsEqual(suffix) }) {
            let previous = node.entries[position].value
            node.entries[position].value = value
            return .some(previous)
        }

        node.entries.append(Entry(suffix: suffix, value: value))
        entryCount += 1
        splitOverfullBuckets(startingAt: node)
        return nil
    }

    /// Removes the normalized key and returns its value if present.
    @discardableResult
    public func removeValue(forKey key: Key) -> Value? {
        var suffix = normalize(key)[...]
        lock.writeLock()
        defer { lock.unlock() }

        var node = root
        var ancestors: [(node: Node, symbol: Symbol)] = []
        while let symbol = suffix.first, !node.children.isEmpty {
            guard let child = node.children[symbol] else { return nil }
            ancestors.append((node, symbol))
            node = child
            suffix = suffix.dropFirst()
        }

        let removed: Value
        if suffix.isEmpty {
            guard let value = node.value else { return nil }
            removed = value
            node.value = nil
        } else {
            guard let position = node.entries.firstIndex(where: { $0.suffix.elementsEqual(suffix) }) else { return nil }
            removed = node.entries.remove(at: position).value
        }
        entryCount -= 1

        while node.isEmpty, let (parent, symbol) = ancestors.popLast() {
            parent.children.removeValue(forKey: symbol)
            node = parent
        }
        return .some(removed)
    }

    /// Returns values whose normalized keys start with the normalized prefix.
    /// An empty normalized prefix matches every key. Result order is unspecified.
    public func values(withPrefix prefix: Key) -> [Value] {
        let prefix = normalize(prefix)
        lock.readLock()
        defer { lock.unlock() }

        guard let (node, suffix) = findNode(for: prefix) else { return [] }
        if !suffix.isEmpty {
            return node.entries.compactMap { entry in
                entry.suffix.starts(with: suffix) ? .some(entry.value) : nil
            }
        }

        var values: [Value] = []
        var pending = [node]
        while let current = pending.popLast() {
            if let value = current.value { values.append(value) }
            values.append(contentsOf: current.entries.lazy.map(\.value))
            pending.append(contentsOf: current.children.values)
        }
        return values
    }

    private func findNode(for key: Key) -> (Node, Suffix)? {
        var node = root
        var suffix = key[...]
        while let symbol = suffix.first, !node.children.isEmpty {
            guard let child = node.children[symbol] else { return nil }
            node = child
            suffix = suffix.dropFirst()
        }
        return (node, suffix)
    }

    private func splitOverfullBuckets(startingAt node: Node) {
        guard node.entries.count > bucketCapacity else { return }
        var pending = [node]
        while let current = pending.popLast() {
            for entry in current.entries {
                guard let symbol = entry.suffix.first else { continue }
                let child = current.child(for: symbol)
                let suffix = entry.suffix.dropFirst()
                if suffix.isEmpty {
                    child.value = .some(entry.value)
                } else {
                    child.entries.append(Entry(suffix: suffix, value: entry.value))
                }
            }
            current.entries.removeAll()
            for child in current.children.values where child.entries.count > bucketCapacity {
                pending.append(child)
            }
        }
    }

    deinit {
        var pending = [root]
        while let node = pending.popLast() {
            pending.append(contentsOf: node.children.values)
            node.children.removeAll()
        }
    }

    private struct Entry {
        let suffix: Suffix
        var value: Value
    }

    private final class Node {
        var value: Value?
        var entries: [Entry] = []
        var children: [Symbol: Node] = [:]

        var isEmpty: Bool { value == nil && entries.isEmpty && children.isEmpty }

        func child(for symbol: Symbol) -> Node {
            if let child = children[symbol] { return child }
            let child = Node()
            children[symbol] = child
            return child
        }
    }
}

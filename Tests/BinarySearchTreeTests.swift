//
//  BinarySearchTreeTests.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Darwin
import Dispatch
import SwanCore
@testable import SwanTree
import Testing

struct BinarySearchTreeTests {
    private typealias Tree = BinarySearchTree<Int, String, RWLock>

    @Test
    func nodeTypeIsSharedByTreesWithDifferentLocks() {
        let node = BinarySearchTree<Int, String, VoidLock>.Node<Int>(key: 1, value: "one", metadata: 2)
        let sharedNode: Tree.Node<Int> = node
        #expect(sharedNode === node)
        #expect(sharedNode.metadata == 2)
    }

    @Test
    func updatesReplaceTheValueWithoutAddingASecondKey() {
        let tree = Tree()
        #expect(tree.isEmpty)
        #expect(tree.value(forKey: 10) == nil)
        #expect(tree.removeValue(forKey: 10) == nil)
        #expect(tree.updateValue("first", forKey: 10) == nil)
        #expect(tree.updateValue("second", forKey: 10) == "first")
        #expect(tree.value(forKey: 10) == "second")
        #expect(tree.count == 1)
        #expect(tree.removeValue(forKey: 10) == "second")
        #expect(tree.isEmpty)
        #expect(tree.inOrder().isEmpty)
    }

    @Test
    func optionalValueDistinguishesStoredNilFromAMissingKey() {
        let tree = BinarySearchTree<Int, String?, RWLock>()
        #expect(tree.updateValue(nil, forKey: 1) == nil)
        #expect(tree.value(forKey: 1) == .some(nil))
        #expect(tree.updateValue("new", forKey: 1) == .some(nil))
        #expect(tree.removeValue(forKey: 1) == .some("new"))
        #expect(tree.value(forKey: 1) == nil)
    }

    @Test
    func atomicUpdateCanInsertStoredNilModifyAndRemove() {
        let tree = BinarySearchTree<Int, String?, RWLock>()

        tree.updateValue(forKey: 1, inserting: .some(nil)) { _ in
            Issue.record("The key did not exist")
            return false
        }
        #expect(tree.value(forKey: 1) == .some(nil))
        #expect(tree.count == 1)

        func unexpectedReplacement() -> String? {
            Issue.record("An existing key does not need an initial value")
            return "replacement"
        }
        tree.updateValue(forKey: 1, inserting: unexpectedReplacement()) { value in
            #expect(value == nil)
            value = "updated"
            return false
        }
        #expect(tree.value(forKey: 1) == "updated")
        tree.updateValue(forKey: 1, removeIf: { $0 == "updated" })
        tree.updateValue(forKey: 1) { _ in
            Issue.record("The key was removed")
            return false
        }
        #expect(tree.isEmpty)
    }

    @Test
    func concurrentUpdatesCreateAndIncrementOneEntry() {
        let tree = BinarySearchTree<Int, Int, RWLock>()
        DispatchQueue.concurrentPerform(iterations: 500) { _ in
            tree.updateValue(forKey: 1, inserting: 1) { value in
                value += 1
                return false
            }
        }
        #expect(tree.count == 1)
        #expect(tree.value(forKey: 1) == 500)
    }

    @Test(arguments: [[3, 2, 1], [1, 2, 3], [3, 1, 2], [1, 3, 2]])
    func avlRepairsEachInsertionRotation(keys: [Int]) {
        let tree = Tree()
        for key in keys {
            tree.updateValue(String(key), forKey: key)
            _ = validate(tree.root(using: AVLTreeBalancingStrategy.self), avl: true)
        }

        #expect(tree.balancing is AVLTreeBalancingStrategy)
        #expect(tree.root(using: AVLTreeBalancingStrategy.self)?.key == 2)
        #expect(tree.inOrder().map(\.key) == [1, 2, 3])
    }

    @Test
    func avlMaintainsItsInvariantsDuringInsertionAndRemoval() {
        let tree = Tree()
        let size = 160
        var expected: [Int: String] = [:]
        for key in 0..<size {
            expected[key] = "item-\(key)"
            tree.updateValue("item-\(key)", forKey: key)
            _ = validate(tree.root(using: AVLTreeBalancingStrategy.self), avl: true)
        }

        let snapshot = tree.inOrder()
        #expect(snapshot.map(\.key) == Array(0..<size))
        for index in 0..<size {
            let key = index * 73 % size
            let previous = expected.removeValue(forKey: key)
            #expect(tree.removeValue(forKey: key) == previous)
            #expect(tree.count == expected.count)
            let entries = tree.inOrder()
            let keys = expected.keys.sorted()
            #expect(entries.map(\.key) == keys)
            #expect(entries.map(\.value) == keys.compactMap { expected[$0] })
            _ = validate(tree.root(using: AVLTreeBalancingStrategy.self), avl: true)
        }
        #expect(tree.isEmpty)
        #expect(snapshot.count == size)
    }

    @Test(arguments: [1, 73, 159])
    func redBlackMaintainsItsInvariantsDuringInsertionAndRemoval(step: Int) throws {
        let tree = Tree(balancing: .redBlack)
        let size = 160
        var expected: [Int: String] = [:]
        for index in 0..<size {
            let key = index * step % size
            expected[key] = String(key)
            #expect(tree.updateValue(String(key), forKey: key) == nil)
            validateRedBlack(tree, expected: expected)
        }

        #expect(tree.updateValue("replacement", forKey: 0) == "0")
        expected[0] = "replacement"
        #expect(tree.removeValue(forKey: -1) == nil)
        validateRedBlack(tree, expected: expected)

        for index in 0..<size {
            let key: Int
            if step == 73 {
                let root = try #require(tree.root(using: RedBlackTreeBalancingStrategy.self))
                key = root.key
            } else {
                key = (size - 1 - index) * step % size
            }
            let previous = expected.removeValue(forKey: key)
            #expect(tree.removeValue(forKey: key) == previous)
            validateRedBlack(tree, expected: expected)
        }
    }

    private func validateRedBlack(_ tree: Tree, expected: [Int: String]) {
        #expect(tree.root(using: RedBlackTreeBalancingStrategy.self)?.metadata != true)
        #expect(tree.count == expected.count)
        let entries = tree.inOrder()
        let keys = expected.keys.sorted()
        #expect(entries.map(\.key) == keys)
        #expect(entries.map(\.value) == keys.compactMap { expected[$0] })
        _ = validate(tree.root(using: RedBlackTreeBalancingStrategy.self))
        _ = blackHeight(tree.root(using: RedBlackTreeBalancingStrategy.self))
    }

    private func blackHeight(_ node: BinarySearchTreeNode<Int, String, Bool>?) -> Int {
        guard let node else { return 0 }
        #expect(node.right?.metadata != true)
        if node.metadata {
            #expect(node.left?.metadata != true)
        }
        let left = blackHeight(node.left)
        let right = blackHeight(node.right)
        #expect(left == right)
        return left + (node.metadata ? 0 : 1)
    }

    @Test
    func scapegoatRebuildsAfterSortedInsertionAndBulkRemoval() {
        let strategy: ScapegoatTreeBalancingStrategy = .scapegoat
        let tree = Tree(balancing: strategy)
        let size = 192
        for key in 0..<size {
            #expect(tree.updateValue(String(key), forKey: key) == nil)
            let height = validate(tree.root(using: ScapegoatTreeBalancingStrategy.self))
            #expect(Double(height - 1) <= log(Double(key + 1)) / log(1.5))
        }

        // A shared strategy must not give the second tree the first tree's high-water mark.
        let other = Tree(balancing: strategy)
        for key in 0..<24 {
            other.updateValue(String(key), forKey: key)
        }
        let otherHeight = validate(other.root(using: ScapegoatTreeBalancingStrategy.self))
        #expect(Double(otherHeight - 1) <= log(24.0) / log(1.5))

        #expect(tree.updateValue("new", forKey: size - 1) == String(size - 1))
        #expect(tree.removeValue(forKey: -1) == nil)
        for key in 0...size / 2 {
            #expect(tree.removeValue(forKey: key) == String(key))
            _ = validate(tree.root(using: ScapegoatTreeBalancingStrategy.self))
        }
        let remaining = Array((size / 2 + 1)..<size)
        #expect(tree.count == remaining.count)
        #expect(tree.root(using: ScapegoatTreeBalancingStrategy.self)?.key == remaining[remaining.count / 2])
        #expect(tree.inOrder().map(\.key) == remaining)
        #expect(tree.value(forKey: size - 1) == "new")

        for key in remaining {
            #expect(tree.removeValue(forKey: key) == (key == size - 1 ? "new" : String(key)))
        }
        #expect(tree.isEmpty)
        #expect(tree.root(using: ScapegoatTreeBalancingStrategy.self) == nil)
        #expect(tree.updateValue("again", forKey: 0) == nil)
        #expect(tree.value(forKey: 0) == "again")
    }

    @Test
    func splayPromotesAccessedNodesAndPreservesEntriesDuringRemoval() {
        let tree = Tree(balancing: .splay)
        let size = 160
        for index in 0..<size {
            let key = 2 * (index * 73 % size)
            #expect(tree.updateValue(String(key), forKey: key) == nil)
            #expect(tree.root(using: SplayTreeBalancingStrategy.self)?.key == key)
        }

        for key in [-1, 200, 17, 100, 319, 0, 159] {
            var last: Int?
            var cursor = tree.root(using: SplayTreeBalancingStrategy.self)
            while let node = cursor {
                last = node.key
                if key == node.key { break }
                cursor = key < node.key ? node.left : node.right
            }
            let expected = key >= 0 && key < size * 2 && key.isMultiple(of: 2) ? String(key) : nil
            #expect(tree.value(forKey: key) == expected)
            #expect(tree.root(using: SplayTreeBalancingStrategy.self)?.key == last)
            #expect(tree.inOrder().map(\.key) == (0..<size).map { $0 * 2 })
        }

        var remaining = Set((0..<size).map { $0 * 2 })
        for index in 0..<size {
            let key = 2 * (index * 97 % size)
            #expect(tree.removeValue(forKey: key) == String(key))
            remaining.remove(key)
            #expect(tree.count == remaining.count)
            #expect(tree.inOrder().map(\.key) == remaining.sorted())
        }
        #expect(tree.root(using: SplayTreeBalancingStrategy.self) == nil)
        #expect(tree.value(forKey: 10) == nil)
    }

    @Test
    func unbalancedStrategyDoesNotRotateAndReconnectsSuccessorChildren() {
        let line = Tree(balancing: .unbalanced)
        for key in 1...8 {
            line.updateValue(String(key), forKey: key)
        }
        #expect(line.root(using: UnbalancedTreeStrategy.self)?.key == 1)
        #expect(validate(line.root(using: UnbalancedTreeStrategy.self)) == 8)

        let tree = Tree(balancing: .unbalanced)
        for key in [40, 20, 60, 50, 70, 55] {
            tree.updateValue(String(key), forKey: key)
        }
        #expect(tree.removeValue(forKey: 40) == "40")
        #expect(tree.root(using: UnbalancedTreeStrategy.self)?.key == 50)
        #expect(tree.value(forKey: 55) == "55")
        #expect(tree.inOrder().map(\.key) == [20, 50, 55, 60, 70])
        _ = validate(tree.root(using: UnbalancedTreeStrategy.self))
    }

    @Test
    func injectedStrategyCanChooseDifferentRotationsForInsertionAndRemoval() {
        let tree = Tree(balancing: CustomStrategy())
        for key in [2, 1, 3] {
            tree.updateValue(String(key), forKey: key)
        }

        #expect(tree.root(using: CustomStrategy.self)?.key == 1)
        #expect(tree.updateValue("new", forKey: 3) == "3")
        #expect(tree.removeValue(forKey: 4) == nil)
        #expect(tree.root(using: CustomStrategy.self)?.key == 1)
        #expect(tree.removeValue(forKey: 3) == "new")
        #expect(tree.root(using: CustomStrategy.self)?.key == 2)
        #expect(tree.root(using: CustomStrategy.self)?.metadata == "removed at 4")
        #expect(tree.inOrder().map(\.key) == [1, 2])
        _ = validate(tree.root(using: CustomStrategy.self))
        #expect(tree.value(forKey: 1) == "1")
        #expect(tree.root(using: CustomStrategy.self)?.key == 1)
        #expect(tree.value(forKey: 4) == nil)
    }

    private struct CustomStrategy: TreeBalancingStrategy {
        let rebalancesOnAccess = true

        func access<Key: Comparable, Value>(
            _ key: Key, root: BinarySearchTreeNode<Key, Value, String>?,
            count: Int, state: inout Int
        ) -> BinarySearchTreeNode<Key, Value, String>? {
            guard let root, root.left?.key == key else { return root }
            return root.rotateRight()
        }

        func makeState() -> Int { 0 }
        func makeNodeMetadata() -> String { "" }

        func insert<Key: Comparable, Value>(
            _ node: BinarySearchTreeNode<Key, Value, String>, into root: BinarySearchTreeNode<Key, Value, String>?,
            count: Int, state: inout Int
        ) -> BinarySearchTreeNode<Key, Value, String> {
            state += 1
            node.metadata = "inserted at \(state)"
            return root?.inserting(node) { ancestor in
                ancestor.left != nil && ancestor.right == nil ? ancestor.rotateRight() : ancestor
            } ?? node
        }

        func remove<Key: Comparable, Value>(
            _ key: Key, from root: BinarySearchTreeNode<Key, Value, String>,
            count: Int, state: inout Int
        ) -> BinarySearchTreeNode<Key, Value, String>? {
            state += 1
            let root = root.removing(key) { ancestor in
                ancestor.left == nil && ancestor.right != nil ? ancestor.rotateLeft() : ancestor
            }
            root?.metadata = "removed at \(state)"
            return root
        }
    }

    @Test
    func concurrentWritersKeepEveryEntry() async {
        let tree = Tree()
        await withTaskGroup(of: Void.self) { writers in
            for worker in 0..<4 {
                writers.addTask {
                    for index in 0..<50 {
                        let key = worker * 50 + index
                        tree.updateValue(String(key), forKey: key)
                        #expect(tree.value(forKey: key) == String(key))
                    }
                }
            }
        }

        #expect(tree.count == 200)
        #expect(tree.inOrder().map(\.key) == Array(0..<200))
        _ = validate(tree.root(using: AVLTreeBalancingStrategy.self), avl: true)
    }

    private func validate<Metadata>(
        _ node: BinarySearchTreeNode<Int, String, Metadata>?,
        lower: Int? = nil,
        upper: Int? = nil,
        avl: Bool = false
    ) -> Int {
        guard let node else { return 0 }
        if let lower { #expect(lower < node.key) }
        if let upper { #expect(node.key < upper) }
        let left = validate(node.left, lower: lower, upper: node.key, avl: avl)
        let right = validate(node.right, lower: node.key, upper: upper, avl: avl)
        let height = 1 + max(left, right)
        if avl {
            #expect(node.metadata as? Int == height)
            #expect(abs(left - right) <= 1)
        }
        return height
    }
}

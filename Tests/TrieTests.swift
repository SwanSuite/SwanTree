//
//  TrieTests.swift
//  SwanTree
//
//  Copyright © 2026 SwanSuite. Licensed under the MIT License.
//

import Dispatch
import os
import SwanCore
import SwanTree
import Testing

struct TrieTests {
    @Test(arguments: [1, 2, 16])
    func findsPrefixesAcrossBranchesAndSuffixArrays(capacity: Int) {
        let trie = Trie<String, Int, RWLock>(bucketCapacity: capacity)
        let keys = ["", "кот", "котик", "котлета", "котёнок", "кит", "собака"]
        for (index, key) in keys.enumerated() {
            #expect(trie.updateValue(index, forKey: key) == nil)
        }

        #expect(trie.count == keys.count)
        #expect(Set(trie.values(withPrefix: "")) == Set(keys.indices))
        #expect(Set(trie.values(withPrefix: "ко")) == [1, 2, 3, 4])
        #expect(Set(trie.values(withPrefix: "кот")) == [1, 2, 3, 4])
        #expect(trie.values(withPrefix: "котл") == [3])
        #expect(trie.values(withPrefix: "кошка").isEmpty)
        #expect(trie.value(forKey: "ко") == nil)
        #expect(trie.value(forKey: "") == 0)
    }

    @Test
    func normalizesInsertionLookupPrefixesAndRemoval() {
        let trie = Trie<String, Int, VoidLock>(bucketCapacity: 1) { $0.lowercased() }
        trie.updateValue(1, forKey: "КОТ")
        trie.updateValue(2, forKey: "Котик")

        #expect(trie.updateValue(3, forKey: "кот") == 1)
        #expect(trie.count == 2)
        #expect(trie.value(forKey: "КоТ") == 3)
        #expect(Set(trie.values(withPrefix: "КОТ")) == [2, 3])
        #expect(trie.removeValue(forKey: "КОТ") == 3)
        #expect(trie.values(withPrefix: "кот") == [2])
        #expect(trie.removeValue(forKey: "котик") == 2)
        #expect(trie.removeValue(forKey: "котик") == nil)
        #expect(trie.count == 0)
        #expect(trie.values(withPrefix: "").isEmpty)

        trie.updateValue(4, forKey: "КИТ")
        #expect(trie.values(withPrefix: "ки") == [4])
    }

    @Test(arguments: [1, 16])
    func respectsCharacterBoundariesAndCanonicalEquivalence(capacity: Int) {
        let trie = Trie<String, Int, RWLock>(bucketCapacity: capacity)
        trie.updateValue(1, forKey: "ab")
        trie.updateValue(2, forKey: "a\u{0338}")
        trie.updateValue(3, forKey: "a😀")
        trie.updateValue(4, forKey: "café")

        #expect(Set(trie.values(withPrefix: "a")) == [1, 3])
        #expect(trie.values(withPrefix: "a\u{0338}") == [2])
        #expect(trie.value(forKey: "cafe\u{0301}") == 4)
        #expect(trie.updateValue(5, forKey: "cafe\u{0301}") == 4)
        #expect(trie.count == 4)
    }

    @Test
    func optionalValuesSurviveSplitsAndPrefixSearch() {
        let trie = Trie<String, Int?, RWLock>(bucketCapacity: 1)
        trie.updateValue(nil, forKey: "a")
        trie.updateValue(2, forKey: "ab")

        #expect(trie.value(forKey: "a") == .some(nil))
        #expect(trie.values(withPrefix: "a").contains(nil))
        #expect(trie.values(withPrefix: "a").count == 2)
        #expect(trie.removeValue(forKey: "a") == .some(nil))
        #expect(trie.values(withPrefix: "a") == [2])
        #expect(trie.count == 1)
    }

    @Test
    func handlesDeepSharedPrefixesIteratively() {
        let trie = Trie<String, Int, RWLock>(bucketCapacity: 1)
        let prefix = String(repeating: "a", count: 4_096)
        trie.updateValue(1, forKey: prefix + "b")
        trie.updateValue(2, forKey: prefix + "c")

        #expect(Set(trie.values(withPrefix: prefix)) == [1, 2])
        #expect(trie.removeValue(forKey: prefix + "b") == 1)
        #expect(trie.value(forKey: prefix + "c") == 2)
    }

    @Test
    func looksUpByteSlicesByElementsRegardlessOfTheirOriginalIndices() {
        let trie = Trie<ArraySlice<UInt8>, String, OSAllocatedUnfairLock<Void>>(bucketCapacity: 1)
        let first = ([0xAA, 0x00, 0xFF] as [UInt8]).dropFirst()
        let second = ([0xBB, 0xCC, 0x00, 0x7F] as [UInt8]).dropFirst(2)
        let prefix: ArraySlice<UInt8> = [0x00]
        let sameAsFirst: ArraySlice<UInt8> = [0x00, 0xFF]

        trie.updateValue("first", forKey: first)
        trie.updateValue("second", forKey: second)
        #expect(Set(trie.values(withPrefix: prefix)) == ["first", "second"])
        #expect(trie.updateValue("replacement", forKey: sameAsFirst) == "first")
        #expect(trie.count == 2)
        #expect(trie.removeValue(forKey: first) == "replacement")
        #expect(trie.values(withPrefix: prefix) == ["second"])
    }

    @Test
    func concurrentInsertionsRetainAllKeys() {
        let trie = Trie<String, Int, RWLock>(bucketCapacity: 2)
        DispatchQueue.concurrentPerform(iterations: 100) { index in
            trie.updateValue(index, forKey: "shared-\(index)")
        }

        #expect(trie.count == 100)
        #expect(Set(trie.values(withPrefix: "shared-")) == Set(0..<100))
    }
}

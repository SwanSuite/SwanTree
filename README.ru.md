# SwanTree

[![Swift 6](https://img.shields.io/badge/Swift-6-F49124.svg)](https://www.swift.org/)
[![Swift Package Manager](https://img.shields.io/badge/Swift_Package_Manager-compatible-52B1F4.svg)](https://www.swift.org/documentation/package-manager/)
[![Platforms](https://img.shields.io/badge/platforms-macOS_%7C_iOS_%7C_tvOS_%7C_watchOS-52B1F4.svg)](#требования)
![Repository Size](https://img.shields.io/github/repo-size/SwanSuite/SwanTree?color=lightgray)
[![GitHub release](https://img.shields.io/github/v/release/SwanSuite/SwanTree?color=52B1F4)](https://github.com/SwanSuite/SwanTree/releases)

[![English](https://img.shields.io/badge/Language-English-EBAC73.svg)](README.md)

## Требования

Swift 6.0 или новее.

| Платформа | Минимальная версия |
| --- | ---: |
| iOS | 13 |
| macOS | 10.15 |
| tvOS | 13 |
| watchOS | 6 |

## Подключение

Добавьте пакет в Xcode и подключите продукт `SwanTree` либо добавьте зависимость в манифест своего Swift-пакета.

```swift
.package(url: "https://github.com/SwanSuite/SwanTree", from: "1.3.0")
```

## Обзор

SwanTree — пакет Swift для хранения пар «ключ–значение» в двоичном дереве поиска. Типы блокировок предоставляет SwanCore.

```swift
import SwanCore
import SwanTree

let tree = BinarySearchTree<Int, String, RWLock>()
tree.updateValue("десять", forKey: 10)
tree.updateValue("пять", forKey: 5)

let value = tree.value(forKey: 10)
let entries = tree.inOrder()
let removed = tree.removeValue(forKey: 10)
```

У каждого ключа одно значение. Обновление существующего ключа заменяет значение и возвращает предыдущее. `inOrder()` возвращает массив записей по возрастанию ключей. Для обхода без создания массива используйте `forEachInOrder`. Обработчик выполняется под блокировкой чтения, поэтому из него нельзя повторно обращаться к дереву.

## Счётчик активных подключений по комнатам

Метод `updateValue(forKey:inserting:removeIf:)` позволяет считать активные подключения в каждой комнате, даже если события приходят из разных потоков. Дерево держит блокировку записи на протяжении всего обновления, включая балансировку.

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

Первое подключение записывает `1`. Замыкание вызывается только для существующей комнаты. При возврате `false` новый счётчик сохраняется, при возврате `true` запись о комнате удаляется. Отключение от комнаты, которой уже нет в дереве, оставляет дерево без изменений.

## Префиксный поиск через Trie

`Trie<Key, Value, Lock>` хранит значения по ключам-коллекциям и ищет их по префиксу из элементов. Например, `Trie<String, Value, Lock>` идёт по символам, а `Trie<[UInt8], Value, Lock>` — по байтам. Хвосты ключей хранятся в массиве, пока его размер не превысит `bucketCapacity`. Тогда дерево распределяет записи по следующему элементу. Пустая ветка удаляется вместе с её последним ключом.

Используйте `RWLock` для параллельного чтения, `OSAllocatedUnfairLock<Void>` для эксклюзивного доступа или `VoidLock` при работе из одного контекста либо при внешней синхронизации.

Необязательное замыкание нормализации применяется к ключам и запросам. Одинаковые нормализованные ключи соответствуют одной записи. Замыкание должно возвращать стабильный результат и поддерживать параллельные вызовы. Порядок результатов не определён, а пустой нормализованный префикс соответствует всем ключам.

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

## Стратегии балансировки

| Стратегия | Поведение |
| --- | --- |
| `.avl` | Используется по умолчанию. Поиск, вставка и удаление занимают O(log n) в худшем случае. |
| `.redBlack` | Левостороннее красно-чёрное дерево. Поиск, вставка и удаление занимают O(log n) в худшем случае. |
| `.scapegoat` | Перестраивает поддеревья. Поиск занимает O(log n) в худшем случае, вставка и удаление — O(log n) амортизированно. Отдельное обновление может перестроить всё дерево за O(n) под блокировкой записи. |
| `.splay` | При поиске поднимает в корень найденный узел, а при промахе — последний посещённый. Поиск, вставка нового ключа и удаление существующего занимают O(log n) амортизированно и O(n) в худшем случае. Поиск берёт блокировку записи. |
| `.unbalanced` | Сохраняет форму дерева без поворотов. Операция может занять O(n). |

## Своя стратегия

`BinarySearchTree.Node<Metadata>` задаёт тип узла для конкретного дерева. В обобщённых сигнатурах пользовательских стратегий используется `BinarySearchTreeNode<Key, Value, Metadata>`: тип узла общий для всех типов блокировки.

Реализуйте `insert` и `remove` из протокола `TreeBalancingStrategy`. Каждый метод возвращает новый корень и может поворачивать, перекрашивать узлы или перестраивать поддерево. Дерево управляет блокировками, поиском и заменой значений. У стратегии могут быть собственные типы `State` для состояния дерева и `NodeMetadata` для метаданных узла. По умолчанию оба типа — `Void`.

Если стратегия меняет форму дерева во время поиска, включите `rebalancesOnAccess` и реализуйте `access`. Тогда поиск выполняется под блокировкой записи.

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

При совместном доступе из нескольких потоков используйте блокировку, например `RWLock`. С `VoidLock` ограничьте доступ одним контекстом или синхронизируйте его снаружи. Порядок ключей должен оставаться стабильным, пока они хранятся в дереве.

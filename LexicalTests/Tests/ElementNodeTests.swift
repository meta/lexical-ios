/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

import Foundation
@testable import Lexical
import Testing

@MainActor
@Suite
struct ElementNodeTests {
  var view: LexicalView?
  var editor: Editor {
    guard let editor = view?.editor else {
      Issue.record("Editor unexpectedly nil")
      fatalError()
    }
    return editor
  }

  init() {
    view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
  }

  @Test
  func testIsElementNode() throws {
    try editor.update {
      let node = ElementNode()
      let textNode = TextNode()
      try textNode.setText("hello")

      #expect(isElementNode(node: node))
      #expect(!isElementNode(node: textNode))
    }
  }

  @Test
  func testElementNodeProperties() throws {
    try editor.update {
      let node = ElementNode()
      let extraNode = ElementNode()

      #expect(node.canExtractContents())
      #expect(node.canReplaceWith(replacement: extraNode))
      #expect(node.canInsertAfter(node: extraNode))
      #expect(node.canBeEmpty())
      #expect(node.canInsertTextBefore())
      #expect(node.canInsertTextAfter())
      #expect(node.canSelectionRemove())

      #expect(!node.canInsertTab())
      #expect(!node.excludeFromCopy())
      #expect(!node.isInline())
      #expect(!node.canMergeWith(node: extraNode))
    }
  }

  @Test
  func testSelectWithNilSelection() throws {
    try editor.update {
      createExampleNodeTree()

      if let elementNode = getNodeByKey(key: "0") as? ElementNode {
        let selection = try elementNode.select(anchorOffset: nil, focusOffset: nil)
        #expect(selection.anchor.key == "0")
        #expect(selection.focus.key == "0")
        #expect(selection.anchor.offset == 2)
        #expect(selection.focus.offset == 2)
        #expect(selection.anchor.type == SelectionType.element)
        #expect(selection.focus.type == SelectionType.element)
        #expect(selection.dirty)
      }
    }
  }

  @Test
  func testSelectWithSelection() throws {
    try editor.update {
      createExampleNodeTree()

      view?.textView.selectedRange = NSRange(location: 2, length: 4)
      if let elementNode = getNodeByKey(key: "4") as? ElementNode {
        let selection = try elementNode.select(anchorOffset: 20, focusOffset: 10)
        #expect(selection.anchor.key == "4")
        #expect(selection.focus.key == "4")
        #expect(selection.anchor.offset == 20)
        #expect(selection.focus.offset == 10)
        #expect(selection.anchor.type == SelectionType.element)
        #expect(selection.focus.type == SelectionType.element)
        #expect(selection.dirty)
      }
    }
  }

  @Test
  func testSelectStart() throws {
    try editor.update {

      let textNode = TextNode()
      try textNode.setText("hello ")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])

      guard let rootNode = getActiveEditorState()?.getRootNode() else {
        Issue.record("No root node")
        return
      }
      try rootNode.append([paragraphNode])

      let selection = try paragraphNode.selectStart()
      #expect(selection.anchor.offset == 0)
    }
  }
}

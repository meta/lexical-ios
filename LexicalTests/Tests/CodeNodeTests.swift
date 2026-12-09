/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * This source code is licensed under the MIT license found in the
 * LICENSE file in the root directory of this source tree.
 */

@testable import Lexical
import Testing

@MainActor
@Suite
struct CodeNodeTests {
  var view: LexicalView?
  var editor: Editor? {
    return view?.editor
  }

  init() {
    view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
  }

  @Test
  func testInsertNewAfter() throws {
    guard let editor else {
      Issue.record("Editor unexpectedly nil")
      return
    }

    try editor.update {
      guard
        let editorState = getActiveEditorState(),
        let rootNode = editorState.getRootNode()
      else {
        Issue.record("should have editor state")
        return
      }

      let codeNode = CodeNode()
      let firstCode = CodeHighlightNode()
      try firstCode.setText("Test1")

      let firstLinebreak = LineBreakNode()
      let secondLinebreak = LineBreakNode()

      try codeNode.append([firstCode, firstLinebreak, secondLinebreak])

      try rootNode.append([codeNode])

      editorState.selection = RangeSelection(
        anchor: Point(key: codeNode.key, offset: 3, type: .element),
        focus: Point(key: codeNode.key, offset: 3, type: .element),
        format: TextFormat())
    }

    try editor.update {
      guard let editorState = getActiveEditorState() else {
        Issue.record("should have editor state")
        return
      }

      guard let codeNode = getNodeByKey(key: "1") as? CodeNode else {
        Issue.record("Code node not found")
        return
      }

      guard let selection = editorState.selection as? RangeSelection else {
        Issue.record("Expected range selection")
        return
      }

      let newNode = try codeNode.insertNewAfter(selection: selection)
      #expect(newNode != nil)
      #expect(newNode?.parent == codeNode.parent)
      #expect(newNode?.type == NodeType.paragraph)
      #expect(newNode?.key != codeNode.key)
      #expect(newNode == codeNode.getNextSibling())
    }
  }
}

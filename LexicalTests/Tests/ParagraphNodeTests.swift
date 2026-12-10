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
struct ParagraphNodeTests {
  @Test
  func testinsertNewAfter() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      guard let editorState = getActiveEditorState(),
        let rootNode = editorState.getRootNode()
      else {
        Issue.record("should have editor state")
        return
      }

      let paragraphNode = ParagraphNode()
      try rootNode.append([paragraphNode])
    }

    try editor.update {
      guard let editorState = getActiveEditorState() else {
        Issue.record("should have editor state")
        return
      }

      guard let paragraphNode = getNodeByKey(key: "0") as? ParagraphNode else {
        Issue.record("Paragraph node not found")
        return
      }

      guard let selection = editorState.selection as? RangeSelection else {
        Issue.record("Expected range selection")
        return
      }

      let newNode = try paragraphNode.insertNewAfter(selection: selection)
      #expect(newNode != nil)
      #expect(newNode?.parent == paragraphNode.parent)
      #expect(newNode?.type == paragraphNode.type)
      #expect(newNode?.key != paragraphNode.key)
      #expect(newNode == paragraphNode.getNextSibling())
    }
  }
}

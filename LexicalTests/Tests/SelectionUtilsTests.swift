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
struct SelectionUtilsTests {
  @Test func createPoint() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      let textNode = TextNode()
      try textNode.setText("hello ")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])

      let startPoint = Lexical.createPoint(key: textNode.key, offset: 0, type: .text)
      let endPoint = Lexical.createPoint(key: textNode2.key, offset: 4, type: .text)
      let anotherPoint = Lexical.createPoint(key: paragraphNode.key, offset: 2, type: .element)
      let selection = RangeSelection(anchor: startPoint, focus: endPoint, format: TextFormat())
      let selection2 = RangeSelection(anchor: anotherPoint, focus: anotherPoint, format: TextFormat())

      #expect(startPoint.offset == 0)
      #expect(anotherPoint.type == .element)

      #expect(try startPoint.getNode().key == textNode.key)
      #expect(try endPoint.getNode().key == textNode2.key)

      #expect(try startPoint.getNode() === textNode, "startPoint's node should be same as textNode")
      #expect(try endPoint.getNode() === textNode2, "endPoint's node should be same as textNode2")
      #expect(!(selection == selection2), "both objects point to different selection")

      #expect(try startPoint.isAtNodeEnd() == false, "startPoint is at start at textNode")
      #expect(try endPoint.isAtNodeEnd() == false, "endPoint doesn't point to last node")
      #expect(try anotherPoint.isAtNodeEnd(), "anotherPoint includes both children of paragraphNode")
    }
  }

  @Test func selectPointOnNode() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      let textNode = TextNode()
      try textNode.setText("hello ")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let textNode3 = TextNode()
      try textNode3.setText("again!")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])
      try paragraphNode.append([textNode3])

      let startPoint = Lexical.createPoint(key: textNode.key, offset: 0, type: .text)
      let endPoint = Lexical.createPoint(key: textNode2.key, offset: 4, type: .text)

      Lexical.selectPointOnNode(point: startPoint, node: textNode2)
      Lexical.selectPointOnNode(point: endPoint, node: textNode3)

      #expect(startPoint.key == textNode2.key)
      #expect(endPoint.key == textNode3.key)
    }
  }

  @Test func createNativeSelectionInSameNode() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      createExampleNodeTree()
    }

    try editor.getEditorState().read {
      let selection = RangeSelection(
        anchor: Point(key: "2", offset: 1, type: .text),
        focus: Point(key: "2", offset: 3, type: .text),
        format: TextFormat())

      let textSelection = try createNativeSelection(from: selection, editor: editor)
      #expect(textSelection.range != nil)
      #expect(textSelection.affinity == .forward)
      #expect(textSelection.range?.location == 7)
      #expect(textSelection.range?.length == 2)

      let selection2 = RangeSelection(
        anchor: Point(key: "2", offset: 6, type: .text),
        focus: Point(key: "2", offset: 2, type: .text),
        format: TextFormat())

      let textSelection2 = try createNativeSelection(from: selection2, editor: editor)
      #expect(textSelection2.range != nil)
      #expect(textSelection2.affinity == .backward)
      #expect(textSelection2.range?.location == 8)
      #expect(textSelection2.range?.length == 4)

      let selection3 = RangeSelection(
        anchor: Point(key: "6", offset: 6, type: .text),
        focus: Point(key: "6", offset: 6, type: .text),
        format: TextFormat())

      let textSelection3 = try createNativeSelection(from: selection3, editor: editor)
      #expect(textSelection3.range != nil)
      #expect(textSelection3.affinity == .forward)
      #expect(textSelection3.range?.location == 58)
      #expect(textSelection3.range?.length == 0)
    }
  }

  @Test func createNativeSelectionBetweenSiblings() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      createExampleNodeTree()
    }

    try editor.getEditorState().read {
      let selection = RangeSelection(
        anchor: Point(key: "1", offset: 1, type: .text),
        focus: Point(key: "2", offset: 3, type: .text),
        format: TextFormat())

      let textSelection = try createNativeSelection(from: selection, editor: editor)
      #expect(textSelection.range != nil)
      #expect(textSelection.affinity == .forward)
      #expect(textSelection.range?.location == 1)
      #expect(textSelection.range?.length == 8)

      let selection2 = RangeSelection(
        anchor: Point(key: "2", offset: 4, type: .text),
        focus: Point(key: "1", offset: 3, type: .text),
        format: TextFormat())

      let textSelection2 = try createNativeSelection(from: selection2, editor: editor)
      #expect(textSelection2.range != nil)
      #expect(textSelection2.affinity == .backward)
      #expect(textSelection2.range?.location == 3)
      #expect(textSelection2.range?.length == 7)
    }
  }

  @Test func createNativeSelectionWithinElementNode() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      guard let editorState = getActiveEditorState(),
        let rootNode = editorState.getRootNode()
      else {
        Issue.record("should have editor state")
        return
      }

      let textNode1 = TextNode() // key 1
      let textNode2 = TextNode() // key 2
      try textNode1.setText("Hello ")
      try textNode1.setBold(true)
      try textNode2.setText("Adios")

      guard let paragraphNode0 = rootNode.getFirstChild() as? ParagraphNode else {
        Issue.record()
        return
      }

      try paragraphNode0.append([textNode1, textNode2])

      let textNode3 = TextNode() // key 3
      let textNode4 = TextNode() // key 4
      let textNode5 = TextNode() // key 5
      try textNode3.setText("This is a new test.")
      try textNode3.setBold(true)
      try textNode4.setText("Checking selection between")
      try textNode5.setText("element types")
      try textNode5.setBold(true)

      let paragraphNode1 = ParagraphNode() // key 6

      try paragraphNode1.append([textNode3, textNode4, textNode5])

      try rootNode.append([paragraphNode1])
    }

    try editor.getEditorState().read {
      let selection = RangeSelection(
        anchor: Point(key: "0", offset: 1, type: .element),
        focus: Point(key: "0", offset: 1, type: .element),
        format: TextFormat())

      let textSelection = try createNativeSelection(from: selection, editor: editor)
      #expect(textSelection.range != nil)
      #expect(textSelection.affinity == .forward, "1 fail")
      #expect(textSelection.range?.location == 6, "Offset for native selection should be 6")
      #expect(textSelection.range?.length == 0, "length of current selection should be 0")

      let selection2 = RangeSelection(
        anchor: Point(key: "6", offset: 2, type: .element),
        focus: Point(key: "6", offset: 1, type: .element),
        format: TextFormat())

      let textSelection2 = try createNativeSelection(from: selection2, editor: editor)
      #expect(textSelection2.range != nil)
      #expect(textSelection2.affinity == .backward, "2 fail")
      #expect(textSelection2.range?.location == 31)
      #expect(textSelection2.range?.length == 26)

      let selection3 = RangeSelection(
        anchor: Point(key: "0", offset: 1, type: .element),
        focus: Point(key: "6", offset: 2, type: .element),
        format: TextFormat())

      let textSelection3 = try createNativeSelection(from: selection3, editor: editor)
      #expect(textSelection3.range != nil)
      #expect(textSelection3.affinity == .forward, "3 fail")
      #expect(textSelection3.range?.location == 6)
      #expect(textSelection3.range?.length == 51)
    }
  }

  @Test func exhaustiveLocationRoundtrip() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      createExampleNodeTree()
    }

    for i in 0...view.textStorage.string.lengthAsNSString() {
      try editor.update {
        guard let point = try pointAtStringLocation(i, searchDirection: .forward, rangeCache: editor.rangeCache) else {
          Issue.record("Couldn't generate point for string location")
          return
        }
        guard let location = try stringLocationForPoint(point, editor: editor) else {
          Issue.record("Couldn't generate string location for point")
          return
        }
        #expect(i == location, "Location did not match after a roundtrip")
      }
    }
  }

  @Test func exhaustiveSelectionRoundtrip() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      createExampleNodeTree()
    }

    for i in 0...view.textStorage.string.lengthAsNSString() {
      for j in i...view.textStorage.string.lengthAsNSString() {
        try editor.update {
          guard let point = try pointAtStringLocation(i, searchDirection: .forward, rangeCache: editor.rangeCache),
            let point2 = try pointAtStringLocation(j, searchDirection: .forward, rangeCache: editor.rangeCache)
          else {
            Issue.record("Couldn't generate points for string location")
            return
          }

          guard let location1 = try stringLocationForPoint(point, editor: editor),
            let location2 = try stringLocationForPoint(point2, editor: editor)
          else {
            Issue.record("Couldn't generate string location for point")
            return
          }

          #expect(i == location1, "Point for i does not match")
          #expect(j == location2, "Point for j does not match")

          if i != j {
            // in this algorithm, i will always be before or equal to j. If they're not equal, i should be before j.
            #expect(try point.isBefore(point: point2), "isBefore incorrect")
          }

          let selection = RangeSelection(anchor: point, focus: point2, format: TextFormat())
          let textViewSelection = try createNativeSelection(from: selection, editor: editor)
          guard let range = textViewSelection.range else {
            Issue.record("Couldn't generate text selection with range")
            return
          }
          #expect(i == range.location, "Location did not match after a roundtrip")
          #expect(j == range.location + range.length, "Length did not match after a roundtrip")
        }
      }
    }
  }

  @Test func createEmptyRangeSelection() {
    let selection = Lexical.createEmptyRangeSelection()

    #expect(selection.anchor.key == kRootNodeKey)
    #expect(selection.anchor.offset == 0)
    #expect(selection.anchor.type == SelectionType.element)
    #expect(selection.focus.key == kRootNodeKey)
    #expect(selection.focus.offset == 0)
    #expect(selection.focus.type == SelectionType.element)
  }

  @Test func createRangeSelection() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      createExampleNodeTree()
    }

    view.textView.selectedRange = NSRange(location: 0, length: 5)

    try editor.update {
      guard let selection = editor.testing_getPendingEditorState()?.selection as? RangeSelection else {
        Issue.record("Expected range selection")
        return
      }
      #expect(selection.anchor.key == "1")
      #expect(selection.anchor.offset == 0)
      #expect(selection.focus.key == "1")
      #expect(selection.focus.offset == 5)
    }
  }

  @Test func adjustPointOffsetForMergedSibling() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      let textNode = TextNode()
      try textNode.setText("hello ")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])

      let startPoint = Lexical.createPoint(key: textNode.key, offset: 0, type: .text)
      let endPoint = Lexical.createPoint(key: textNode2.key, offset: 4, type: .text)

      Lexical.adjustPointOffsetForMergedSibling(
        point: startPoint,
        isBefore: true,
        key: textNode.key,
        target: textNode,
        textLength: 6)

      Lexical.adjustPointOffsetForMergedSibling(
        point: endPoint,
        isBefore: false,
        key: textNode2.key,
        target: textNode2,
        textLength: 5)

      #expect(startPoint.key == textNode.key)
      #expect(startPoint.offset == 0)
      #expect(endPoint.offset == 9)
    }
  }

  @Test func moveSelectionPointToSibling() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      let textNode = TextNode()
      try textNode.setText("hello ")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])

      let startPoint = Lexical.createPoint(key: textNode.key, offset: 1, type: .text)

      Lexical.moveSelectionPointToSibling(point: startPoint, node: textNode, parent: paragraphNode)
      #expect(startPoint.offset == 0)
    }
  }

  @Test func updateElementSelectionOnCreateDeleteNode() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      let textNode = TextNode()
      try textNode.setText("hello")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])

      let startPoint = Lexical.createPoint(key: textNode.key, offset: 3, type: .text)
      let endPoint = Lexical.createPoint(key: textNode.key, offset: 3, type: .text)
      let selection = RangeSelection(anchor: startPoint, focus: endPoint, format: TextFormat())
      try Lexical.updateElementSelectionOnCreateDeleteNode(selection: selection, parentNode: textNode, nodeOffset: 2, times: 1)
      #expect(selection.focus.offset == 4)

      let startPoint2 = Lexical.createPoint(key: textNode.key, offset: 3, type: .text)
      let endPoint2 = Lexical.createPoint(key: textNode2.key, offset: 5, type: .text)
      let selection2 = RangeSelection(anchor: startPoint2, focus: endPoint2, format: TextFormat())
      try Lexical.updateElementSelectionOnCreateDeleteNode(selection: selection2, parentNode: textNode, nodeOffset: 2, times: 1)
      #expect(selection2.focus.offset == 5)

      let startPoint3 = Lexical.createPoint(key: textNode.key, offset: 3, type: .text)
      let endPoint3 = Lexical.createPoint(key: textNode2.key, offset: 5, type: .text)
      let selection3 = RangeSelection(anchor: startPoint3, focus: endPoint3, format: TextFormat())
      try Lexical.updateElementSelectionOnCreateDeleteNode(selection: selection3, parentNode: textNode2, nodeOffset: 2, times: 1)
      #expect(selection3.focus.offset == 6)
    }
  }

  @Test func updateSelectionResolveTextNodes() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      guard let editorState = getActiveEditorState(),
        let rootNode = editorState.getRootNode()
      else {
        Issue.record("should have editor state")
        return
      }
      let textNode = TextNode()
      try textNode.setText("hello")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])

      let testNode1 = TextNode()
      let testNode2 = TextNode()
      let testNode3 = TextNode()
      try testNode1.setText("This is a new test.")
      try testNode2.setText("Checking selection between")
      try testNode3.setText("element types")

      let paragraphNode1 = ParagraphNode()

      try paragraphNode1.append([testNode1])
      try paragraphNode1.append([testNode2])
      try paragraphNode1.append([testNode3])

      try rootNode.append([paragraphNode])
      try rootNode.append([paragraphNode1])

      let startPoint = Lexical.createPoint(key: textNode.key, offset: 3, type: .text)
      let endPoint = Lexical.createPoint(key: textNode.key, offset: 3, type: .text)
      let selection = RangeSelection(anchor: startPoint, focus: endPoint, format: TextFormat())
      try Lexical.updateSelectionResolveTextNodes(selection: selection)
      #expect(selection.focus.offset == 3)

      let startPoint1 = Lexical.createPoint(key: textNode.key, offset: 3, type: .text)
      let endPoint1 = Lexical.createPoint(key: paragraphNode.key, offset: 4, type: .element)
      let selection1 = RangeSelection(anchor: startPoint1, focus: endPoint1, format: TextFormat())
      try Lexical.updateSelectionResolveTextNodes(selection: selection1)
      #expect(selection1.focus.offset == 5)

      let startPoint2 = Lexical.createPoint(key: paragraphNode.key, offset: 3, type: .element)
      let endPoint2 = Lexical.createPoint(key: textNode2.key, offset: 4, type: .text)
      let selection2 = RangeSelection(anchor: startPoint2, focus: endPoint2, format: TextFormat())
      try Lexical.updateSelectionResolveTextNodes(selection: selection2)
      #expect(selection2.focus.offset == 4)

      let startPoint3 = Lexical.createPoint(key: paragraphNode.key, offset: 3, type: .element)
      let endPoint3 = Lexical.createPoint(key: paragraphNode1.key, offset: 4, type: .element)
      let selection3 = RangeSelection(anchor: startPoint3, focus: endPoint3, format: TextFormat())
      try Lexical.updateSelectionResolveTextNodes(selection: selection3)
      #expect(selection3.focus.offset == 13)
    }
  }

  @Test func makeRangeSelection() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      createExampleNodeTree()
    }

    view.textView.selectedRange = NSRange(location: 0, length: 5)

    try editor.update {
      let newSelection = try Lexical.makeRangeSelection(
        anchorKey: "1",
        anchorOffset: 0,
        focusKey: "1",
        focusOffset: 5,
        anchorType: .text,
        focusType: .text)

      guard let selection = editor.testing_getPendingEditorState()?.selection as? RangeSelection else {
        Issue.record("Expected range selection")
        return
      }

      #expect(newSelection.anchor.key == "1")
      #expect(selection.anchor.key == "1")
      #expect(selection.focus.key == "1")
      #expect(selection.anchor.offset == 0)
      #expect(selection.focus.offset == 5)
      #expect(selection.anchor.type == SelectionType.text)
      #expect(selection.focus.type == SelectionType.text)
    }
  }

  @Test func rangeSelectionEquality() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      createExampleNodeTree()
    }

    try editor.update {
      let newSelection = try Lexical.makeRangeSelection(
        anchorKey: "1",
        anchorOffset: 0,
        focusKey: "1",
        focusOffset: 5,
        anchorType: .text,
        focusType: .text)

      editor.getEditorState().selection = newSelection
    }

    try editor.update {
      let newSelection2 = try Lexical.makeRangeSelection(
        anchorKey: "1",
        anchorOffset: 0,
        focusKey: "1",
        focusOffset: 5,
        anchorType: .text,
        focusType: .text
      )

      #expect(editor.getEditorState().selection?.isSelection(newSelection2) ?? false)

      var textFormat = TextFormat()
      textFormat.bold = true
      newSelection2.format = textFormat

      #expect(!(editor.getEditorState().selection?.isSelection(newSelection2) ?? false))
    }
  }

  @Test func transferStartingElementPointToTextPoint() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      let textNode = TextNode()
      try textNode.setText("hello")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])

      let startPoint = Lexical.createPoint(key: paragraphNode.key, offset: 0, type: .text)
      let endPoint = Lexical.createPoint(key: paragraphNode.key, offset: 0, type: .text)

      #expect(throws: Never.self) {
        try Lexical.transferStartingElementPointToTextPoint(
          start: startPoint,
          end: endPoint,
          format: TextFormat(),
          style: ""
        )
      }
    }
  }

  @Test func getIndexFromPossibleClone() throws {
    let view = LexicalView(editorConfig: EditorConfig(theme: Theme(), plugins: []), featureFlags: FeatureFlags())
    let editor = view.editor

    try editor.update {
      guard let editorState = getActiveEditorState(),
        let rootNode = editorState.getRootNode()
      else {
        Issue.record("should have editor state")
        return
      }

      let textNode = TextNode()
      try textNode.setText("hello ")

      let textNode2 = TextNode()
      try textNode2.setText("world")

      let textNode3 = TextNode()
      try textNode3.setText("again!")

      let paragraphNode = ParagraphNode()
      try paragraphNode.append([textNode])
      try paragraphNode.append([textNode2])
      try paragraphNode.append([textNode3])

      try rootNode.append([paragraphNode])

      guard let nodeMap = editor.testing_getPendingEditorState()?.nodeMap else {
        Issue.record("Faied to get nodeMap")
        return
      }

      #expect(Lexical.getIndexFromPossibleClone(node: textNode, parent: paragraphNode, nodeMap: nodeMap) == 0)
      #expect(Lexical.getIndexFromPossibleClone(node: textNode2, parent: paragraphNode, nodeMap: nodeMap) == 1)
      #expect(Lexical.getIndexFromPossibleClone(node: textNode3, parent: paragraphNode, nodeMap: nodeMap) == 2)

      #expect(Lexical.getIndexFromPossibleClone(node: textNode, parent: rootNode, nodeMap: nodeMap) == nil)
    }
  }
}

// Tests of the type check (CLAUDE.md, «Writing code» 4): node --test "tools/quality/*.test.mjs"
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { csharpTypes, swiftTypes, typeViolations } from './types.mjs';

const reader = (files) => (file) => files[file];
const limits = { typeLines: 5, typeState: 2 };
const found = (list) => list.map((v) => `${v.rule} ${v.symbol} ${v.value} ${v.file}`);

test('a Swift type is measured over its declaration and every extension of it, in any file', () => {
  const files = {
    'App/Score.swift': 'final class Score {\n    let a = 1\n\n    // a comment line\n    func f() {}\n}\n',
    'App/ScoreMarks.swift': 'extension Score {\n    func g() {}\n    func h() {}\n}\n',
    'App/Other.swift': 'struct Other {\n    let x = 1\n}\nextension View {\n    func far() {}\n}\n',
  };
  const types = swiftTypes(Object.keys(files), reader(files));
  assert.equal(types.has('View'), false, 'an extension of a type the repository does not declare is not counted');
  assert.deepEqual(found(typeViolations(types, limits)), ['type-length Score 8 App/Score.swift']);
});

test('a class holds stored properties; computed ones, static ones and those of a struct are not counted', () => {
  const swift = [
    '@MainActor',
    'final class Model: ObservableObject {',
    '    @Published private(set) var a: Int = 0',
    '    private let b: String',
    '    var c: Int { a + 1 }',
    '    static let shared = Model()',
    '    var d: Int {',
    '        didSet { print(d) }',
    '    }',
    '    lazy var e = 3',
    '    func f() { var local = 1; local += 1 }',
    '}',
    'struct Value {',
    '    let x = 1',
    '    let y = 2',
    '    let z = 3',
    '}',
  ].join('\n');
  const types = swiftTypes(['Model.swift'], reader({ 'Model.swift': swift }));
  assert.equal(types.get('Model').parts[0].state, 4, 'a, b, d (observed), e');
  assert.equal(types.get('Value').parts[0].state, 0);
});

test('a private Swift type is its file\'s own, apart from a type of that name in another file', () => {
  const files = {
    'A.swift': 'private struct Row {\n    let a = 1\n}\nextension Row {\n    func f() {}\n}\n',
    'B.swift': 'private struct Row {\n    let b = 1\n}\n',
  };
  const types = swiftTypes(Object.keys(files), reader(files));
  assert.equal(types.get('A.swift#Row').parts.length, 2);
  assert.equal(types.get('B.swift#Row').parts.length, 1);
});

test('a C# partial class is measured over all its parts; its home file is the one named after it', () => {
  const files = {
    'src/Facade/OpenPiece.Key.cs': 'namespace M.Facade;\n\ninternal sealed partial class OpenPiece\n{\n    void A() { }\n    void B() { }\n}\n',
    'src/Facade/OpenPiece.cs': [
      'namespace M.Facade;',
      '',
      'internal sealed partial class OpenPiece',
      '{',
      '    private Project _project;',
      '    private readonly List<int> _list = new();',
      '    public int Count { get; private set; }',
      '    public bool ReadOnly => _project is null;',
      '    private const int Max = 3;',
      '    private static readonly int Shared = 1;',
      '    public void Do(int x) { }',
      '}',
    ].join('\n'),
    'src/Facade/Other.cs': 'namespace M.Other;\n\npublic sealed record OpenPiece(int A);\n',
  };
  const types = csharpTypes(Object.keys(files), reader(files));
  const piece = types.get('M.Facade.OpenPiece');
  assert.equal(piece.parts.length, 2);
  assert.equal(piece.parts.reduce((sum, p) => sum + p.state, 0), 3, '_project, _list, Count');
  assert.equal(types.get('M.Other.OpenPiece').parts[0].lines, 1, 'a record of the same name in another namespace');
  assert.deepEqual(found(typeViolations(types, limits)),
    ['type-length OpenPiece 15 src/Facade/OpenPiece.cs', 'type-state OpenPiece 3 src/Facade/OpenPiece.cs']);
});

test('a C# type in a block-scoped namespace and a nested type count toward their outer type', () => {
  const cs = 'namespace M\n{\n    public class Outer\n    {\n        private int _a;\n        private sealed class Inner\n        {\n            private int _b;\n        }\n    }\n}\n';
  const types = csharpTypes(['X.cs'], reader({ 'X.cs': cs }));
  assert.deepEqual([...types.keys()], ['M.Outer']);
  assert.equal(types.get('M.Outer').parts[0].state, 1, 'the nested type\'s field is its own');
  assert.equal(types.get('M.Outer').parts[0].lines, 8);
});

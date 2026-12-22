// The size of a type over all the files it is written in (CLAUDE.md, «Writing code» 4; governance/quality/README.md).
// Pure: the caller passes the file lists and a reader, so tools/quality/types.test.mjs needs no repository.
//
// The file and function limits are measured per file, and a Swift extension or a C# partial class in a file of its
// own lets one type grow past them unseen: in December 2026 ScoreController was 26 files and 3,245 lines, OpenPiece
// 17 partial files and 2,587 lines, each file under the limit (Andrei, 2026-12-22: small classes with one
// responsibility, never layers piled onto a big one). So this check adds up every block that declares or extends a
// type, wherever it is, and holds the sum to a limit:
//
// - rule "type-length": the type's code lines (not blank, not only a comment) over all its blocks: its declaration
//   and every top-level `extension` (Swift) or `partial` part (C#), nested types included;
// - rule "type-state": the stored properties of a class or actor (Swift) or class (C#), the owners of state: a type
//   that holds more state than the limit owns more than one thing. Structs, records and enums are values and are
//   held only to the length.
//
// What the scan cannot see: a member written on several lines is read from its first; a C# property with a body of
// its own is taken as computed, a field whose declaration spans lines is counted from its first line; an extension of
// a type the repository does not declare (`View`, `String`) is no type of ours and is not counted.
import { braceDepths, csharpCode, swiftCode } from './dependencies.mjs';

const SWIFT_TOP = /\b(struct|class|enum|actor|extension)\s+([A-Z]\w*)(?:\.[A-Z]\w*)*/g;
const SWIFT_STORED = new RegExp(
  '^\\s*(?:@[\\w.]+(?:\\([^)]*\\))?\\s+)*'
  + '(?:(?:private|fileprivate|internal|public|open)(?:\\(set\\))?\\s+|final\\s+|lazy\\s+|weak\\s+|unowned\\s+'
  + '|nonisolated(?:\\(unsafe\\))?\\s+)*'
  + '(var|let)\\s+\\w+(.*)$');
const CS_TOP = /\b(record\s+(?:struct|class)|class|struct|record|enum)\s+([A-Z]\w*)/g;
const CS_NOT_STATE = /\b(?:static|const|event|delegate|class|struct|record|enum|interface|operator|implicit|explicit)\b/;

function lineOf(code, index) {
  let line = 1;
  for (let k = code.indexOf('\n'); k >= 0 && k < index; k = code.indexOf('\n', k + 1)) {
    line += 1;
  }
  return line;
}

/**
 * Where the declaration that starts at `from` ends: the brace that closes its body, or, for one without a body (a C#
 * positional record `record R(int A);`), the semicolon that ends it.
 */
function declarationEnd(code, depths, from) {
  let parens = 0;
  for (let k = from; k < code.length; k++) {
    const c = code[k];
    parens += c === '(' ? 1 : c === ')' ? -1 : 0;
    if (c === ';' && parens === 0) {
      return k;
    }
    if (c === '{') {
      let end = k + 1;
      while (end < code.length && depths[end + 1] > depths[k]) {
        end += 1;
      }
      return end;
    }
  }
  return code.length - 1;
}

/** The code lines (not blank once comments and strings are blanked) between two positions, both lines included. */
function codeLines(code, from, to) {
  const start = code.lastIndexOf('\n', from) + 1;
  return code.slice(start, to + 1).split('\n').filter((line) => line.trim() !== '').length;
}

/** The lines of a block that sit at the given brace depth: the type's own members, not their bodies. */
function membersAt(code, depths, from, to, depth) {
  const out = [];
  let start = code.lastIndexOf('\n', from) + 1;
  while (start <= to) {
    const stop = code.indexOf('\n', start) < 0 ? code.length : code.indexOf('\n', start);
    const text = code.slice(start, stop);
    const first = text.search(/\S/);
    if (first >= 0 && depths[start + first] === depth) {
      out.push({ text, next: code.slice(stop + 1, stop + 200) });
    }
    start = stop + 1;
  }
  return out;
}

/** Whether a Swift `var` or `let` member line declares stored state: a `let`, an initial value, or observers. */
function swiftStored(member) {
  const m = SWIFT_STORED.exec(member.text);
  if (!m) {
    return false;
  }
  const [, keyword, rest] = m;
  const brace = rest.indexOf('{');
  if (keyword === 'let' || brace < 0) {
    return true;
  }
  const assign = rest.indexOf('=');
  if (assign >= 0 && assign < brace) {
    return true;
  }
  return /^\s*(?:didSet|willSet)\b/.test(rest.slice(brace + 1) + member.next);
}

/** Whether a C# member line at the type's depth is a field or an auto-property (an instance one). */
function csharpStored(member) {
  const text = member.text.replace(/^\s*(?:\[[^\]]*\]\s*)*/, '');
  if (text === '' || /^[{}#:]/.test(text) || /^where\b/.test(text) || CS_NOT_STATE.test(text)) {
    return false;
  }
  if (/\{\s*(?:get|init|set)\s*;/.test(text)) {
    return true;
  }
  const arrow = text.indexOf('=>');
  const assign = text.search(/(?<![=!<>])=(?![=>])/);
  if (arrow >= 0 && (assign < 0 || assign > arrow)) {
    return false;
  }
  const head = assign >= 0 ? text.slice(0, assign) : text;
  return !head.includes('(') && !head.includes('{') && (assign >= 0 || text.trimEnd().endsWith(';'));
}

function addPart(types, key, part) {
  const type = types.get(key) ?? { name: part.name, declared: null, parts: [] };
  type.parts.push(part);
  if (part.declares) {
    type.declared = type.declared ?? part;
  }
  types.set(key, type);
}

/** Every Swift type the files declare, with each block that declares or extends it. */
export function swiftTypes(files, read) {
  const types = new Map();
  const extensions = [];
  for (const file of files) {
    const code = swiftCode(read(file));
    const depths = braceDepths(code);
    for (const m of code.matchAll(SWIFT_TOP)) {
      if (depths[m.index] !== 0) {
        continue;
      }
      const [, kind, name] = m;
      const end = declarationEnd(code, depths, m.index);
      const lineStart = code.lastIndexOf('\n', m.index) + 1;
      const part = {
        name, kind, file, line: lineOf(code, m.index), lines: codeLines(code, m.index, end), declares: kind !== 'extension',
        state: kind === 'class' || kind === 'actor'
          ? membersAt(code, depths, m.index, end, 1).filter(swiftStored).length : 0,
      };
      if (kind === 'extension') {
        extensions.push(part);
      } else {
        const local = /\b(?:private|fileprivate)\b/.test(code.slice(lineStart, m.index));
        addPart(types, local ? `${file}#${name}` : name, part);
      }
    }
  }
  for (const part of extensions) {
    const key = types.has(`${part.file}#${part.name}`) ? `${part.file}#${part.name}` : part.name;
    if (types.has(key)) {
      addPart(types, key, part);
    }
  }
  return types;
}

/** Every C# type the files declare at namespace level, with each partial part of it. */
export function csharpTypes(files, read) {
  const types = new Map();
  for (const file of files) {
    const code = csharpCode(read(file));
    const depths = braceDepths(code);
    const namespace = /^\s*namespace\s+([\w.]+)\s*(;|\{)?/m.exec(code);
    const depth = namespace && namespace[2] !== ';' ? 1 : 0;
    for (const m of code.matchAll(CS_TOP)) {
      if (depths[m.index] !== depth) {
        continue;
      }
      const [, kind, name] = m;
      const end = declarationEnd(code, depths, m.index);
      const lineStart = code.lastIndexOf('\n', m.index) + 1;
      const local = /\bfile\b/.test(code.slice(lineStart, m.index));
      const generic = /^\s*</.test(code.slice(m.index + m[0].length)) ? '<>' : '';
      const key = `${local ? `${file}#` : ''}${namespace ? namespace[1] : ''}.${name}${generic}`;
      addPart(types, key, {
        name, kind, file, line: lineOf(code, m.index), lines: codeLines(code, m.index, end), declares: true,
        state: kind === 'class' ? membersAt(code, depths, m.index, end, depth + 1).filter(csharpStored).length : 0,
      });
    }
  }
  return types;
}

/**
 * The file that stands for a type in its violations: the one named after it if there is one (Player.swift,
 * OpenPiece.cs), else the first that declares it, else the first part's. A violation's key holds the file, so it must
 * not change as parts are added.
 */
function homeFile(type) {
  const files = [...new Set(type.parts.map((p) => p.file))].sort();
  const named = files.find((f) => f.split('/').pop().replace(/\.(swift|cs)$/, '') === type.name);
  return named ?? type.declared?.file ?? files[0];
}

/**
 * The types longer than `limits.typeLines` code lines or holding more than `limits.typeState` stored properties,
 * as violations of the tool "types" (rules "type-length" and "type-state", the symbol the type's name).
 */
export function typeViolations(types, limits) {
  const out = [];
  for (const type of types.values()) {
    const file = homeFile(type);
    const home = type.parts.find((p) => p.file === file);
    const files = new Set(type.parts.map((p) => p.file)).size;
    const lines = type.parts.reduce((sum, p) => sum + p.lines, 0);
    const state = type.parts.reduce((sum, p) => sum + p.state, 0);
    const where = files > 1 ? ` over ${files} files (its extensions or partial parts)` : '';
    if (lines > limits.typeLines) {
      out.push({ tool: 'types', rule: 'type-length', file, symbol: type.name, line: home.line, value: lines,
        limit: limits.typeLines, message: `${type.name} has ${lines} code lines${where}; at most ${limits.typeLines}. `
          + 'Move a responsibility into a type of its own with its own state, not into another extension or partial part.' });
    }
    if (state > limits.typeState) {
      out.push({ tool: 'types', rule: 'type-state', file, symbol: type.name, line: home.line, value: state,
        limit: limits.typeState, message: `${type.name} holds ${state} stored properties; at most ${limits.typeState}. `
          + 'Give a group of them, and the code that writes them, a type of its own.' });
    }
  }
  return out.sort((a, b) => (a.file + a.symbol + a.rule < b.file + b.symbol + b.rule ? -1 : 1));
}

import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const skillsDir = fileURLToPath(new URL('../skills/', import.meta.url));
const namePattern = /^[a-z0-9]+(?:-[a-z0-9]+)*$/;
const triggerPattern = /\b(?:use\s+(?:this\s+)?(?:skill\s+)?(?:when|for)|(?:trigger|activate)(?:s|ed)?\s+(?:when|on)|when(?:ever)?|if the user)\b|适用于|触发条件\s*[：:]?|当(?=[\p{L}])|遇到|用户(?:请求|要求|提到)/iu;

function parseScalar(raw, continuation) {
  const head = raw.trim();
  const block = /^([|>])([+-]?[1-9]|[1-9]?[+-]|[+-])?(?:\s+#.*)?$/.exec(head);

  if (block) {
    const comment = continuation.findIndex(line => line.startsWith('#'));
    const blockLines = comment === -1 ? continuation : continuation.slice(0, comment);
    const explicitIndent = block[2]?.match(/[1-9]/)?.[0];
    const indent = explicitIndent
      ? Number(explicitIndent)
      : blockLines.find(line => line.trim())?.search(/\S/) ?? 0;
    if (blockLines.some(line => line.trim() && line.search(/\S/) < indent)) {
      throw new Error('invalid YAML block indentation');
    }
    const lines = blockLines.map(line => line.slice(indent));
    if (!lines.length) return '';
    const value = lines.join('\n');
    const folded = block[1] === '>' ? value.replace(/(?<=\S)\n(?=\S)/g, ' ').replace(/\n{2,}(?=\S)/g, breaks => breaks.slice(1)) : value;
    const chomp = block[2] ?? '';
    if (chomp.includes('+')) return folded + '\n';
    const trimmed = folded.replace(/\n+$/, '');
    return chomp.includes('-') || !trimmed ? trimmed : trimmed + '\n';
  }

  const scalar = [head, ...continuation.filter(line => !/^\s*#/.test(line))].join('\n').trim();
  const quoted = /^("(?:\\.|[^"\\])*"|'(?:''|[^'])*')(?:[ \t]+#[^\n]*)?$/s.exec(
    scalar.replace(/[ \t]*\n[ \t]*/g, ' '),
  )?.[1];
  if (quoted?.startsWith('"')) return JSON.parse(quoted);
  if (quoted) return quoted.slice(1, -1).replaceAll("''", "'");

  const plain = scalar.replace(/(^|[ \t]+)#[^\n]*/gm, '').replace(/\s*\n\s*/g, ' ').trim();
  if (/^['"[\]{},&*!|>%@`]|^[?:-](?:\s|$)|:(?:\s|$)/.test(plain)) throw new Error('expected a YAML string');
  if (/^(?:null|~|true|false|[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:e[-+]?\d+)?|0x[\da-f]+|0o[0-7]+|[-+]?\.(?:inf|nan))$/i.test(plain)) {
    throw new Error('expected a YAML string');
  }
  return plain;
}

function readFields(lines, errors) {
  const fields = new Map();
  const source = lines.join('\n');
  const entries = [...source.matchAll(/^(?:([\w-]+)|'([\w-]+)'|"([\w-]+)")[ \t]*:(?=[ \t]|$)[ \t]*(.*)$/gm)];
  if (source.slice(0, entries[0]?.index).split('\n').some(line => line.trim() && !line.trimStart().startsWith('#'))) {
    errors.push('Expected a YAML mapping in frontmatter.');
  }

  for (const [index, entry] of entries.entries()) {
    const key = entry[1] ?? entry[2] ?? entry[3];
    if (key !== 'name' && key !== 'description') continue;
    if (fields.has(key)) {
      errors.push('Duplicate frontmatter field: ' + key);
      continue;
    }

    const next = entries[index + 1];
    const remainder = source.slice(entry.index + entry[0].length, next ? next.index - 1 : source.length);
    const continuation = remainder.split('\n').slice(1);
    fields.set(key, '');
    try {
      if (continuation.some(line => line.trim() && !/^(?: +|#)/.test(line))) throw new Error('invalid YAML indentation');
      fields.set(key, parseScalar(entry[4], continuation));
    } catch (error) {
      errors.push('Invalid frontmatter ' + key + ': ' + error.message);
    }
  }

  for (const key of ['name', 'description']) {
    if (!fields.has(key)) errors.push('Missing frontmatter field: ' + key);
    else if (!fields.get(key).trim() && !errors.some(error => error.startsWith('Invalid frontmatter ' + key + ':'))) {
      errors.push('Empty frontmatter field: ' + key);
    }
  }
  return fields;
}

function describesActionAndTrigger(description) {
  const trigger = triggerPattern.exec(description);
  if (!trigger) return false;
  const before = description.slice(0, trigger.index).trim();
  const after = description.slice(trigger.index + trigger[0].length).trim();
  if (!/[\p{L}\p{N}]/u.test(after)) return false;

  // A trigger can lead the description if a separate action clause follows it.
  const timingOnly = /^(?:(?:this skill )?(?:is )?(?:only )?(?:useful|used|applicable|intended|appropriate|recommended)|(?:use|invoke|apply)(?: this skill| it)?|仅在|仅适合|本技能|在)$/i;
  if (/\p{L}/u.test(before) && !timingOnly.test(before)) return true;
  const separator = /[。！？；]|[.!?;](?=\s|$)|[,，](?=\s*\p{L})/u.exec(after);
  return Boolean(separator && /\p{L}/u.test(after.slice(separator.index + 1)));
}

const markdownEscape = /\\([\x21-\x2f\x3a-\x40\x5b-\x60\x7b-\x7e])/g;
const punctuation = String.raw`[\x21-\x2f\x3a-\x40\x5b-\x60\x7b-\x7e]`;
const destinationPart = String.raw`(?:\\(?:${punctuation}|(?!${punctuation}))|[^\s()\\<>])`;
let bareDestination = destinationPart;
for (let depth = 0; depth < 3; depth++) {
  bareDestination = '(?:' + destinationPart + '|\\((?:' + bareDestination + ')*\\))';
}
const destination = String.raw`(?:<((?:\\[<>]|[^<>\n])*)>|(${bareDestination}+))`;
const title = String.raw`(?:"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\((?:\\.|[^()\\])*\))`;
const definition = new RegExp(String.raw`^ {0,3}\[([^\[\]\n]+)\]:[ \t]*(?:\n[ \t]*)?${destination}(?:[ \t]+${title})?[ \t]*$`, 'gm');

function markdownTargets(lines) {
  let fence;
  let source = lines.map(line => {
    const marker = /^ {0,3}(\x60{3,}|~{3,})(.*)$/.exec(line);
    if (fence) {
      if (marker?.[1][0] === fence[0] && marker[1].length >= fence.length && !marker[2].trim()) fence = undefined;
      return '';
    }
    if (marker) {
      fence = marker[1];
      return '';
    }
    return line;
  }).join('\n');

  const references = new Map();
  const label = text => text.trim().replace(/\s+/g, ' ').toLowerCase();
  source = source.replace(/<!--[\s\S]*?-->|(?<!\x60)(\x60+)(?!\x60)[\s\S]*?(?<!\x60)\1(?!\x60)/g, ' ');
  source = source.replace(definition, (_, key, wrapped, bare) => {
    const id = label(key);
    if (!references.has(id)) references.set(id, wrapped ?? bare);
    return '';
  });

  const targets = new Set();
  const brackets = [];
  const inline = new RegExp(String.raw`\(\s*(?:${destination}(?:\s+${title})?|${title})?\s*\)`, 'y');
  const tokens = /\\[\x21-\x2f\x3a-\x40\x5b-\x60\x7b-\x7e]|\n[ \t]*\n|[\[\]]/g;
  for (const token of source.matchAll(tokens)) {
    if (token.index < inline.lastIndex) continue;
    if (token[0] === '[') {
      brackets.push(token.index);
    } else if (token[0].startsWith('\n')) {
      brackets.length = 0;
    } else if (token[0] === ']' && brackets.length) {
      const start = brackets.pop();
      const next = token.index + 1;
      inline.lastIndex = next;
      const link = inline.exec(source);
      if (link) {
        targets.add(link[1] ?? link[2] ?? '');
        continue;
      }

      const ref = /^\[([^\[\]\n]*)\]/.exec(source.slice(next));
      const id = label(ref?.[1] || source.slice(start + 1, token.index));
      if (references.has(id)) {
        targets.add(references.get(id));
        if (ref) inline.lastIndex = next + ref[0].length;
      }
    }
  }
  return targets;
}

function validateSkill(directory) {
  const location = join(skillsDir, directory);
  let content;
  try {
    const filename = join(location, 'SKILL.md');
    if (!statSync(filename).isFile()) return ['SKILL.md must be a regular file.'];
    content = readFileSync(filename, 'utf8');
  } catch (error) {
    return [error.code === 'ENOENT' ? 'Missing SKILL.md' : 'Cannot read SKILL.md: ' + error.message];
  }

  const lines = content.replace(/^\uFEFF/, '').split(/\r\n|\n|\r/);
  if (lines.at(-1) === '') lines.pop();
  const end = lines.findIndex((line, index) => index > 0 && line.trimEnd() === '---');
  if (lines[0]?.trimEnd() !== '---' || end === -1) {
    return ['Expected YAML frontmatter enclosed in --- lines at the start of SKILL.md.'];
  }

  const errors = [];
  const fields = readFields(lines.slice(1, end), errors);
  const name = fields.get('name');
  if (name) {
    if (name.length > 64 || !namePattern.test(name)) {
      errors.push('name must be 1–64 lowercase letters, digits, and single hyphens between segments.');
    }
    if (name !== directory) errors.push('name must exactly match directory "' + directory + '".');
  }

  const description = fields.get('description')?.trim();
  if (description) {
    const length = [...description].length;
    if (length < 50 || length > 1024) errors.push('description must be 50–1024 characters (found ' + length + ').');
    if (!describesActionAndTrigger(description)) {
      errors.push('description must state what it does and when to use it (e.g. "Use when …" or "当……时使用").');
    }
  }

  const body = lines.slice(end + 1);
  if (body.length > 400) errors.push('Body contains ' + body.length + ' lines (limit: 400).');
  for (const target of markdownTargets(body)) {
    const path = target.replace(markdownEscape, '$1').split(/[?#]/, 1)[0];
    if (!path || /^(?:\/|[a-z][a-z\d+.-]*:)/i.test(path)) continue;

    try {
      statSync(join(location, decodeURIComponent(path)));
    } catch (error) {
      if (error instanceof URIError) errors.push('Invalid URL encoding in Markdown link: ' + target);
      else if (error.code === 'ENOENT' || error.code === 'ENOTDIR') errors.push('Missing Markdown link target: ' + target);
      else errors.push('Cannot access Markdown link target: ' + target + ' (' + error.code + ')');
    }
  }
  return errors;
}

function main() {
  let directories;
  try {
    directories = readdirSync(skillsDir, { withFileTypes: true })
      .filter(entry => entry.isDirectory())
      .map(entry => entry.name)
      .sort();
  } catch (error) {
    console.error('FAIL Cannot scan skills/: ' + error.message);
    return 1;
  }
  if (!directories.length) {
    console.error('FAIL No skill directories found in skills/.');
    return 1;
  }

  let failed = 0;
  for (const directory of directories) {
    const errors = validateSkill(directory);
    if (!errors.length) {
      console.log('PASS skills/' + directory);
      continue;
    }
    failed++;
    console.log('FAIL skills/' + directory);
    for (const error of errors) console.log('  - ' + error);
  }
  console.log((failed ? 'FAIL' : 'PASS') + ' summary: ' + (directories.length - failed) + ' passed, ' + failed + ' failed.');
  return failed ? 1 : 0;
}

process.exitCode = main();

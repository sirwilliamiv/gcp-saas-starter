#!/usr/bin/env node
// Dependency-free draft-07 (subset) validator for .ops/portfolio.json.
// Implements exactly what schema/portfolio.schema.json needs:
//   type, required, additionalProperties:false, const, enum, pattern,
//   minLength, minItems, minProperties, minimum, and $ref/$defs resolution.
//
// Usage: node schema/validate-portfolio.mjs [path-to-portfolio.json]
//   default target: ./.ops/portfolio.json
// Exit 0 on PASS, 1 on FAIL.

import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const SCHEMA_PATH = resolve(__dirname, 'portfolio.schema.json');

function loadJson(path, label) {
  let raw;
  try {
    raw = readFileSync(path, 'utf8');
  } catch (err) {
    console.error(`FAIL: cannot read ${label} at ${path}: ${err.message}`);
    process.exit(1);
  }
  try {
    return JSON.parse(raw);
  } catch (err) {
    console.error(`FAIL: ${label} is not valid JSON (${path}): ${err.message}`);
    process.exit(1);
  }
}

// Resolve a "#/$defs/foo" local pointer against the root schema.
function resolveRef(ref, root) {
  if (!ref.startsWith('#/')) {
    throw new Error(`unsupported $ref (only local #/ refs allowed): ${ref}`);
  }
  const parts = ref.slice(2).split('/');
  let node = root;
  for (const part of parts) {
    // JSON pointer unescaping
    const key = part.replace(/~1/g, '/').replace(/~0/g, '~');
    if (node == null || !(key in node)) {
      throw new Error(`cannot resolve $ref: ${ref}`);
    }
    node = node[key];
  }
  return node;
}

function typeOf(value) {
  if (value === null) return 'null';
  if (Array.isArray(value)) return 'array';
  return typeof value; // object, string, number, boolean
}

function jsonTypeMatches(value, expected) {
  const t = typeOf(value);
  if (expected === 'integer') return t === 'number' && Number.isInteger(value);
  if (expected === 'number') return t === 'number';
  return t === expected;
}

const errors = [];
function err(path, msg) {
  errors.push(`${path || '<root>'}: ${msg}`);
}

function validate(value, schema, root, path) {
  // $ref resolution (this schema only uses pure-$ref subschemas)
  if (schema.$ref) {
    let target;
    try {
      target = resolveRef(schema.$ref, root);
    } catch (e) {
      err(path, e.message);
      return;
    }
    validate(value, target, root, path);
    return;
  }

  // const
  if ('const' in schema) {
    if (JSON.stringify(value) !== JSON.stringify(schema.const)) {
      err(path, `must equal const ${JSON.stringify(schema.const)} (got ${JSON.stringify(value)})`);
    }
  }

  // enum
  if ('enum' in schema) {
    const ok = schema.enum.some((e) => JSON.stringify(e) === JSON.stringify(value));
    if (!ok) {
      err(path, `must be one of ${JSON.stringify(schema.enum)} (got ${JSON.stringify(value)})`);
    }
  }

  // type
  if ('type' in schema) {
    const types = Array.isArray(schema.type) ? schema.type : [schema.type];
    if (!types.some((t) => jsonTypeMatches(value, t))) {
      err(path, `expected type ${types.join('|')} (got ${typeOf(value)})`);
      return; // further keyword checks are meaningless on wrong type
    }
  }

  // string keywords
  if (typeOf(value) === 'string') {
    if ('pattern' in schema) {
      const re = new RegExp(schema.pattern);
      if (!re.test(value)) {
        err(path, `does not match pattern ${schema.pattern} (got ${JSON.stringify(value)})`);
      }
    }
    if ('minLength' in schema && value.length < schema.minLength) {
      err(path, `string shorter than minLength ${schema.minLength}`);
    }
  }

  // number keywords
  if (typeOf(value) === 'number') {
    if ('minimum' in schema && value < schema.minimum) {
      err(path, `number below minimum ${schema.minimum} (got ${value})`);
    }
  }

  // array keywords
  if (typeOf(value) === 'array') {
    if ('minItems' in schema && value.length < schema.minItems) {
      err(path, `array has ${value.length} items, fewer than minItems ${schema.minItems}`);
    }
    if (schema.items) {
      value.forEach((item, i) => validate(item, schema.items, root, `${path}[${i}]`));
    }
  }

  // object keywords
  if (typeOf(value) === 'object') {
    const props = schema.properties || {};

    if ('minProperties' in schema) {
      const count = Object.keys(value).length;
      if (count < schema.minProperties) {
        err(path, `object has ${count} properties, fewer than minProperties ${schema.minProperties}`);
      }
    }

    if (Array.isArray(schema.required)) {
      for (const key of schema.required) {
        if (!(key in value)) {
          err(path, `missing required property "${key}"`);
        }
      }
    }

    for (const [key, val] of Object.entries(value)) {
      const childPath = `${path}/${key}`;
      if (key in props) {
        validate(val, props[key], root, childPath);
      } else if (schema.additionalProperties === false) {
        err(path, `additional property "${key}" not allowed`);
      } else if (schema.additionalProperties && typeof schema.additionalProperties === 'object') {
        validate(val, schema.additionalProperties, root, childPath);
      }
    }
  }
}

function main() {
  const target = process.argv[2] || resolve(process.cwd(), '.ops/portfolio.json');
  const schema = loadJson(SCHEMA_PATH, 'schema');
  const data = loadJson(resolve(target), 'portfolio.json');

  validate(data, schema, schema, '');

  if (errors.length === 0) {
    console.log(`PASS: ${target} validates against portfolio.schema.json`);
    process.exit(0);
  }
  console.error(`FAIL: ${target} has ${errors.length} validation error(s):`);
  for (const e of errors) console.error(`  - ${e}`);
  process.exit(1);
}

main();

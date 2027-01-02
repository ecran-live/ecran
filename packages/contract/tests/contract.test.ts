// The contract held to itself: every schema is one, every good example
// passes its schema and every bad one fails it, and the document names
// only files that are there.

import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { Ajv2020 } from 'ajv/dist/2020.js';
import { describe, expect, it } from 'vitest';

const root = join(import.meta.dirname, '..');
const read = (path: string): unknown => JSON.parse(readFileSync(join(root, path), 'utf8'));
const list = (path: string): string[] => (existsSync(join(root, path)) ? readdirSync(join(root, path)).sort() : []);

const kinds = list('schemas').map((file) => basename(file, '.json'));
const ajv = new Ajv2020({ strict: true, allErrors: true });
const validators = new Map(kinds.map((kind) => [kind, ajv.compile(read(`schemas/${kind}.json`) as object)]));

describe('the schemas and their examples', () => {
  it('has a schema', () => {
    expect(kinds.length).toBeGreaterThan(0);
  });

  it('has no examples without a schema', () => {
    expect(list('examples')).toEqual([...kinds].sort());
  });

  for (const kind of kinds) {
    const validate = validators.get(kind);
    const good = list(`examples/${kind}/good`);
    const bad = list(`examples/${kind}/bad`);

    it(`${kind}: has good examples and bad ones`, () => {
      expect(good.length).toBeGreaterThan(0);
      expect(bad.length).toBeGreaterThan(0);
    });

    for (const file of good) {
      it(`${kind}: ${file} passes`, () => {
        const passes = validate?.(read(`examples/${kind}/good/${file}`));
        expect(validate?.errors ?? []).toEqual([]);
        expect(passes).toBe(true);
      });
    }

    for (const file of bad) {
      it(`${kind}: ${file} fails`, () => {
        expect(validate?.(read(`examples/${kind}/bad/${file}`))).toBe(false);
      });
    }
  }
});

describe('the vectors', () => {
  const files = list('vectors');
  // What a vector says in words; every other value is hex.
  const words = new Set(['what', 'from', 'suite', 'code', 'word', 'label', 'plain']);
  const notHex = (node: unknown, name = ''): string[] => {
    if (typeof node === 'string') return words.has(name) || /^([0-9a-f]{2})*$/.test(node) ? [] : [`${name}: ${node}`];
    if (Array.isArray(node)) return node.flatMap((item) => notHex(item, name));
    if (node === null || typeof node !== 'object') return [];
    return Object.entries(node).flatMap(([key, value]) => notHex(value, key));
  };

  it("are the draft's, one whole pairing, one whole first start from an app, and a release's list", () => {
    expect(files).toEqual(['cpace-x25519-sha512.json', 'first-start.json', 'pairing.json', 'release.json']);
  });

  // A release's list is text, held as its bytes stand: its vectors are
  // texts, and no arithmetic's values.
  for (const file of files.filter((file) => file !== 'release.json')) {
    it(`${file}: every value is hex`, () => {
      expect(notHex(read(`vectors/${file}`))).toEqual([]);
    });
  }

  it('release.json: says of each part what it is, and has cases that are taken and cases that are refused', () => {
    const release = read('vectors/release.json') as Record<string, Record<string, unknown>>;
    expect(Object.keys(release)).toEqual(['what', 'signature', 'versions', 'lists', 'feed', 'hearing']);
    for (const part of ['signature', 'versions', 'lists', 'feed', 'hearing']) {
      expect(typeof release[part].what).toBe('string');
    }
    for (const [part, taken] of [
      ['signature', 'held'],
      ['versions', 'ordered'],
      ['lists', 'read'],
      ['feed', 'split'],
    ]) {
      expect((release[part][taken] as unknown[]).length).toBeGreaterThan(0);
      expect((release[part].refused as unknown[]).length).toBeGreaterThan(0);
    }
    expect((release.hearing.cases as unknown[]).length).toBeGreaterThan(0);
  });

  it('pairs with a code the server takes, and says what the examples say', () => {
    const pairing = read('vectors/pairing.json') as {
      code: string;
      session: string;
      sealed: { by_the_device: { plain: string }; by_the_server: { plain: string } };
    };
    const base64url = (hex: string): string => Buffer.from(hex, 'hex').toString('base64url');
    expect(pairing.code).toMatch(/^[0-9]{8}$/);
    expect(validators.get('introduction')?.(JSON.parse(pairing.sealed.by_the_device.plain))).toBe(true);
    expect(validators.get('handover')?.(JSON.parse(pairing.sealed.by_the_server.plain))).toBe(true);
    expect((read('examples/pairing-ask/good/a-device-asks.json') as { session: string }).session).toBe(
      base64url(pairing.session),
    );
  });

  it('starts with a word as a server makes one, held as its SHA-256, and says what the examples say', () => {
    const first = read('vectors/first-start.json') as {
      word: string;
      held: string;
      channel: string;
      sealed: { by_the_device: { plain: string }; by_the_server: { plain: string } };
    };
    const pairing = read('vectors/pairing.json') as { channel: string };
    expect(first.word).toMatch(/^([A-Z2-7]{4}-){7}[A-Z2-7]{4}$/);
    expect(first.held).toBe(createHash('sha256').update(first.word.replaceAll('-', ''), 'ascii').digest('hex'));
    expect(first.channel).not.toBe(pairing.channel);
    expect(validators.get('introduction')?.(JSON.parse(first.sealed.by_the_device.plain))).toBe(true);
    expect(validators.get('handover')?.(JSON.parse(first.sealed.by_the_server.plain))).toBe(true);
  });
});

// The two documents: what an app asks a server, and what a server asks a
// service plugin. Each is held to itself, and together they use every schema.
const documents = ['openapi.json', 'plugin-openapi.json'];

// Every value under a key, wherever it is in a document.
const valuesOf = (key: string, node: unknown): string[] => {
  if (Array.isArray(node)) return node.flatMap((item) => valuesOf(key, item));
  if (node === null || typeof node !== 'object') return [];
  return Object.entries(node).flatMap(([name, value]) =>
    name === key && typeof value === 'string' ? [value] : valuesOf(key, value),
  );
};

// What a path item holds beside its operations (its shared parameters, its
// words) is no operation.
const methods = new Set(['get', 'put', 'post', 'delete', 'options', 'head', 'patch', 'trace']);
const operationsOf = (item: Record<string, unknown>): { operationId?: string }[] =>
  Object.entries(item)
    .filter(([key]) => methods.has(key))
    .map(([, operation]) => operation as { operationId?: string });
const methodsOf = (item: Record<string, unknown>): string[] =>
  Object.keys(item)
    .filter((key) => methods.has(key))
    .sort();

for (const name of documents) {
  describe(`the document ${name}`, () => {
    const document = read(name) as {
      openapi: string;
      paths: Record<string, Record<string, unknown>>;
      components?: { pathItems?: Record<string, Record<string, unknown>> };
    };

    it('is OpenAPI 3.1', () => {
      expect(document.openapi).toMatch(/^3\.1\.\d+$/);
    });

    it('has every path under a version of the contract', () => {
      const paths = Object.keys(document.paths);
      expect(paths.length).toBeGreaterThan(0);
      for (const path of paths) expect(path).toMatch(/^\/v[1-9][0-9]*\//);
    });

    it('names every operation, each once', () => {
      const items = [...Object.values(document.paths), ...Object.values(document.components?.pathItems ?? {})];
      const names = items.flatMap((item) => operationsOf(item).map((operation) => operation.operationId));
      expect(names.every((name) => typeof name === 'string' && name.length > 0)).toBe(true);
      expect(new Set(names).size).toBe(names.length);
    });

    it('points only at what is there', () => {
      const inside = valuesOf('$ref', document).filter((ref) => ref.startsWith('#/'));
      for (const ref of inside) {
        const found = ref
          .slice(2)
          .split('/')
          .reduce<unknown>((node, name) => (node as Record<string, unknown> | undefined)?.[name], document);
        expect(found, ref).toBeDefined();
      }
      const files = [
        ...valuesOf('$ref', document).filter((ref) => !ref.startsWith('#/')),
        ...valuesOf('externalValue', document),
      ];
      expect(files.length).toBeGreaterThan(0);
      for (const file of files) expect(existsSync(join(root, file)), file).toBe(true);
    });

    it('names only good examples, each of the schema beside it', () => {
      for (const example of valuesOf('externalValue', document)) expect(example).toMatch(/^examples\/[a-z-]+\/good\//);
    });
  });
}

// What is no answer to a question: a file plugin's head is read out of the
// file's own text, so no path of either document carries it.
const readFromAFile = ['schemas/file-plugin.json'];

describe('the two documents together', () => {
  it('use every schema that is asked for or answered', () => {
    const used = documents.flatMap((name) => valuesOf('$ref', read(name)).filter((ref) => ref.startsWith('schemas/')));
    for (const schema of readFromAFile) expect(used).not.toContain(schema);
    expect([...new Set([...used, ...readFromAFile])].sort()).toEqual(kinds.map((kind) => `schemas/${kind}.json`));
  });

  it('ask a play of a plugin as an app asks it of the server', () => {
    const app = read('openapi.json') as { paths: Record<string, Record<string, unknown>> };
    const plugin = read('plugin-openapi.json') as {
      components: { pathItems: Record<string, Record<string, unknown>> };
    };
    expect(methodsOf(app.paths['/v1/play/{play}'] ?? {})).toEqual(['get', 'head']);
    expect(methodsOf(plugin.components.pathItems.version ?? {})).toEqual(['get', 'head']);
  });

  it("keep the plugin's kinds to the plugin's document", () => {
    const app = valuesOf('$ref', read('openapi.json'));
    expect(app.filter((ref) => ref.startsWith('schemas/plugin')).length).toBe(0);
  });
});

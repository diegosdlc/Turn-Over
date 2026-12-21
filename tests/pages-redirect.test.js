import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';
import test from 'node:test';
import assert from 'node:assert/strict';

const workflow = readFileSync(new URL('../.github/workflows/pages.yml', import.meta.url), 'utf8');
const script = workflow.match(/<script>(const link=document\.getElementById\("open"\);.*?)<\/script>/)?.[1];
assert.ok(script, 'The Pages redirect script exists');

for (const suffix of ['', '?qa=ai', '?qa=synthetic&lang=es#board']) {
  for (const response of ['valid', 'network-failure', 'invalid-metadata']) {
    test(`Pages preserves ${suffix || 'no parameters'} with ${response}`, async () => {
      const current = new URL('https://example.test/Turn-Over/preview/pr-45/' + suffix);
      const fallback = new URL('builds/123-1/index.html', current).href;
      const link = { href: fallback };
      const redirects = [];
      await runInNewContext(script, {
        document: { getElementById: () => link },
        location: {
          search: current.search,
          hash: current.hash,
          replace: (target) => redirects.push(new URL(target, current).href),
        },
        fetch: async () => {
          if (response === 'network-failure') throw new Error('offline');
          return {
            ok: true,
            json: async () => ({ run_id: response === 'valid' ? '456' : 'invalid', attempt: '2' }),
          };
        },
      });
      const expected = response === 'valid'
        ? new URL('builds/456-2/index.html' + suffix, current).href
        : fallback + suffix;
      assert.deepEqual(redirects, [expected]);
      assert.equal(link.href, fallback + suffix);
    });
  }
}

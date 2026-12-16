# Studio (Mac only)

A local web page for listening to test clips and comparing what the models wrote. It is a development tool, not the product, and it isn't on the internet.

Start it from the repository root, then open http://localhost:4173:

```bash
node web/server.mjs
```

It needs Node.js and has no packages to install. Some clips and models are local files that aren't in Git, so a fresh copy of the repository shows less.

- **Studio:** record or open a clip and turn it into text. Only the Hawrami model runs here.
- **Clips:** the approved public recordings.
- **Results:** final numbers, copied by hand from [RESULTS.md](../docs/entry/RESULTS.md). Update both together.

With the server running, run the tests in a second Terminal window:

```bash
node --test --test-concurrency=1 web/*.test.mjs
```

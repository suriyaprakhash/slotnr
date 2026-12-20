const test = require("node:test");
const assert = require("node:assert/strict");
const {
  summarizeRelease,
  summarizeReleases,
  sortRows,
  nextPageUrl,
  fetchAllReleases,
  formatNumber,
} = require("./downloads.js");

const release = (overrides) => ({
  tag_name: "v1.0.0",
  html_url: "https://example.test/v1.0.0",
  published_at: "2026-12-10T04:12:54Z",
  created_at: "2026-12-09T05:39:42Z",
  prerelease: false,
  draft: false,
  assets: [
    { name: "Slotnr.dmg", download_count: 9 },
    { name: "Slotnr.zip", download_count: 3 },
    { name: "appcast.xml", download_count: 15 },
  ],
  ...overrides,
});

test("appcast counts as other, not as an app download", () => {
  const row = summarizeRelease(release());
  assert.deepEqual(
    { dmg: row.dmg, zip: row.zip, other: row.other, total: row.total },
    { dmg: 9, zip: 3, other: 15, total: 12 },
  );
});

test("missing download_count counts as zero and published_at falls back to created_at", () => {
  const row = summarizeRelease(release({
    published_at: null,
    assets: [{ name: "Slotnr.dmg" }],
  }));
  assert.equal(row.total, 0);
  assert.equal(row.publishedAt, "2026-12-09T05:39:42Z");
});

test("summarizeReleases drops drafts, picks stable latest and most-downloaded", () => {
  const summary = summarizeReleases([
    release({ tag_name: "v1.0.0-rc.1", prerelease: true, published_at: "2026-12-06T14:51:48Z" }),
    release(),
    release({ tag_name: "v-draft", draft: true, published_at: "2026-12-20T00:00:00Z" }),
  ]);
  assert.equal(summary.releaseCount, 2);
  assert.equal(summary.totalDownloads, 24);
  assert.equal(summary.totalAll, 54);
  assert.equal(summary.latest.tag, "v1.0.0");
  assert.equal(summary.rows[0].tag, "v1.0.0"); // newest first
});

test("empty input yields zeroed summary", () => {
  const summary = summarizeReleases([]);
  assert.deepEqual(summary, {
    rows: [], totalDownloads: 0, totalAll: 0, releaseCount: 0, latest: null, mostDownloaded: null,
  });
});

test("sortRows orders by date and by downloads without mutating input", () => {
  const rows = [
    { tag: "old", publishedAt: "2026-01-01T00:00:00Z", total: 5 },
    { tag: "new", publishedAt: "2026-12-01T00:00:00Z", total: 1 },
  ];
  assert.deepEqual(sortRows(rows, "newest").map((r) => r.tag), ["new", "old"]);
  assert.deepEqual(sortRows(rows, "oldest").map((r) => r.tag), ["old", "new"]);
  assert.deepEqual(sortRows(rows, "downloads").map((r) => r.tag), ["old", "new"]);
  assert.equal(rows[0].tag, "old");
});

test("nextPageUrl extracts only rel=next", () => {
  assert.equal(
    nextPageUrl('<https://api.test/p2>; rel="next", <https://api.test/p3>; rel="last"'),
    "https://api.test/p2",
  );
  assert.equal(nextPageUrl('<https://api.test/p1>; rel="prev"'), null);
  assert.equal(nextPageUrl(null), null);
});

test("fetchAllReleases follows pagination and throws on error", async () => {
  const calls = [];
  const fakeFetch = (url) => {
    calls.push(url);
    const page = url.includes("page=2") ? [] : [release()];
    return Promise.resolve({
      ok: true,
      json: () => Promise.resolve(page),
      headers: { get: () => (page.length ? '<https://api.test?page=2>; rel="next"' : null) },
    });
  };
  const all = await fetchAllReleases(fakeFetch, "https://api.test/releases");
  assert.equal(all.length, 1);
  assert.equal(calls.length, 2);

  await assert.rejects(
    () => fetchAllReleases(() => Promise.resolve({ ok: false, status: 403 }), "https://api.test/releases"),
    /403/,
  );
});

test("formatNumber groups thousands", () => {
  assert.equal(formatNumber(12345), "12,345");
  assert.equal(formatNumber(undefined), "0");
});

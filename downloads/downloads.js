/* Download stats for the unlinked /downloads page.
   Reads GitHub Releases (no key, no backend): the API reports a
   download_count per asset, which is the only download signal available.
   App downloads = .dmg/.zip/.pkg assets; appcast.xml and any other
   feed files are reported separately so they never inflate the total. */
(function (global) {
  "use strict";

  var APP_ASSET = /\.(dmg|zip|pkg)$/i;
  var API_BASE = "https://api.github.com/repos/suriyaprakhash/slotnr/releases";
  var MAX_PAGES = 10;

  function assetKind(name) {
    if (/\.(dmg|pkg)$/i.test(name)) return "dmg";
    if (/\.zip$/i.test(name)) return "zip";
    return "other";
  }

  function countOf(asset) {
    return Number.isFinite(asset.download_count) ? asset.download_count : 0;
  }

  function summarizeRelease(release) {
    var row = {
      tag: release.tag_name || "Untagged",
      url: release.html_url || "",
      publishedAt: release.published_at || release.created_at || "",
      isPrerelease: Boolean(release.prerelease),
      dmg: 0,
      zip: 0,
      other: 0,
      total: 0
    };
    (Array.isArray(release.assets) ? release.assets : []).forEach(function (asset) {
      var kind = assetKind(asset.name || "");
      if (kind === "dmg") row.dmg += countOf(asset);
      else if (kind === "zip") row.zip += countOf(asset);
      else row.other += countOf(asset);
    });
    row.total = row.dmg + row.zip;
    return row;
  }

  function compareNewest(a, b) {
    return (b.publishedAt || "").localeCompare(a.publishedAt || "");
  }

  function summarizeReleases(releases) {
    var rows = (Array.isArray(releases) ? releases : [])
      .filter(function (release) { return !release.draft; })
      .map(summarizeRelease)
      .sort(compareNewest);
    var totalDownloads = rows.reduce(function (sum, row) { return sum + row.total; }, 0);
    var totalAll = rows.reduce(function (sum, row) { return sum + row.total + row.other; }, 0);
    var latest = rows.find(function (row) { return !row.isPrerelease; }) || rows[0] || null;
    var mostDownloaded = rows.reduce(function (best, row) {
      return row.total > (best ? best.total : -1) ? row : best;
    }, null);
    return {
      rows: rows,
      totalDownloads: totalDownloads,
      totalAll: totalAll,
      releaseCount: rows.length,
      latest: latest,
      mostDownloaded: mostDownloaded
    };
  }

  function sortRows(rows, sort) {
    var sorted = rows.slice();
    if (sort === "oldest") sorted.sort(function (a, b) { return compareNewest(b, a); });
    else if (sort === "downloads") sorted.sort(function (a, b) { return b.total - a.total; });
    else sorted.sort(compareNewest);
    return sorted;
  }

  function nextPageUrl(linkHeader) {
    if (!linkHeader) return null;
    var match = /<([^>]+)>;\s*rel="next"/.exec(linkHeader);
    return match ? match[1] : null;
  }

  function fetchAllReleases(fetchImpl, baseUrl) {
    var doFetch = fetchImpl || global.fetch;
    if (typeof doFetch !== "function") return Promise.reject(new Error("fetch is unavailable"));
    var base = baseUrl || API_BASE;
    var url = base + (base.indexOf("?") === -1 ? "?per_page=100" : "&per_page=100");
    var all = [];
    var pages = 0;
    function next() {
      pages += 1;
      if (!url || pages > MAX_PAGES) return Promise.resolve(all);
      return doFetch(url, { headers: { Accept: "application/vnd.github+json" } })
        .then(function (response) {
          if (!response.ok) throw new Error("GitHub Releases returned " + response.status);
          return response.json().then(function (releases) {
            all = all.concat(Array.isArray(releases) ? releases : []);
            url = nextPageUrl(response.headers && typeof response.headers.get === "function"
              ? response.headers.get("Link") : null);
            return next();
          });
        });
    }
    return next();
  }

  function formatNumber(value) {
    return Number(value || 0).toLocaleString("en-US");
  }

  function formatDate(iso) {
    if (!iso) return "—";
    var date = new Date(iso);
    if (isNaN(date.getTime())) return "—";
    return new Intl.DateTimeFormat("en-US", { year: "numeric", month: "short", day: "numeric" }).format(date);
  }

  function el(tag, text, className) {
    var node = document.createElement(tag);
    if (text !== undefined && text !== null) node.textContent = text;
    if (className) node.className = className;
    return node;
  }

  function renderSummary(summary) {
    document.getElementById("stat-total").textContent = formatNumber(summary.totalDownloads);
    document.getElementById("stat-releases").textContent = formatNumber(summary.releaseCount);
    document.getElementById("stat-latest").textContent = summary.latest ? summary.latest.tag : "—";
    document.getElementById("stat-latest-date").textContent = summary.latest ? formatDate(summary.latest.publishedAt) : "No releases yet";
    document.getElementById("stat-most").textContent = summary.mostDownloaded ? summary.mostDownloaded.tag : "—";
    document.getElementById("stat-most-count").textContent = summary.mostDownloaded
      ? formatNumber(summary.mostDownloaded.total) + " downloads"
      : "No downloads yet";
  }

  function renderTable(rows) {
    var tbody = document.getElementById("stats-tbody");
    tbody.replaceChildren();
    if (!rows.length) {
      var empty = document.createElement("tr");
      var cell = el("td", "No releases published yet.", "stats-empty");
      cell.colSpan = 7;
      empty.appendChild(cell);
      tbody.appendChild(empty);
      return;
    }
    rows.forEach(function (row) {
      var tr = document.createElement("tr");
      var releaseCell = document.createElement("td");
      if (row.url) {
        var link = document.createElement("a");
        link.href = row.url;
        link.target = "_blank";
        link.rel = "noreferrer";
        link.textContent = row.tag;
        releaseCell.appendChild(link);
      } else {
        releaseCell.textContent = row.tag;
      }
      var typeCell = document.createElement("td");
      typeCell.appendChild(el("span", row.isPrerelease ? "Prerelease" : "Stable",
        "stats-pill" + (row.isPrerelease ? " stats-pill--pre" : "")));
      tr.append(releaseCell, el("td", formatDate(row.publishedAt)), typeCell,
        el("td", formatNumber(row.dmg), "num"), el("td", formatNumber(row.zip), "num"),
        el("td", formatNumber(row.other), "num"), el("td", formatNumber(row.total), "num stats-total-cell"));
      tbody.appendChild(tr);
    });
  }

  function renderChart(rows) {
    var chart = document.getElementById("stats-chart");
    chart.replaceChildren();
    if (!rows.length) {
      chart.appendChild(el("p", "No releases to chart yet.", "stats-empty"));
      return;
    }
    var max = Math.max.apply(null, rows.map(function (row) { return row.total; }));
    rows.forEach(function (row) {
      var item = document.createElement("li");
      item.className = "chart-row";
      var bar = el("div", null, "chart-bar");
      bar.style.width = max > 0 ? Math.max(2, (row.total / max) * 100) + "%" : "0%";
      bar.setAttribute("aria-hidden", "true");
      item.appendChild(el("span", row.tag, "chart-row__release"));
      var track = document.createElement("div");
      track.className = "chart-track";
      track.appendChild(bar);
      item.appendChild(track);
      item.appendChild(el("span", formatNumber(row.total), "chart-row__value"));
      chart.appendChild(item);
    });
  }

  var lastSummary = null;

  function load() {
    var status = document.getElementById("stats-status");
    var errorBox = document.getElementById("stats-error");
    errorBox.hidden = true;
    status.hidden = false;
    status.textContent = "Loading download stats…";
    return fetchAllReleases().then(function (releases) {
      var summary = summarizeReleases(releases);
      lastSummary = summary;
      var sort = document.getElementById("stats-sort").value;
      renderSummary(summary);
      renderTable(sortRows(summary.rows, sort));
      renderChart(sortRows(summary.rows, sort));
      status.hidden = true;
      document.getElementById("stats-updated").textContent =
        "Updated " + new Date().toLocaleTimeString("en-US", { hour: "numeric", minute: "2-digit" }) +
        " · Source: GitHub Releases";
    }).catch(function (error) {
      console.error("Could not load download stats:", error);
      status.hidden = true;
      errorBox.hidden = false;
    });
  }

  var api = {
    assetKind: assetKind,
    summarizeRelease: summarizeRelease,
    summarizeReleases: summarizeReleases,
    sortRows: sortRows,
    nextPageUrl: nextPageUrl,
    fetchAllReleases: fetchAllReleases,
    formatNumber: formatNumber,
    formatDate: formatDate
  };

  if (typeof module !== "undefined" && module.exports) module.exports = api;
  global.SlotnrDownloads = api;

  if (typeof document !== "undefined" && document.getElementById("stats-sort")) {
    document.getElementById("stats-sort").addEventListener("change", function () {
      if (lastSummary) {
        var sorted = sortRows(lastSummary.rows, this.value);
        renderTable(sorted);
        renderChart(sorted);
      }
    });
    var retry = document.getElementById("stats-retry");
    if (retry) retry.addEventListener("click", load);
    load();
  }
})(typeof window !== "undefined" ? window : globalThis);

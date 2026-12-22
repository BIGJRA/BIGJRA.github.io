(function () {
  "use strict";

  const baseUrl = (document.body.getAttribute("data-baseurl") || "").replace(/\/+$/, "");

  // 1. Night mode initialization & toggle
  const nightModeToggle = document.getElementById("nightModeToggle");
  const nightModeIcon = document.getElementById("nightModeIcon");

  function syncNightModeIcon() {
    if (!nightModeIcon) return;
    const isNight = document.body.classList.contains("night-mode");
    nightModeIcon.src = baseUrl + (isNight ? "/assets/images/night.png" : "/assets/images/day.png");
    nightModeIcon.alt = isNight ? "Night Mode Icon" : "Day Mode Icon";
  }

  if (localStorage.getItem("nightMode") === "enabled") {
    document.body.classList.add("night-mode");
  }
  syncNightModeIcon();

  if (nightModeToggle) {
    nightModeToggle.addEventListener("click", function () {
      document.body.classList.toggle("night-mode");
      const isNight = document.body.classList.contains("night-mode");
      localStorage.setItem("nightMode", isNight ? "enabled" : "disabled");
      syncNightModeIcon();
    });
  }

  // 1b. Modded content (AllGen 19.5) toggle
  const moddedModeToggle = document.getElementById("moddedModeToggle");
  const isModdedEnabled = localStorage.getItem("showModdedContent") === "enabled";
  document.body.classList.toggle("show-modded", isModdedEnabled);
  if (moddedModeToggle) {
    moddedModeToggle.checked = isModdedEnabled;
    moddedModeToggle.addEventListener("change", function () {
      const enabled = moddedModeToggle.checked;
      document.body.classList.toggle("show-modded", enabled);
      localStorage.setItem("showModdedContent", enabled ? "enabled" : "disabled");
    });
  }

  // 2. Delegated click handlers (replaces jQuery per-element listeners)
  document.addEventListener("click", function (event) {
    const target = event.target;

    // Open walkthrough images in a new tab
    if (target.matches("img.tabImage")) {
      window.open(target.src, "_blank", "noopener");
      return;
    }

    // Reveal spoiler text
    const spoilerBtn = target.closest(".spoilerBtn");
    if (spoilerBtn) {
      const parent = spoilerBtn.parentElement;
      if (parent) {
        parent.querySelectorAll(".spoilerText").forEach(function (el) {
          el.style.display = "block";
        });
      }
      spoilerBtn.style.display = "none";
      return;
    }

    // Toggle collapsible trainer sections via CSS class
    const showHide = target.closest(".trainer_section .show-hide-text");
    if (showHide) {
      const section = showHide.closest(".trainer_section");
      if (section) {
        const isOpen = section.classList.toggle("is-open");
        showHide.textContent = isOpen ? "[hide]" : "[show]";
      }
    }
  });

  // 3. Scroll-to-top button (passive, rAF-throttled)
  const toTopBtn = document.getElementById("toTopButton");
  if (toTopBtn) {
    toTopBtn.addEventListener("click", function () {
      window.scrollTo({ top: 0, behavior: "smooth" });
    });

    let scrollTicking = false;
    const updateTopBtn = function () {
      scrollTicking = false;
      const y = window.scrollY || document.documentElement.scrollTop;
      toTopBtn.style.display = y > 20 ? "block" : "none";
    };

    window.addEventListener(
      "scroll",
      function () {
        if (!scrollTicking) {
          scrollTicking = true;
          window.requestAnimationFrame(updateTopBtn);
        }
      },
      { passive: true }
    );
    updateTopBtn();
  }

  // 4. Chapter sidebar: desktop collapse, mobile drawer, chapter switcher, active TOC
  const tocSidebar = document.getElementById("tocSidebar");
  const tocCollapseToggle = document.getElementById("tocCollapseToggle");
  const tocExpandToggle = document.getElementById("tocExpandToggle");
  const tocMobileToggle = document.getElementById("tocMobileToggle");

  if (tocSidebar && tocCollapseToggle && tocExpandToggle) {
    const applySidebarCollapsed = function (collapsed) {
      tocSidebar.classList.toggle("is-collapsed", collapsed);
      tocExpandToggle.hidden = !collapsed;
    };

    if (localStorage.getItem("tocSidebarCollapsed") === "true") {
      applySidebarCollapsed(true);
    }

    tocCollapseToggle.addEventListener("click", function () {
      applySidebarCollapsed(true);
      localStorage.setItem("tocSidebarCollapsed", "true");
    });

    tocExpandToggle.addEventListener("click", function () {
      applySidebarCollapsed(false);
      localStorage.setItem("tocSidebarCollapsed", "false");
    });
  }

  if (tocSidebar && tocMobileToggle) {
    tocMobileToggle.addEventListener("click", function () {
      const isOpen = tocSidebar.classList.toggle("is-mobile-open");
      tocMobileToggle.setAttribute("aria-expanded", isOpen ? "true" : "false");
    });

    tocSidebar.addEventListener("click", function (event) {
      if (event.target.closest(".chapter-toc-list a")) {
        tocSidebar.classList.remove("is-mobile-open");
        tocMobileToggle.setAttribute("aria-expanded", "false");
      }
    });
  }

  const chapterSwitcher = document.getElementById("chapterSwitcher");
  if (chapterSwitcher) {
    chapterSwitcher.addEventListener("change", function () {
      if (this.value) {
        window.location.href = this.value;
      }
    });
  }

  // Highlight active heading in sidebar TOC
  const tocLinks = document.querySelectorAll(".chapter-toc-list a[data-toc-anchor]");
  if (tocLinks.length > 0 && "IntersectionObserver" in window) {
    const linkById = new Map();
    const targets = [];

    tocLinks.forEach(function (link) {
      const id = link.getAttribute("data-toc-anchor");
      const heading = id ? document.getElementById(id) : null;
      if (heading) {
        linkById.set(id, link);
        targets.push(heading);
      }
    });

    if (targets.length > 0) {
      let activeLink = null;
      const setActive = function (id) {
        const nextLink = linkById.get(id);
        if (!nextLink || nextLink === activeLink) return;
        if (activeLink) activeLink.classList.remove("is-active");
        nextLink.classList.add("is-active");
        activeLink = nextLink;
      };

      const observer = new IntersectionObserver(
        function (entries) {
          for (let i = 0; i < entries.length; i++) {
            if (entries[i].isIntersecting) {
              setActive(entries[i].target.id);
              break;
            }
          }
        },
        { rootMargin: "-10% 0px -75% 0px", threshold: 0 }
      );

      targets.forEach(function (el) {
        observer.observe(el);
      });
    }
  }

  // 5. Lightweight per-game heading & section search
  const searchCache = {};

  function loadSearchIndex(url) {
    if (searchCache[url]) return searchCache[url];
    searchCache[url] = fetch(url)
      .then(function (resp) {
        if (!resp.ok) throw new Error("Failed to load search index");
        return resp.json();
      })
      .catch(function () {
        return { entries: [] };
      });
    return searchCache[url];
  }

  function escapeHtml(str) {
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  document.querySelectorAll("[data-search-index]").forEach(function (container) {
    const indexUrl = container.getAttribute("data-search-index");
    const input = container.querySelector(".walkthrough-search-input");
    const resultsEl = container.querySelector(".walkthrough-search-results");
    if (!indexUrl || !input || !resultsEl) return;

    const renderResults = function (entries, query) {
      const q = query.trim().toLowerCase();
      if (!q) {
        resultsEl.hidden = true;
        resultsEl.innerHTML = "";
        return;
      }

      const matches = [];
      for (let i = 0; i < entries.length; i++) {
        const entry = entries[i];
        const titleLower = entry.t.toLowerCase();
        const chapterLower = entry.c.toLowerCase();
        const idx = titleLower.indexOf(q);
        if (idx !== -1 || chapterLower.indexOf(q) !== -1) {
          const score = idx === 0 ? 0 : idx > 0 ? 1 : 2;
          matches.push({ entry: entry, score: score });
        }
      }

      matches.sort(function (a, b) {
        if (a.score !== b.score) return a.score - b.score;
        return a.entry.l - b.entry.l;
      });

      const top = matches.slice(0, 25);
      if (top.length === 0) {
        resultsEl.innerHTML = '<div class="search-no-results">No matching sections found.</div>';
      } else {
        resultsEl.innerHTML = top
          .map(function (m) {
            const e = m.entry;
            const meta = e.l === 1 ? e.g : e.c + " • " + e.g;
            return (
              '<a class="search-result-item" href="' +
              escapeHtml(baseUrl + e.u) +
              '">' +
              '<div class="search-result-title">' +
              escapeHtml(e.t) +
              "</div>" +
              '<div class="search-result-meta">' +
              escapeHtml(meta) +
              "</div></a>"
            );
          })
          .join("");
      }
      resultsEl.hidden = false;
    };

    input.addEventListener("focus", function () {
      loadSearchIndex(indexUrl);
    });

    input.addEventListener("input", function () {
      const value = input.value;
      if (!value.trim()) {
        resultsEl.hidden = true;
        resultsEl.innerHTML = "";
        return;
      }
      loadSearchIndex(indexUrl).then(function (data) {
        renderResults(data.entries || [], value);
      });
    });

    input.addEventListener("keydown", function (event) {
      if (event.key === "Escape") {
        resultsEl.hidden = true;
        input.blur();
      }
    });

    document.addEventListener("click", function (event) {
      if (!container.contains(event.target)) {
        resultsEl.hidden = true;
      }
    });
  });
})();

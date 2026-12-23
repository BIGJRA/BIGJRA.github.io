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
  const allgenHeaderToggle = document.getElementById("allgenHeaderToggle");

  function syncModdedUI(enabled) {
    document.body.classList.toggle("show-modded", enabled);
    if (moddedModeToggle) moddedModeToggle.checked = enabled;
    if (allgenHeaderToggle) {
      allgenHeaderToggle.textContent = enabled ? "AllGen Mod: ON" : "AllGen Mod: OFF";
      allgenHeaderToggle.setAttribute("aria-pressed", enabled ? "true" : "false");
      allgenHeaderToggle.classList.toggle("is-on", enabled);
    }
  }

  syncModdedUI(localStorage.getItem("showModdedContent") === "enabled");

  if (moddedModeToggle) {
    moddedModeToggle.addEventListener("change", function () {
      const enabled = moddedModeToggle.checked;
      localStorage.setItem("showModdedContent", enabled ? "enabled" : "disabled");
      syncModdedUI(enabled);
    });
  }

  if (allgenHeaderToggle) {
    allgenHeaderToggle.addEventListener("click", function () {
      const enabled = !document.body.classList.contains("show-modded");
      localStorage.setItem("showModdedContent", enabled ? "enabled" : "disabled");
      syncModdedUI(enabled);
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

  // 6. Persistent walkthrough checklist (encounters, battles, items, modded entries, tables)
  const chapterContent = document.querySelector(".chapter-content");
  if (chapterContent) {
    const storageKey = "wt_checklist:" + window.location.pathname.replace(/\/+$/, "");
    let savedMap = {};
    try {
      const raw = localStorage.getItem(storageKey);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && typeof parsed === "object") savedMap = parsed;
      }
    } catch (_) {
      savedMap = {};
    }

    const persistChecklist = function () {
      try {
        const keys = Object.keys(savedMap);
        if (keys.length === 0) {
          localStorage.removeItem(storageKey);
        } else {
          localStorage.setItem(storageKey, JSON.stringify(savedMap));
        }
      } catch (_) {
        // ignore storage quota errors
      }
    };

    const seenKeys = Object.create(null);
    const makeItemKey = function (prefix, text) {
      const norm = String(text || "").trim().replace(/\s+/g, " ").slice(0, 90);
      const base = prefix + ":" + norm;
      const count = (seenKeys[base] || 0) + 1;
      seenKeys[base] = count;
      return count === 1 ? base : base + "#" + count;
    };

    const allCheckboxes = [];
    const updateSidebarStats = function () {
      if (!statusEl) return;
      const checkedCount = allCheckboxes.reduce(function (acc, cb) {
        return acc + (cb.checked ? 1 : 0);
      }, 0);
      statusEl.textContent = checkedCount + " / " + allCheckboxes.length + " done";
    };

    let statusEl = null;

    const attachCheckbox = function (targetEl, mountEl, key, prepend) {
      if (!targetEl || !mountEl || targetEl.dataset.wtCheckedInit) return;
      targetEl.dataset.wtCheckedInit = "1";

      const cb = document.createElement("input");
      cb.type = "checkbox";
      cb.className = "wt-check";
      cb.setAttribute("aria-label", "Mark completed");
      cb.checked = !!savedMap[key];

      if (cb.checked) {
        targetEl.classList.add("is-completed");
      }

      cb.addEventListener("click", function (e) {
        e.stopPropagation();
      });

      cb.addEventListener("change", function () {
        if (cb.checked) {
          targetEl.classList.add("is-completed");
          savedMap[key] = 1;
        } else {
          targetEl.classList.remove("is-completed");
          delete savedMap[key];
        }
        persistChecklist();
        updateSidebarStats();
      });

      if (prepend) {
        mountEl.insertBefore(cb, mountEl.firstChild);
      } else {
        mountEl.appendChild(cb);
      }
      allCheckboxes.push(cb);
    };

    // Encounter table rows
    chapterContent.querySelectorAll(".encounter_section table").forEach(function (table) {
      const headerEl = table.querySelector("thead th");
      const headerText = headerEl ? headerEl.textContent.trim() : "enc";
      table.querySelectorAll("tr").forEach(function (tr) {
        const firstTd = tr.querySelector("td");
        if (!firstTd) return;
        const key = makeItemKey("enc", headerText + "|" + firstTd.textContent);
        attachCheckbox(tr, firstTd, key, true);
      });
    });

    // Other checkable tables (AllGen Evolution/Breeding, Raid Dens, Move Tutors, Bee's Dex tables)
    chapterContent.querySelectorAll(".modded-content table, .den_table table, .tutor_table table, .chapter-content > table").forEach(function (table) {
      if (table.closest(".encounter_section") || table.closest(".trainer_section") || table.closest(".shop_section")) return;
      table.querySelectorAll("tr").forEach(function (tr) {
        const firstTd = tr.querySelector("td");
        if (!firstTd) return;
        const key = makeItemKey("tbl", firstTd.textContent);
        attachCheckbox(tr, firstTd, key, true);
      });
    });

    // Trainer / Boss battle headers
    chapterContent.querySelectorAll(".trainer_section").forEach(function (section) {
      const headerTh = section.querySelector(".header-th");
      const titleEl = headerTh ? headerTh.querySelector("strong") : null;
      if (!headerTh || !titleEl) return;
      const key = makeItemKey("battle", titleEl.textContent);
      attachCheckbox(section, headerTh, key, true);
    });

    // Checklist bullets (hidden items, quests, modded encounters, relationship choices)
    chapterContent.querySelectorAll("ul > li, ol > li").forEach(function (li) {
      if (li.closest("#quote") || li.closest(".spoilerDiv")) return;
      const key = makeItemKey("li", li.textContent);
      attachCheckbox(li, li, key, true);
    });

    // Standalone modded encounter paragraphs
    chapterContent.querySelectorAll(".modded-content > p").forEach(function (p) {
      const key = makeItemKey("mod", p.textContent);
      attachCheckbox(p, p, key, true);
    });

    // Add compact progress & reset bar in the TOC sidebar if there are checkable items
    const tocSidebarEl = document.getElementById("tocSidebar");
    if (tocSidebarEl && allCheckboxes.length > 0) {
      const bar = document.createElement("div");
      bar.className = "checklist-sidebar-bar";

      statusEl = document.createElement("span");
      statusEl.className = "checklist-progress-text";

      const resetBtn = document.createElement("button");
      resetBtn.type = "button";
      resetBtn.className = "checklist-reset-btn";
      resetBtn.textContent = "Reset";
      resetBtn.title = "Clear all completed checkmarks on this page";
      resetBtn.addEventListener("click", function () {
        allCheckboxes.forEach(function (cb) {
          cb.checked = false;
        });
        chapterContent.querySelectorAll(".is-completed").forEach(function (el) {
          el.classList.remove("is-completed");
        });
        savedMap = {};
        persistChecklist();
        updateSidebarStats();
      });

      bar.appendChild(statusEl);
      bar.appendChild(resetBtn);
      tocSidebarEl.appendChild(bar);
      updateSidebarStats();
    }
  }
})();

# Changelog

All notable changes to this project will be documented in this file.

## [0.1.4] - 2026-12-23

### Added
- Integrated all 214 AllGen Mod encounter/event/password entries and 86 AllGen Evolution & Breeding entries (`_utils/allgen_reborn_data.json`, `_utils/md_generator.rb`) into toggleable `.modded-content.allgen-mod-section` blocks across Reborn chapters and Appendices, plus searchable entries in `reborn-search.json`.
- Added a header `AllGen Mod: ON/OFF` toggle button on Reborn pages (`src/_layouts/default.html`, `src/assets/js/myscripts.js`, `src/assets/css/style.scss`) synced with the home-page **Show Modded Content** setting (`showModdedContent` / `body.show-modded`).

## [0.1.3] - 2026-12-21

### Changed
- Moved all 100 wild **AllGen 19.5** Pokémon encounters directly inside their corresponding `.encounter_section` HTML tables as `<tr class="modded-content">` rows via `_utils/allgen_encounters.json` and `_utils/md_generator.rb`, with `body.show-modded tr.modded-content { display: table-row; }` in `src/assets/css/style.scss` and automatic checklist checkboxes.
- Removed redundant standalone wild-encounter `<div class="modded-content">` paragraphs from `src/_raw/reborn/*.md` while keeping Event, Password, Trade, Mystery Egg, Shop, and Quest `.modded-content` entries intact, and regenerated `src/reborn.md` + `src/reborn-chapters/*.md`.

## [0.1.2] - 2026-12-21

### Added
- Added a persistent per-chapter checklist (`src/assets/js/myscripts.js`, `src/assets/css/style.scss`) for encounters, trainer/boss battles, list items, modded entries, and evolution/den/tutor tables, crossing out completed items at reduced opacity with a sidebar progress counter and reset button.
- Added a **Show Modded Content (AllGen 19.5)** checkbox on the home page (`src/index.md`) persisted via `localStorage` and applied before first paint (`src/_layouts/default.html`, `src/assets/js/myscripts.js`, `src/assets/css/style.scss`).
- Integrated all **AllGen 19.5** Reborn catchable locations, encounter methods, times of day, and conditions into their corresponding chapters (`src/_raw/reborn/main_ep_01.md`–`main_ep_19.md` and `post_ep_01.md`–`post_ep_09.md`) wrapped in `.modded-content`.
- Added the **AllGen 19.5 Evolution & Breeding Conditions** reference table and `partner` / `partnerpoke` password entry to `src/_raw/reborn/appendices.md`.

## [0.1.1] - 2026-12-21

### Fixed
- Populated all battle, shop, encounter, tutor, raid den, mining, pickup, held-item, and move tables in `--no-game-data` builds (such as fork GitHub Pages deployments without private script secrets) via pre-cached compressed table bundles in `_utils/table_cache/{reborn,rejuv,deso}.json.gz`.
- Rewrote encounter time/rod icon paths inside cached tables to use Jekyll `relative_url` with lazy loading so icons render properly on subpath deployments.
- Added direct fallback rendering in `PreviewFunctionWrapper` for self-contained `!tutor` and explicit-price `!shop` macros, and strengthened `.trainer_section` collapsible table CSS selectors.

### Added
- Added `_utils/refresh_table_cache.rb` and `rake refresh_table_cache` to re-sync cached game tables from upstream.
- Added GitHub issue and pull request templates under `.github/`.

## [0.1.0] - 2026-12-15

### Added
- Replaced monolithic single-page walkthroughs with fast Game Hub pages (`/reborn/`, `/rejuvenation/`, `/desolation/`) and paginated per-chapter pages (`/<game>/<chapter-slug>/`).
- Added a sticky collapsible Table of Contents sidebar on desktop (with mobile drawer toggle) featuring a chapter switcher dropdown, active-section scroll highlight, and top/bottom Previous & Next chapter navigation.
- Added lightweight per-game heading & section search (`src/assets/data/<game>-search.json`) accessible from each Game Hub and chapter sidebar.
- Added `--no-game-data` preview mode to `wt_generator.rb` and `Rakefile` (`rake generate_preview_all`, `rake preview`) for building and previewing without the private game scripts repositories.

### Changed
- Updated `.gitignore` to exclude generated chapter/search artifacts, local editor configs, and `test_local.bat`.
- Updated all layout, generator, asset, and JS URLs to use Jekyll `relative_url` and `data-baseurl` so images, scripts, and navigation work on GitHub Pages project subpath deployments (forks).
- Updated `.github/workflows/jekyll-gh-pages.yml` to trigger automatically on pushes to `main` (including PR merges) in addition to manual `workflow_dispatch`.
- Updated `.github/workflows/jekyll-gh-pages.yml` to fall back to `--no-game-data` when `PRIVATE_REPO_PAT` / `PRIVATE_REPO_GIT_URL` secrets are unset (allowing builds on forks).
- Rewrote cross-chapter `#anchor` links at generation time to point to `/<game>/<target-chapter>/#<anchor>`.
- Fixed Rejuvenation Chapter 16 Paragon/Renegade slug collision (`chapter-16-paragon` and `chapter-16-renegade`).
- Removed jQuery and replaced `src/assets/js/myscripts.js` with lightweight vanilla JS using event delegation and passive `requestAnimationFrame`-throttled scroll handling.
- Moved trainer table initial collapse state to CSS (`.trainer_section`) and added `content-visibility: auto` to heavy table containers.
- Added `loading="lazy" decoding="async"` to walkthrough and encounter images.

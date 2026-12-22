# BIGJRA.github.io

Welcome to the BIGJRA.github.io repository! This is my ever-evolving Pokemon Reborn, Rejuvenation, and Desolation walkthrough project, forged through years of experience with web development and learning new tips and tricks.

The project is built using Jekyll and includes scripts that generate dynamic content based on a local copy of game files - instructions for building the project are below.

There are two major steps being done in this build process:

1. Ruby-based markdown build (`wt_generator.rb`) that imports data from the game's files and raw walkthrough markdown files, creating:
   - Game Hub / Table of Contents pages (`src/<game>.md`)
   - Paginated per-chapter pages (`src/<game>-chapters/<slug>.md`)
   - Navigation manifests (`src/_data/<game>_chapters.yml`) and lightweight section search indexes (`src/assets/data/<game>-search.json`)
2. Jekyll converts the generated markdown and layouts into browser-ready HTML files in `_site/`.

## Prerequisites

Before you get started, make sure you have the following:

- **Ruby**: Installed on your machine. [Install Ruby](https://www.ruby-lang.org/en/documentation/installation/)
- **Bundler**: For managing Ruby gems. Install it with `gem install bundler`.
- **Git**: For version control and cloning repositories. [Install Git](https://git-scm.com/book/en/v2/Getting-Started-Installing-Git)

## Preparing Walkthrough Markdown via Ruby Command

The primary Ruby script in this project, `wt_generator.rb`, generates the Game Hub, paginated chapter markdown files, and search index based on the scripts and game data. You need to run this script with the appropriate arguments.

### Command Syntax

Default rake commands can be executed to easily generate markdown files: `rake generate_reborn`, `rake generate_rejuv`, `rake generate_deso` respectively. If you do not have access to the private game scripts repositories, you can generate the site using the pre-cached game data tables (`_utils/table_cache/<game>.json.gz`) with `rake generate_preview_all` (or `rake preview` to generate and serve). To refresh the cached tables from upstream, run `rake refresh_table_cache`.

ruby wt_generator.rb <game> <scripts directory | --no-game-data> <output file>

- `<game>`: Specify the game type (`reborn`/`rejuv`/`deso`).
- `<scripts directory | --no-game-data>`: Path to the directory containing the game's `Scripts` directory, or `--no-game-data` to build using pre-cached game tables in `_utils/table_cache/` without private game scripts.
- `<output file>`: Path to the Game Hub markdown file where the generated hub will be saved. To serve with Jekyll later, this by default should be `./src/<game>.md` (which also writes `./src/<game>-chapters/`, `./src/_data/<game>_chapters.yml`, and `./src/assets/data/<game>-search.json`).

## Building and Running Locally

Jekyll is configured in this project to serve appropriate files in the `src` directory. To build and run the site locally, use the following commands:

1. **Install Dependencies**:

   `bundle install`

2. **Build the Jekyll Site**:

   `rake build`

3. **Serve the Site Locally**:

   `rake serve`

   Open [http://localhost:4000](http://localhost:4000) in your web browser to view the site.

## Contributing

If you want to contribute to this project, please follow the standard open-source practices: fork, create a branch, commit your changes, push, and open a pull request back to my repository. In particular, 99% of errors with walkthrough information can be solved by editing the appropriate raw markdown section in the `_raw` directory.
 
Do not feed any portion of this project to LLM tools of any kind.

Please join my [Discord Server](https://discord.gg/3r83avH4sv) with any questions or for more significant contributions! Thank you.

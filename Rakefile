require 'rake'
require 'json'
require 'fileutils'

begin
  require 'dotenv'
  Dotenv.load
rescue LoadError
  # dotenv is optional for preview tasks
end

CONFIG_FILE = ".scripts_versions.json"

def ensure_scripts_repo(name)
  private_repo_pat = ENV["PRIVATE_REPO_PAT"]
  private_repo_git_url = ENV["PRIVATE_REPO_GIT_URL"]

  if private_repo_pat.nil? || private_repo_git_url.nil?
    abort "❌ Missing PRIVATE_REPO_PAT or PRIVATE_REPO_GIT_URL environment variables."
  end

  config = JSON.parse(File.read(CONFIG_FILE))
  commit = config[name]
  dir = "_scripts_#{name}"

  repo_url = "https://x-access-token:#{private_repo_pat}@#{private_repo_git_url}"

  unless Dir.exist?(dir)
    puts "Cloning #{repo_url} into #{dir}..."
    sh "git clone #{repo_url} #{dir}"
  end

  Dir.chdir(dir) do
    puts "Fetching latest changes..."
    sh "git fetch --all"
    puts "Checking out #{commit} for #{name}..."
    sh "git checkout #{commit}"
  end

  dir
end

desc "Serve Jekyll site"
task :serve do
  sh "bundle exec jekyll serve --source src --destination _site"
end

desc "Build Jekyll site"
task :build do
  sh "bundle exec jekyll build --source src --destination _site"
end

desc "Generate Markdown for Reborn"
task :generate_reborn do
  dir = ensure_scripts_repo("reborn")
  sh "ruby wt_generator.rb reborn #{dir} src/reborn.md"
end

desc "Generate Markdown for Rejuvenation"
task :generate_rejuv do
  dir = ensure_scripts_repo("rejuv")
  sh "ruby wt_generator.rb rejuv #{dir} src/rejuv.md"
end

desc "Generate Markdown for Desolation"
task :generate_deso do
  dir = ensure_scripts_repo("deso")
  sh "ruby wt_generator.rb deso #{dir} src/deso.md"
end

desc "Generate preview Markdown for Reborn (no game scripts required)"
task :generate_preview_reborn do
  sh "ruby wt_generator.rb reborn --no-game-data src/reborn.md"
end

desc "Generate preview Markdown for Rejuvenation (no game scripts required)"
task :generate_preview_rejuv do
  sh "ruby wt_generator.rb rejuv --no-game-data src/rejuv.md"
end

desc "Generate preview Markdown for Desolation (no game scripts required)"
task :generate_preview_deso do
  sh "ruby wt_generator.rb deso --no-game-data src/deso.md"
end

desc "Generate preview Markdown for all games (uses cached tables, no game scripts required)"
task generate_preview_all: %i[generate_preview_reborn generate_preview_rejuv generate_preview_deso]

desc "Refresh cached game tables in _utils/table_cache/ from upstream bigjra.github.io"
task :refresh_table_cache do
  sh "ruby _utils/refresh_table_cache.rb"
end

desc "Generate preview Markdown for all games and serve locally"
task preview: %i[generate_preview_all serve]
# The Markdown to be processed by Jekyll is not committed directly - instead, it is processed
# by this script to ensure game data is being pulled effectively.
# Run with arguments <game>, <scripts directory | --no-game-data>, <outputfile path>

require 'fileutils'
require 'json'
require 'yaml'
require_relative '_utils/md_generator'

preview_flag = ARGV.delete('--no-game-data') || ARGV.delete('--preview')
if ARGV.length == 2 && preview_flag
  game = ARGV[0]
  scripts_dir = nil
  output_file = ARGV[1]
elsif ARGV.length == 3
  game = ARGV[0]
  scripts_dir = ARGV[1]
  output_file = ARGV[2]
  preview_flag ||= ['NONE', 'none'].include?(scripts_dir)
else
  puts "Usage: ruby wt_generator.rb <game> <scripts directory | --no-game-data> <output file>"
  exit 1
end

unless %w[reborn rejuv deso].include?(game)
  puts "Invalid game type. Please specify 'reborn', 'deso', or 'rejuv'."
  exit 1
end

result = generate_md_text(game, scripts_dir, preview: !!preview_flag)
hub_contents = result[:hub]
chapters = result[:chapters]
search_index = result[:search_index]
puts "Generated hub and #{chapters.length} paginated chapters for #{game}#{preview_flag ? ' (preview mode)' : ''}!"

# Write Game Hub file
begin
  dir = File.dirname(output_file)
  if File.exist?(output_file)
    arch_dir = File.join(dir, '_arch')
    FileUtils.mkdir_p(arch_dir)
    timestamp = Time.now.utc.strftime('%Y%m%dT%H%M%SZ')
    base = File.basename(output_file, '')
    new_name = File.join(arch_dir, "#{base}.#{timestamp}")
    File.rename(output_file, new_name)
    puts "Existing file renamed to #{new_name}"
  end

  File.write(output_file, hub_contents)
  puts "Wrote Game Hub to #{output_file}!"
rescue => e
  STDERR.puts "Error writing output file: #{e.message}"
  exit 1
end

# Write paginated chapter files, _data navigation manifest, and search index JSON
begin
  src_dir = File.dirname(output_file)
  paginated_dir = File.join(src_dir, "#{game}-chapters")
  FileUtils.rm_rf(paginated_dir)
  FileUtils.mkdir_p(paginated_dir)

  chapters.each do |chapter|
    page_title = if chapter[:slug] == 'appendices'
                   "#{LONGNAMES[game].capitalize} Appendices"
                 elsif chapter[:slug] == 'karma-files-paragon'
                   "#{LONGNAMES[game].capitalize} Karma Files (Paragon)"
                 elsif chapter[:slug] == 'karma-files-renegade'
                   "#{LONGNAMES[game].capitalize} Karma Files (Renegade)"
                 elsif chapter[:slug].start_with?('postgame-episode-')
                   episode_num = chapter[:slug].sub('postgame-episode-', '')
                   "#{LONGNAMES[game].capitalize} Postgame Episode #{episode_num}"
                 elsif chapter[:slug].start_with?('episode-')
                   episode_num = chapter[:slug].sub('episode-', '')
                   "#{LONGNAMES[game].capitalize} Episode #{episode_num}"
                 elsif chapter[:slug].start_with?('chapter-')
                   chapter_num = chapter[:slug].sub('chapter-', '')
                   "#{LONGNAMES[game].capitalize} Chapter #{chapter_num}"
                 else
                   "#{LONGNAMES[game].capitalize} #{chapter[:title]}"
                 end

    front_matter = {
      'layout' => 'chapter',
      'body_class' => 'chapter-page',
      'title' => page_title,
      'permalink' => chapter[:url],
      'game_key' => game,
      'game_name' => LONGNAMES[game].capitalize,
      'game_url' => "/#{LONGNAMES[game]}/",
      'chapter_slug' => chapter[:slug],
      'chapter_title' => chapter[:title],
      'search_index' => "/assets/data/#{game}-search.json",
      'toc' => chapter[:toc].map { |h| { 'level' => h[:level], 'title' => h[:title], 'anchor' => h[:anchor] } }
    }

    if chapter[:prev_chapter]
      front_matter['prev_title'] = chapter[:prev_chapter][:title]
      front_matter['prev_url'] = chapter[:prev_chapter][:url]
    end
    if chapter[:next_chapter]
      front_matter['next_title'] = chapter[:next_chapter][:title]
      front_matter['next_url'] = chapter[:next_chapter][:url]
    end

    page_content = "#{YAML.dump(front_matter)}---\n\n#{chapter[:content]}"
    page_file = File.join(paginated_dir, "#{chapter[:slug]}.md")
    File.write(page_file, page_content.strip)
  end

  data_dir = File.join(src_dir, '_data')
  FileUtils.mkdir_p(data_dir)
  chapters_manifest = chapters.map do |c|
    {
      'title' => c[:title],
      'slug' => c[:slug],
      'url' => c[:url],
      'group' => c[:group]
    }
  end
  File.write(File.join(data_dir, "#{game}_chapters.yml"), YAML.dump(chapters_manifest))

  search_dir = File.join(src_dir, 'assets', 'data')
  FileUtils.mkdir_p(search_dir)
  File.write(File.join(search_dir, "#{game}-search.json"), JSON.generate(search_index))

  puts "Generated #{chapters.length} paginated chapter files in #{paginated_dir}"
rescue => e
  STDERR.puts "Error writing paginated chapter files: #{e.message}"
  exit 1
end

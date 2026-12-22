# Refreshes _utils/table_cache/<game>.json.gz by aligning raw walkthrough macros
# in src/_raw/<game>/ against the publicly rendered upstream pages on bigjra.github.io.

require 'fileutils'
require 'json'
require 'net/http'
require 'uri'
require 'zlib'
require_relative 'common'

UPSTREAM_URLS = {
  'reborn' => 'https://bigjra.github.io/reborn/',
  'rejuv'  => 'https://bigjra.github.io/rejuvenation/',
  'deso'   => 'https://bigjra.github.io/desolation/'
}.freeze

DIV_CLASSES = %w[
  trainer_section
  shop_section
  encounter_section
  tutor_table
  mining_table
  pickup_table
  den_table
  tower-table
].freeze

EXPECTED_BLOCKS = {
  'battle'        => [['trainer_section', 1]],
  'dbattle'       => [['trainer_section', 1]],
  'boss'          => [['trainer_section', 1]],
  'partner'       => [['trainer_section', 1]],
  'newself'       => [['trainer_section', 1]],
  'btsinglesboss' => [['trainer_section', REBORN_BT_SINGLES.length]],
  'btdoublesboss' => [['trainer_section', REBORN_BT_DOUBLES.length]],
  'ttbattles'     => [['trainer_section', REBORN_THEME_TEAMS.length]],
  'shop'          => [['shop_section', 1]],
  'cshop'         => [['shop_section', 1]],
  'enc'           => [['encounter_section', 1]],
  'tutor'         => [['tutor_table', 1]],
  'mine'          => [['mining_table', 1]],
  'wildheld'      => [['mining_table', 1]],
  'pickup'        => [['pickup_table', 1]],
  'raid'          => [['den_table', 2]],
  'xtpool'        => [['tower-table', 1]],
  'move'          => [['move_p', 1]]
}.freeze

def fetch_upstream_html(url)
  uri = URI.parse(url)
  response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https') do |http|
    req = Net::HTTP::Get.new(uri)
    req['User-Agent'] = 'Mozilla/5.0'
    http.request(req)
  end
  raise "HTTP #{response.code} fetching #{url}" unless response.is_a?(Net::HTTPSuccess)

  response.body.force_encoding('UTF-8')
end

def load_ordered_events(game)
  events = []
  div_re = /<div\s+class="(#{DIV_CLASSES.map { |c| Regexp.escape(c) }.join('|')})"/

  %w[main para rene post appendices].each do |chapter_type|
    chapter_num = %w[para rene].include?(chapter_type) ? 15 : 1
    loop do
      raw_md = load_chapter_md(game, chapter_type, chapter_num)
      break unless raw_md

      raw_md.each_line.with_index(1) do |line, lineno|
        next if line.start_with?('//')

        line.scan(div_re) do |match|
          events << [:hardcoded_div, chapter_type, chapter_num, lineno, match[0], line.strip]
        end

        stripped = line.strip
        if !stripped.empty? && line.start_with?('!')
          fname = stripped[1..].split('(', 2).first.strip
          events << [:macro, chapter_type, chapter_num, lineno, fname, stripped] unless fname == 'img'
        end
      end

      chapter_num += 1
      break if chapter_type == 'appendices'
    end
  end

  events
end

def extract_html_tokens(html)
  div_open_re = /<div\s+class="(#{DIV_CLASSES.map { |c| Regexp.escape(c) }.join('|')})"[^>]*>/
  div_tag_re  = /<\/?div\b[^>]*>/
  move_p_re   = /<p>([^<\n]+?:\s*(?:[^\n<]+\|\s*){3,}[^\n<]+)<\/p>/

  tokens = []
  pos = 0

  while (m = div_open_re.match(html, pos))
    cls = m[1]
    start_idx = m.begin(0)
    depth = 0
    end_idx = nil
    scan_pos = start_idx

    while (dm = div_tag_re.match(html, scan_pos))
      tag = dm[0]
      if tag.start_with?('</')
        depth -= 1
        if depth.zero?
          end_idx = dm.end(0)
          break
        end
      else
        depth += 1
      end
      scan_pos = dm.end(0)
    end

    raise "Unclosed div at offset #{start_idx}" unless end_idx

    tokens << [start_idx, end_idx, cls, html[start_idx...end_idx]]
    pos = end_idx
  end

  div_ranges = tokens.map { |s, e, _, _| [s, e] }
  html.scan(move_p_re) do
    m = Regexp.last_match
    ps = m.begin(0)
    pe = m.end(0)
    next if div_ranges.any? { |ds, de| ds <= ps && ps < de }

    tokens << [ps, pe, 'move_p', m[0]]
  end

  tokens.sort_by(&:first)
end

def normalize_html_block(block_html)
  out = block_html.gsub(/<img\b[^>]*>/) do |tag|
    updated = tag.gsub(/src="\/assets\/images\/([^"]+)"/, "src=\"{{ '/assets/images/\\1' | relative_url }}\" ")
    updated = updated.sub('<img ', '<img loading="lazy" decoding="async" ') unless updated.include?('loading=')
    updated.gsub(/\s+(\/?>)/, ' \1')
  end
  "#{out.strip}\n"
end

def refresh_game_cache(game)
  url = UPSTREAM_URLS.fetch(game)
  puts "Fetching #{url}..."
  html = fetch_upstream_html(url)
  events = load_ordered_events(game)
  tokens = extract_html_tokens(html)

  t_idx = 0
  cache = {}

  events.each do |ev_type, ctype, cnum, lineno, kind, macro_str|
    if ev_type == :hardcoded_div
      tok_cls = tokens[t_idx][2]
      raise "Hardcoded div mismatch at #{ctype}_#{cnum}:#{lineno} (expected #{kind}, got #{tok_cls})" unless tok_cls == kind

      t_idx += 1
      next
    end

    spec = EXPECTED_BLOCKS.fetch(kind) { raise "Unsupported macro #{kind} at #{ctype}_#{cnum}:#{lineno}" }
    collected = []

    spec.each do |exp_cls, count|
      count.times do
        raise "Ran out of HTML blocks at #{ctype}_#{cnum}:#{lineno} (#{macro_str})" if t_idx >= tokens.length

        tok_cls = tokens[t_idx][2]
        tok_html = tokens[t_idx][3]
        unless tok_cls == exp_cls
          raise "Alignment mismatch in #{game} #{ctype}_#{cnum}:#{lineno} #{macro_str}: expected #{exp_cls}, got #{tok_cls}"
        end

        collected << normalize_html_block(tok_html)
        t_idx += 1
      end
    end

    cache[macro_str] = "#{collected.map(&:rstrip).join("\n\n")}\n"
  end

  raise "Unconsumed HTML blocks in #{game}: #{t_idx} != #{tokens.length}" unless t_idx == tokens.length

  out_dir = File.join(UTILS_DIR, 'table_cache')
  FileUtils.mkdir_p(out_dir)
  out_file = File.join(out_dir, "#{game}.json.gz")

  Zlib::GzipWriter.open(out_file, Zlib::BEST_COMPRESSION) do |gz|
    gz.write(JSON.generate(cache))
  end

  puts "[#{game}] Cached #{cache.length} unique macros (#{File.size(out_file)} bytes) -> #{out_file}"
end

if __FILE__ == $PROGRAM_NAME
  games = ARGV.empty? ? %w[reborn rejuv deso] : ARGV
  games.each { |g| refresh_game_cache(g) }
end

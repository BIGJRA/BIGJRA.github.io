require 'json'
require 'cgi'
require_relative 'common'
require_relative 'function_wrapper'

def heading_to_anchor(title)
  id = title.to_s.strip.gsub(/^[^a-zA-Z]+/, '')
  id = id.tr('^a-zA-Z0-9 -', '')
  id = id.tr(' ', '-').downcase
  id.empty? ? 'section' : id
end

def group_label_for(chapter_type)
  case chapter_type
  when 'main' then 'Main Story'
  when 'para' then 'Karma Files (Paragon)'
  when 'rene' then 'Karma Files (Renegade)'
  when 'post' then 'Postgame'
  when 'appendices' then 'Appendices'
  else chapter_type.capitalize
  end
end

def generate_intelligent_slug(title, chapter_type, chapter_num)
  if title.start_with?('.Karma Files')
    return 'karma-files-paragon' if title.include?('Paragon')
    return 'karma-files-renegade' if title.include?('Renegade')
  end

  return 'appendices' if chapter_type == 'appendices'
  return "postgame-episode-#{chapter_num}" if chapter_type == 'post'

  base = if title =~ /^Episode\s+(\d+)/i
           "episode-#{$1}"
         elsif title =~ /^Chapter\s+(\d+)/i
           "chapter-#{$1}"
         elsif title =~ /^Postgame\s+Episode\s+(\d+)/i
           "postgame-episode-#{$1}"
         else
           "#{chapter_type}-#{chapter_num}"
         end

  case chapter_type
  when 'para' then "#{base}-paragon"
  when 'rene' then "#{base}-renegade"
  else base
  end
end

def extract_chapter_headings(content)
  seen_anchors = Hash.new(0)
  first_h1 = nil
  toc_headings = []
  all_anchors = []

  content.each_line do |line|
    next unless line =~ /^(#+)\s+(.+?)\s*$/
    level = Regexp.last_match(1).length
    title = Regexp.last_match(2).strip
    next if title.empty?

    base_anchor = heading_to_anchor(title)
    count = seen_anchors[base_anchor]
    seen_anchors[base_anchor] += 1
    anchor = count.zero? ? base_anchor : "#{base_anchor}-#{count}"

    all_anchors << anchor
    first_h1 ||= title if level == 1
    if level == 2 || level == 3
      toc_headings << { level: level, title: title, anchor: anchor }
    end
  end

  { title: first_h1, toc: toc_headings, all_anchors: all_anchors }
end

def generate_chapter_contents(raw_md, func_wrapper)
  res = []
  raw_md.each_line do |line|
    next if line[0..1] == '//'
    if line.strip.empty? || line[0] != '!'
      res << line
    else
      res << func_wrapper.evaluate_function_from_string(line)
    end
  end
  res.join
end

def generate_hub_contents(game, chapters)
  game_long = LONGNAMES[game]
  game_cap = game_long.capitalize
  updated_at = Time.now.strftime('%d %b %Y @ %H:%M')

  lines = []
  lines << '---'
  lines << 'layout: default'
  lines << "title: #{("Pokemon #{game_cap} Walkthrough").to_json}"
  lines << "permalink: /#{game_long}/"
  lines << "page_type: game_hub"
  lines << "game_key: #{game}"
  lines << "game_name: #{game_cap}"
  lines << "search_index: /assets/data/#{game}-search.json"
  lines << '---'
  lines << ''
  lines << "<p id=\"title-text\">Pokemon #{game_cap} Walkthrough</p>"
  lines << "<h5>Walkthrough last updated #{updated_at} GMT</h5>"
  lines << "<h5>Based on game ver. #{VERSIONS[game]}</h5>"
  lines << ''
  lines << "<div class=\"hub-search-container\" data-search-index=\"{{ '/assets/data/#{game}-search.json' | relative_url }}\">"
  lines << "  <input type=\"search\" class=\"walkthrough-search-input\" placeholder=\"Search #{game_cap} chapters &amp; sections...\" aria-label=\"Search #{game_cap} walkthrough sections\" autocomplete=\"off\" />"
  lines << '  <div class="walkthrough-search-results" hidden></div>'
  lines << '</div>'
  lines << ''
  lines << '<div class="hub-toc">'

  grouped = chapters.group_by { |c| c[:group] }
  grouped.each do |group_name, group_chapters|
    lines << '  <section class="hub-group">'
    lines << "    <h2 class=\"hub-group-title\">#{CGI.escapeHTML(group_name)}</h2>"
    lines << '    <ul class="hub-chapter-list">'

    group_chapters.each do |chapter|
      h2_items = chapter[:toc].select { |h| h[:level] == 2 }
      lines << '      <li class="hub-chapter-item">'
      lines << "        <a class=\"hub-chapter-link\" href=\"{{ '#{chapter[:url]}' | relative_url }}\">#{CGI.escapeHTML(chapter[:title])}</a>"
      unless h2_items.empty?
        lines << '        <details class="hub-subsections">'
        lines << "          <summary>Sections (#{h2_items.length})</summary>"
        lines << '          <ul>'
        h2_items.each do |h|
          lines << "            <li><a href=\"{{ '#{chapter[:url]}' | relative_url }}##{h[:anchor]}\">#{CGI.escapeHTML(h[:title])}</a></li>"
        end
        lines << '          </ul>'
        lines << '        </details>'
      end
      lines << '      </li>'
    end

    lines << '    </ul>'
    lines << '  </section>'
  end

  lines << '</div>'
  lines.join("\n")
end

def build_search_index(game, chapters)
  game_cap = LONGNAMES[game].capitalize
  entries = []

  chapters.each do |chapter|
    entries << {
      t: chapter[:title],
      c: chapter[:title],
      g: chapter[:group],
      u: chapter[:url],
      l: 1
    }
    chapter[:toc].each do |h|
      entries << {
        t: h[:title],
        c: chapter[:title],
        g: chapter[:group],
        u: "#{chapter[:url]}##{h[:anchor]}",
        l: h[:level]
      }
    end
  end

  {
    game: game,
    game_name: game_cap,
    entries: entries
  }
end

def load_allgen_encounters
  path = File.join(UTILS_DIR, 'allgen_encounters.json')
  return {} unless File.exist?(path)

  JSON.parse(File.read(path, encoding: 'UTF-8'))
rescue => e
  warn "Warning: failed to load #{path}: #{e.message}"
  {}
end

def build_allgen_tr(entry, table_html)
  name = CGI.escapeHTML(entry['name'].to_s)
  note = entry['note'] ? " (#{CGI.escapeHTML(entry['note'].to_s)})" : ''
  time_str = entry['time'].to_s
  colspan_m = table_html.match(/<th\s+colspan="(\d+)"/)
  num_cols = colspan_m ? colspan_m[1].to_i : 3

  rate_cells = if num_cols >= 4 && table_html.include?('Encounters: Grass')
                 %w[Morning Day Night].map do |slot|
                   active = time_str == 'Any' || time_str.include?(slot)
                   "<td style=\"text-align: center\">#{active ? 'AllGen' : '--'}</td>"
                 end
               elsif num_cols >= 4
                 rods = table_html.scan(/alt="(oldrod|goodrod|superrod)"/).flatten
                 rods.map do |rod|
                   rod_label = rod.sub('rod', '').capitalize
                   active = time_str == 'Any' || time_str.include?(rod_label) || (entry['note'] && entry['note'].include?(rod_label))
                   "<td style=\"text-align: center\">#{active ? 'AllGen' : '--'}</td>"
                 end
               else
                 rate_text = 'AllGen'
                 rate_text += " (#{CGI.escapeHTML(time_str)})" unless time_str.empty? || time_str == 'Any'
                 ["<td style=\"text-align: center\">#{rate_text}</td>"]
               end

  # Pad/trim rate_cells to match num_cols - 2
  expected_rates = [num_cols - 2, 1].max
  rate_cells = rate_cells.first(expected_rates)
  while rate_cells.length < expected_rates
    rate_cells << '<td style="text-align: center">AllGen</td>'
  end

  <<~HTML.chomp
    <tr class="modded-content">
    <td style="text-align: center"><strong>#{name}</strong>#{note}</td>
    <td style="text-align: center">--</td>
    #{rate_cells.join("\n")}
    </tr>
  HTML
end

def inject_allgen_encounter_rows(content, slug, allgen_by_slug)
  chapter_map = allgen_by_slug[slug]
  return content unless chapter_map && !chapter_map.empty?

  content.gsub(/<table>.*?<\/table>/m) do |table_html|
    title_m = table_html.match(/<strong>([^<]+Encounters:[^<]+)<\/strong>/)
    next table_html unless title_m

    title = CGI.unescapeHTML(title_m[1])
    entries = chapter_map[title]
    next table_html unless entries && !entries.empty?

    rows_html = entries.map { |entry| build_allgen_tr(entry, table_html) }.join("\n")
    table_html.sub(/<\/table>\z/, "#{rows_html}\n</table>")
  end
end

def generate_md_text(game = 'reborn', scripts_dir = nil, preview: false)
  func_wrapper = if preview || scripts_dir.nil? || scripts_dir == '--no-game-data'
                   PreviewFunctionWrapper.new(game)
                 else
                   FunctionWrapper.new(game, scripts_dir)
                 end

  allgen_by_slug = game == 'reborn' ? load_allgen_encounters : {}
  chapters = []
  used_slugs = {}

  %w[main para rene post appendices].each do |chapter_type|
    chapter_num = %w[para rene].include?(chapter_type) ? 15 : 1
    loop do
      raw_md = load_chapter_md(game, chapter_type, chapter_num)
      break unless raw_md

      curr = generate_chapter_contents(raw_md, func_wrapper)
      heading_info = extract_chapter_headings(curr)

      if heading_info[:title]
        slug = generate_intelligent_slug(heading_info[:title], chapter_type, chapter_num)
        raise "Duplicate chapter slug generated: #{slug} for #{game}" if used_slugs[slug]
        used_slugs[slug] = true

        curr = inject_allgen_encounter_rows(curr, slug, allgen_by_slug) if game == 'reborn'

        chapters << {
          title: heading_info[:title],
          slug: slug,
          chapter_type: chapter_type,
          group: group_label_for(chapter_type),
          url: "/#{LONGNAMES[game]}/#{slug}/",
          toc: heading_info[:toc],
          all_anchors: heading_info[:all_anchors],
          content: curr
        }
      end

      chapter_num += 1
      break if chapter_type == 'appendices'
    end
  end

  anchor_to_slug = {}
  chapters.each do |chapter|
    chapter[:all_anchors].each do |anchor|
      anchor_to_slug[anchor] ||= chapter[:slug]
    end
  end

  game_long = LONGNAMES[game]
  chapters.each_with_index do |chapter, idx|
    local_anchors = chapter[:all_anchors]
    chapter[:content] = chapter[:content].gsub(/\[([^\]]+)\]\(#([^)\s]+)\)/) do |match|
      text = Regexp.last_match(1)
      anchor = Regexp.last_match(2)
      if local_anchors.include?(anchor)
        match
      elsif anchor_to_slug[anchor]
        "[#{text}]({{ '/#{game_long}/#{anchor_to_slug[anchor]}/' | relative_url }}##{anchor})"
      else
        match
      end
    end

    chapter[:prev_chapter] = idx > 0 ? { title: chapters[idx - 1][:title], url: chapters[idx - 1][:url] } : nil
    chapter[:next_chapter] = idx < chapters.length - 1 ? { title: chapters[idx + 1][:title], url: chapters[idx + 1][:url] } : nil
  end

  {
    hub: generate_hub_contents(game, chapters),
    chapters: chapters,
    search_index: build_search_index(game, chapters)
  }
end

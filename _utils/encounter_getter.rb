require_relative 'common'
require 'set'

class EncounterGetter
  attr_accessor :game, :enc_hash, :map_names

  def initialize(game, scripts_dir, enc_hash = nil, map_names = nil, enc_map_wrapper = nil, mon_hash = nil)
    @game = game
    @encHash = enc_hash ||= load_enc_hash(game, scripts_dir)
    @moveHash = load_move_hash(game, scripts_dir)
    @mapHash = map_names ||= load_maps_hash(game, scripts_dir)
    @raidDenHash = load_raid_den_hash(game, scripts_dir)
    @encMapWrapper = enc_map_wrapper ||= EncounterMapWrapper.new(game, scripts_dir)
    @pokemonHash = mon_hash ||= load_pokemon_hash(game, scripts_dir)
    @xtpoolHash = load_xt_pool_data(game, scripts_dir)
    @encStore = Set[]
  end

  def get_encounter_md(map_id, include_list = nil, rods = nil, custom_map_name = nil)
    include_list ||= []
    rods ||= %w[Old Good Super]

    data = @encHash[map_id]

    # Annoyingly, sometimes there is Land and there is LandNight. Need to transfer it.
    data[:LandMorning] = data[:Land] if (data[:Land] && !data[:LandMorning])
    data[:LandDay] = data[:Land] if (data[:Land] && !data[:LandDay])
    data[:LandNight] = data[:Land] if (data[:Land] && !data[:LandNight])
    
    map_name = @mapHash[map_id]

    enc_groups = {
      "Grass": %i[LandMorning LandDay LandNight],
      "Cave": [:Cave],
      "Surfing": [:Water],
      "Headbutt": [:Headbutt],
      "Rock Smash": [:RockSmash],
      "Fishing": %i[OldRod GoodRod SuperRod],
      "Lava": [:Lava],

    }

    # Creates nokogiri HTML
    doc = Nokogiri::HTML::Document.new
    div = doc.create_element('div', class: 'encounter_section')
    doc.add_child(div)

    found_group = false

    enc_groups.each do |group, types|
      next unless types.any? { |type| data.key?(type) }
      next if !include_list.empty? && !include_list.include?(group.to_s)

      if group == :Fishing
        new_types = Array(rods).map { |rod| "#{rod}Rod".to_sym if %w[Old Good Super].include?(rod) }.compact
        types = new_types unless new_types.empty?
      end

      found_group = true

      # I group Land M/D/N together, and also fishing rods. This num_cols thus keeps the number of columns
      # in the ultimate table together.
      num_cols = types.length + 2

      # Creates a hash where mons will note every possible level, and rates per encounter type
      mons = Hash.new { |hash, key| hash[key] = { 'levels' => Set.new }.merge(types.map { |type| [type, 0] }.to_h) }

      table = doc.create_element('table')
      div.add_child(table)

      types.each do |type|
        next unless data[type]
        # Sometimes the odds don't sum to 100%
        total_odds = 0
        data[type].each do |mon, arr|
          arr.each do |chance, min_value, max_value|
            total_odds += chance
          end
        end

        data[type].each do |mon, arr|
          arr.each do |chance, min_value, max_value|
            odds = ((chance * 100).to_f / total_odds).round(2)
            # If it comes out to an integer, convert it to an integer for cleaner output
            if odds.to_s.end_with?('.0') 
              odds = odds.to_i 
            end

            mons[mon][type] += odds
            (min_value..max_value).each { |num| mons[mon]['levels'].add(num) }
          end
        end
      end

      mons.dup.each do |pokemon, _data|
        mons[pokemon]['levels'] = set_to_range_string(mons[pokemon]['levels'])
      end

      # Creates the header for the table
      thead = doc.create_element('thead')

      # Adds first row of header: encounter type
      thead_row = doc.create_element('tr')

      th = doc.create_element('th', colspan: num_cols)
      bold = doc.create_element('strong')
      bold.content = "#{custom_map_name || map_name} Encounters: #{group}"
      th.add_child(bold)
      th['class'] = 'table-header'
      th['style'] = 'text-align: center;'

      thead_row.add_child(th)
      thead.add_child(thead_row)

      # Adds second row of header: column names
      thead_row = doc.create_element('tr')

      th_pokemon = doc.create_element('th', colspan: 1, class: 'table-header',
                                            style: 'text-align: center;vertical-align : middle')
      th_pokemon.content = 'Pokemon'

      th_levels = doc.create_element('th', colspan: 1, class: 'table-header',
                                           style: 'text-align: center;vertical-align : middle')
      th_levels.content = 'Level'

      th_rate = doc.create_element('th', colspan: num_cols - 2, class: 'table-header', style: 'text-align: center;')
      th_rate.content = 'Rate'

      if num_cols > 3 || group == :Fishing # need to use two rows in one if Morning/Day/Nite
        th_pokemon['rowspan'] = 2
        th_levels['rowspan'] = 2
        th_rate['colspan'] = num_cols - 2
      end

      thead_row.add_child(th_pokemon)
      thead_row.add_child(th_levels)
      thead_row.add_child(th_rate)
      thead.add_child(thead_row)

      # Adds third row of header: if necessary
      if num_cols > 3 || group == :Fishing
        thead_row_extended = doc.create_element('tr')

        types.each do |type|
          th = doc.create_element('th', class: 'table_header', style: 'text-align: center')
          image = doc.create_element('img', class: 'encounter_image', alt: TYPE_IMGS[type])
          image['src'] = "/assets/images/#{TYPE_IMGS[type]}.png"
          th.add_child(image)
          thead_row_extended.add_child(th)
        end

        thead.add_child(thead_row_extended)
      end

      table.add_child(thead)

      mons.sort_by { |mon, _data| @pokemonHash.keys.find_index(mon.is_a?(Array) ? mon[0] : mon) }.each do |mon, mon_data|
        
        # Create a table row element
        tr = doc.create_element('tr')

        # Add Pokemon's name to the first column
        td_name = doc.create_element('td', style: 'text-align: center')

        # Newer scripts use [:mon, some kind of form object]. Find the base form first.
        form_representation = nil
        if mon.is_a?(Array)
          mon, form_representation = mon
        end
        
        base_form = @pokemonHash[mon].keys.find_all { |key| key.is_a?(String) }[0]
        pokemon_name_formatted = @pokemonHash[mon][base_form][:name]

        if !(form_representation.nil?)
          if form_representation.is_a?(Integer)
            form_key = @pokemonHash[mon].keys.find_all { |key| key.is_a?(String) }[form_representation]
            pokemon_name_formatted += " (#{form_key})".sub(' Form', '')
          elsif form_representation.is_a?(Range)
            form_keys = form_representation.map do |form|
              @pokemonHash[mon].keys.find_all { |key| key.is_a?(String) }[form]
            end

            # Tauros override to just be any of the 3 forms
            if mon == :TAUROS && form_keys.length == 3
              pokemon_name_formatted += " (Paldean)"
            end

            # I have to be picky and choosy here. Unown for example shouldn't count but Basculin should.
            skip_list = [:TAUROS, :UNOWN, :PUMPKABOO, :MINIOR, :TATSUGIRI, :SQUAWKABILLY]
            if !(skip_list.include?(mon))
              form_keys.map! { |form_key| form_key.sub(' Form', '') }
              form_keys.map! { |form_key| form_key.sub('-Striped', '') } # basculin cleanup
              pokemon_name_formatted += " (#{form_keys.join('/')})"
            end
          end
        end

        # If there is no form present then we fall back to the old method
        if form_representation.nil? && @encMapWrapper.get_enc_maps(mon) and @encMapWrapper.get_enc_maps(mon)[map_id]
          form = @encMapWrapper.get_enc_maps(mon)[map_id]
          form_key = @pokemonHash[mon].keys.find_all { |key| key.is_a?(String) }[form]
          
          pokemon_name_formatted += " (#{form_key})".sub(' Form', '')
        end

        # Bold if not detected in hash so far
        if @encStore.include?(pokemon_name_formatted)
          td_name.content = pokemon_name_formatted
        else
          bold = doc.create_element('strong')
          bold.content = pokemon_name_formatted
          td_name.add_child(bold)
          @encStore.add(pokemon_name_formatted)
        end
        tr.add_child(td_name)

        # Add levels to the second column
        td_levels = doc.create_element('td', style: 'text-align: center')
        td_levels.content = mon_data['levels']
        tr.add_child(td_levels)

        # Add encounter types to additional columns
        types.each do |encounter_type|
          # [:LandMorning, :LandDay, :LandNight].each do |encounter_type|
          td_encounter_type = doc.create_element('td', style: 'text-align: center')
          td_encounter_type.content = if mon_data[encounter_type] == 0
                                        '--'
                                      else
                                        mon_data[encounter_type].round(2).to_s + '%'
                                      end
          tr.add_child(td_encounter_type)
        end

        table.add_child(tr)
      end
    end

    throw "No encounter tables found for #{map_id}, #{include_list}" unless found_group

    html_output = doc.to_html
    html_output.split("\n")[1..].join("\n")
  end

  def generate_xt_pool_markdown(tier)
    tower_data = @xtpoolHash

    doc = Nokogiri::HTML::Document.new
    div = doc.create_element('div', class: 'tower-table')
    doc.add_child(div)

    table = doc.create_element('table', id: 'tower-table')
    div.add_child(table)

    # Create the header for the table
    thead = doc.create_element('thead')
    table.add_child(thead)

    header_row = doc.create_element('tr', class: 'header')
    thead.add_child(header_row)

    table_header = doc.create_element('th', colspan: 4)
    table_header.add_child(doc.create_element('strong', "Xenpurgis Pool (#{tier.capitalize})"))
    table_header['class'] = 'table-header'
    table_header['style'] = 'text-align: center;'
    header_row.add_child(table_header)

    tbody = doc.create_element('tbody')
    table.add_child(tbody)

    count = 0
    content_row = nil
    tower_data[tier].each do |pokemon, array|
      if count == 0
        content_row = doc.create_element('tr')
        tbody.add_child(content_row)
      end

      forms = Set.new()
      array.each do |hash|
        forms.add(hash[:form] || 0)
      end
      if forms == Set.new([0])
        forms_string = ''
      else
        forms_string = ' (' + forms.map {|n| @pokemonHash[pokemon].keys[n].to_s}.join(', ') + ')'
      end
      base_form = @pokemonHash[pokemon].keys.find_all { |key| key.is_a?(String) }[0]
      pokemon_name_formatted = @pokemonHash[pokemon][base_form][:name] + forms_string

      td_mon = doc.create_element('td', style: 'text-align: center')

      # Bold if not detected in hash so far
      if @encStore.include?(pokemon_name_formatted)
        td_mon.content = pokemon_name_formatted
      else
        bold = doc.create_element('strong')
        bold.content = pokemon_name_formatted
        td_mon.add_child(bold)
        @encStore.add(pokemon_name_formatted)
      end
      content_row.add_child(td_mon)
      count = (count + 1) % 4
    end

    html_output = doc.to_html
    html_output.split("\n")[1..].join("\n")
  end

  def generate_raid_den_markdown(den_num, num_badges)
    res = []

    [:common, :rare].each do |rarity|

      # Create a Nokogiri document
      doc = Nokogiri::HTML::Document.new
      div = doc.create_element('div', class: 'den_table')
      doc.add_child(div)
    
      table = doc.create_element('table')
      div.add_child(table)
    
      # Create the header for the table
      thead = doc.create_element('thead')
      table.add_child(thead)
    
      table_header = doc.create_element('th', colspan: 4)
      thead.add_child(table_header)

      # Header Row 2: Actual table headers
      thead_row = doc.create_element('tr')

      # Add table headers for Pokemon, Shadow Moves, Stat Details, and %
      ['Pokemon', 'Shadow Moves', 'Stat Details', 'Rate'].each do |col|
        th = doc.create_element('th', col)
        th['style'] = 'text-align: center; vertical-align: middle;'
        thead_row.add_child(th)
      end

      thead.add_child(thead_row)  # Add the header row to thead
    
      bold = doc.create_element('strong')
      bold.content = "Encounters: Den \##{den_num} (#{num_badges} Badges): #{rarity.to_s.capitalize}"
      table_header.add_child(bold)
      table_header['class'] = 'table-header'
      table_header['style'] = 'text-align: center;'
    
      # Create the body of the table
      tbody = doc.create_element('tbody')
      table.add_child(tbody)
    
      # Add encounters for common and rare
      @raidDenHash["Den#{den_num}"][rarity][num_badges].each do |mon, atts|
        content_row = doc.create_element('tr')
        tbody.add_child(content_row)

        # Use actual_pokemon key for pokemonHash lookup (handles form variants like GALARSTUNFISK -> STUNFISK)
        pokemon_lookup_key = atts[:actual_pokemon] || mon
        base_form = @pokemonHash[pokemon_lookup_key].keys.find_all { |key| key.is_a?(String) }[0]
        pokemon_name_formatted = @pokemonHash[pokemon_lookup_key][base_form][:name]

        if atts[:Form] != 0
          form_key = @pokemonHash[pokemon_lookup_key].keys.find_all { |key| key.is_a?(String) }[atts[:Form]]
          pokemon_name_formatted += " (#{form_key})".sub(' Form', '')
        end
        pokemon_name_formatted = "Shadow #{pokemon_name_formatted}"

        # Column 1: Pokémon Name & Details
        td_pokemon = doc.create_element('td')        
        if @encStore.include?(pokemon_name_formatted)
          td_pokemon.content = pokemon_name_formatted
        else
          bold = doc.create_element('strong')
          bold.content = pokemon_name_formatted
          td_pokemon.add_child(bold)
          @encStore.add(pokemon_name_formatted)
        end

        mon_details_parts = [", Lv. #{atts[:level]}"]
        if atts[:Ability] 
          mon_details_parts.push("Ability: #{atts[:Ability]}")
        end
        if atts[:ShinyChance] > 0 
          mon_details_parts.push("Shiny Chance Increase: #{atts[:ShinyChance] * 100}%")
        end
        td_pokemon.add_child(mon_details_parts.reject { |s| s.empty? }.join("\n"))
        content_row.add_child(td_pokemon)

        # Column 2: Movesets
        moves_edited = []
        atts[:Moves].each do |move|
          next if move == nil
          name = @moveHash[move][:name]
          moves_edited.push(name)
        end
        final = "- " + moves_edited.join("\n- ")
        if atts[:Moves] == []
          final = "N/A"
        end
        content_row.add_child(doc.create_element('td', final))

        # Column 3: Stat Attributes (e.g., Form, ShinyChance)
        td_attributes = doc.create_element('td')
        stat_details_parts = []
        if atts[:IVs] 
          stat_details_parts.push(get_iv_str(atts[:IVs]))
        end
        if atts[:EVs]
          stat_details_parts.push(get_ev_str(atts[:EVs]))
        end
        td_attributes.add_child(stat_details_parts.reject { |s| s.empty? }.join("\n"))
        content_row.add_child(td_attributes)
        
        # Column 4: Odds
        td_odds = doc.create_element('td')
        td_odds.add_child(sprintf('%.2f', atts[:odds]) + "%")
        content_row.add_child(td_odds)
      end
    
      # Convert to HTML and format
      html_output = doc.to_html
      res.push(html_output.split("\n")[1..].join("\n"))
    end
    res = res.join("\n\n")
    res.gsub(/<td>\s*\n\s*<strong>/, '<td><strong>')
  end
end

def main
  e = EncounterGetter.new('reborn')
  # puts e.get_encounter_md(29, ["Grass"])
  # puts e.get_encounter_md(29, ["Headbutt"])
  # puts e.get_encounter_md(29)
  puts e.get_encounter_md(170, ['Cave'])
  puts e.get_encounter_md(229, ['Headbutt'])
end

main if __FILE__ == $PROGRAM_NAME

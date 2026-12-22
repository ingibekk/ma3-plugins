-- ============================================================================
-- Helper: Parse range strings like "1-10", "1 thru 10", or single numbers "5"
-- ============================================================================
local function parse_range(input_str)
    if not input_str or input_str == "" then return nil, nil end
    local s = input_str:lower():gsub("thru", "-")
    
    local start_num, end_num = s:match("^%s*(%d+)%s*%-%s*(%d+)%s*$")
    if start_num and end_num then
        return tonumber(start_num), tonumber(end_num)
    end
    
    local single_num = s:match("^%s*(%d+)%s*$")
    if single_num then
        local n = tonumber(single_num)
        return n, n
    end
    
    return nil, nil
end

-- ============================================================================
-- Helper: Locate a Symbol in the Symbols media pool by name (case-insensitive)
-- Also matches without ".png" or "_png" suffix variations if needed
-- ============================================================================
local function find_symbol_index(symbol_name)
    if not symbol_name or symbol_name == "" then return nil end
    local target = symbol_name:lower()
    local target_alt = target:gsub("%.png$", "_png")
    local target_dot = target:gsub("_png$", ".png")

    -- In grandMA3, MediaPools.Symbols corresponds to Image 2.x
    local media_pools = ShowData().MediaPools
    local symbols_pool = media_pools and media_pools.Symbols
    if not symbols_pool then return nil end

    for idx, sym in ipairs(symbols_pool:Children()) do
        if sym and sym.name then
            local s_name = sym.name:lower()
            if s_name == target or s_name == target_alt or s_name == target_dot then
                return sym.no or idx
            end
        end
    end
    return nil
end

-- ============================================================================
-- Helper: Store, set RGB background, tint/assign/clear Symbol, and label
-- img_rgb is an optional {r, g, b} table (0-255); defaults to White {255,255,255}
-- img_mode defaults to "Bar" (e.g., "Bar", "Crop", "Stretch")
-- ============================================================================
local function apply_appearance(app_idx, r_255, g_255, b_255, alpha_255, label_text, symbol_name, symbol_no, img_rgb, img_mode)
    r_255 = math.max(0, math.min(255, math.floor(r_255 + 0.5)))
    g_255 = math.max(0, math.min(255, math.floor(g_255 + 0.5)))
    b_255 = math.max(0, math.min(255, math.floor(b_255 + 0.5)))
    alpha_255 = math.max(0, math.min(255, math.floor(alpha_255 + 0.5)))

    local img_r = img_rgb and math.max(0, math.min(255, math.floor(img_rgb[1] + 0.5))) or 255
    local img_g = img_rgb and math.max(0, math.min(255, math.floor(img_rgb[2] + 0.5))) or 255
    local img_b = img_rgb and math.max(0, math.min(255, math.floor(img_rgb[3] + 0.5))) or 255
    local mode = (img_mode and img_mode ~= "") and img_mode or "Bar"

    if not ShowData().Appearances[app_idx] then
        Cmd(string.format('Store Appearance %d /NoConfirmation', app_idx))
    end

    -- Set background RGB color and foreground image tint (ImageR/G/B) + full ImageAlpha
    Cmd(string.format(
        'Set Appearance %d Property "BackR" "%d" "BackG" "%d" "BackB" "%d" "BackAlpha" "%d" ' ..
        '"ImageR" "%d" "ImageG" "%d" "ImageB" "%d" "ImageAlpha" "255"',
        app_idx, r_255, g_255, b_255, alpha_255, img_r, img_g, img_b
    ))

    -- Overlay symbol with requested ImageMode, or clear on Inactive
    if symbol_no then
        Cmd(string.format('Assign Image 2.%d At Appearance %d', symbol_no, app_idx))
        Cmd(string.format('Set Appearance %d Property "ImageMode" "%s"', app_idx, mode))
    elseif symbol_name and symbol_name ~= "" then
        local safe_sym = symbol_name:gsub('"', '\\"')
        Cmd(string.format('Assign Image 2."%s" At Appearance %d', safe_sym, app_idx))
        Cmd(string.format('Set Appearance %d Property "ImageMode" "%s"', app_idx, mode))
    else
        Cmd(string.format('Set Appearance %d Property "Appearance" ""', app_idx))
    end

    if label_text and label_text ~= "" then
        local safe_name = label_text:gsub('"', '\\"')
        Cmd(string.format('Label Appearance %d "%s"', app_idx, safe_name))
    end
end

-- ============================================================================
-- Core Function: Extract RGB (0-100) from a Color Preset object
-- ============================================================================
local function get_rgb_from_preset(preset)
    local function calculate_emitters_rgb(emitters)
        local total_r, total_g, total_b = 0, 0, 0
        local total_intensity = 0
        for _, emitter in ipairs(emitters) do
            local emitter_r = emitter.color[1]
            local emitter_g = emitter.color[2]
            local emitter_b = emitter.color[3]
            local emitter_intensity = emitter.intensity
            total_r = total_r + emitter_r * emitter_intensity
            total_g = total_g + emitter_g * emitter_intensity
            total_b = total_b + emitter_b * emitter_intensity
            total_intensity = total_intensity + emitter_intensity
        end
        if total_intensity == 0 then
            return {0, 0, 0}
        end
        local r = total_r / total_intensity
        local g = total_g / total_intensity
        local b = total_b / total_intensity
        local max_val = math.max(r, g, b)
        if max_val == 0 then
            return {0, 0, 0}
        end
        local brightness = 100
        local factor = brightness / max_val
        return {r * factor, g * factor, b * factor}
    end

    local function get_rgb_after_filters(main_source_color, filters)
        local r, g, b = main_source_color[1], main_source_color[2], main_source_color[3]
        for _, filter in ipairs(filters) do
            local filter_r = filter.color[1]
            local filter_g = filter.color[2]
            local filter_b = filter.color[3]
            local filter_intensity = filter.intensity
            local blend_r = (100 - filter_intensity) / 100 * 100 + filter_intensity / 100 * filter_r
            local blend_g = (100 - filter_intensity) / 100 * 100 + filter_intensity / 100 * filter_g
            local blend_b = (100 - filter_intensity) / 100 * 100 + filter_intensity / 100 * filter_b
            r = r * (blend_r / 100)
            g = g * (blend_g / 100)
            b = b * (blend_b / 100)
        end
        local max_val = math.max(r, g, b)
        if max_val == 0 then
            return {0, 0, 0}
        end
        local brightness = 100
        local factor = brightness / max_val
        return {r * factor, g * factor, b * factor}
    end

    local function get_color_modifiers(preset_obj)
        local color_modifiers = {}
        local dimmer_emitter
        local is_subtractive
        
        local preset_data = GetPresetData(preset_obj)
        if not preset_data or not preset_data.by_fixtures then
            return nil
        end
        
        local preset_data_by_fixtures = preset_data.by_fixtures
        local fixture_with_max_values
        local max_rgb_values_amount = 0
        
        for fid, values in pairs(preset_data_by_fixtures) do
            local rgb_values_count = 0
            for attribute in pairs(values) do
                if attribute:find('ColorRGB_') then
                    rgb_values_count = rgb_values_count + 1
                end
            end
            if rgb_values_count > max_rgb_values_amount then
                max_rgb_values_amount = rgb_values_count
                fixture_with_max_values = fid
            end
        end
        
        if not fixture_with_max_values then
            return nil
        end

        for _, color_value in pairs(preset_data_by_fixtures[fixture_with_max_values]) do
            local color_modifier_data = {}
            local ui_channel = GetUIChannel(color_value.ui_channel_index)
            local attribute = GetAttributeByUIChannel(color_value.ui_channel_index)
            if ui_channel and attribute and attribute.special == 'ColorRGB' then
                local emitter_object = ui_channel.logical_channel[1].emitter
                local color_modifier_object
                if emitter_object then
                    color_modifier_object = emitter_object
                    color_modifier_data.intensity = color_value[1].absolute
                else
                    color_modifier_object = attribute
                    color_modifier_data.intensity = color_value[1].absolute
                end
                local color_str = color_modifier_object:Get('color', Enums.Roles.Display)
                if color_str then
                    local r, g, b = color_str:match('^(.*),(.*),(.*),.*')
                    if r and g and b then
                        color_modifier_data.color = {tonumber(r) * 100, tonumber(g) * 100, tonumber(b) * 100}
                        table.insert(color_modifiers, color_modifier_data)
                    end
                end
            end
        end
        
        if is_subtractive then
            return {is_subtractive, dimmer_emitter, color_modifiers}
        else
            return {is_subtractive, color_modifiers}
        end
    end

    local result = get_color_modifiers(preset)
    if not result then
        return nil
    end

    local is_subtractive = result[1]
    if is_subtractive then
        return get_rgb_after_filters(result[2], result[3])
    else
        return calculate_emitters_rgb(result[2])
    end
end

-- ============================================================================
-- Dedicated Function: Generate All Appearances with "arrow_down_png" in Black
-- Uses ImageMode = "Crop"
-- ============================================================================
local function generate_all_appearances(color_pool, p_start, p_end, all_start, copy_names, all_symbol_name)
    all_symbol_name = (all_symbol_name and all_symbol_name ~= "") and all_symbol_name or "arrow_down_png"
    local all_symbol_no = find_symbol_index(all_symbol_name)

    if not all_symbol_no then
        Printf(
            "Note: Symbol '%s' was not found via Lua tree scan; falling back to CLI assignment Image 2.\"%s\".",
            all_symbol_name, all_symbol_name
        )
    end

    local p_step = (p_end >= p_start) and 1 or -1
    local count = math.abs(p_end - p_start) + 1
    local created = 0
    local black_tint = {0, 0, 0}

    for i = 0, count - 1 do
        local p_idx = p_start + (i * p_step)
        local app_idx = all_start + i
        local preset = color_pool[p_idx]

        if preset then
            local ok, rgb = pcall(get_rgb_from_preset, preset)
            if ok and rgb then
                local r_255 = (rgb[1] / 100) * 255
                local g_255 = (rgb[2] / 100) * 255
                local b_255 = (rgb[3] / 100) * 255

                local base_name = (preset.name and preset.name ~= "") and preset.name or ("Color " .. p_idx)
                local all_label = copy_names and (base_name .. " All") or nil

                apply_appearance(
                    app_idx,
                    r_255, g_255, b_255, 255,
                    all_label,
                    all_symbol_name,
                    all_symbol_no,
                    black_tint,
                    "Crop"
                )

                Printf(
                    "Preset 4.%d (%s) -> All App %d [+%s, Black, Crop]",
                    p_idx, base_name, app_idx, all_symbol_name
                )
                created = created + 1
            end
        end
    end

    return created
end

-- ============================================================================
-- Main Entry Point
-- ============================================================================
local function main()
    local popup = MessageBox({
        title = "Color Picker Appearances (Active, Inactive & All)",
        message = "Creates Active ('<Name> Active'), Inactive ('<Name>'), and All ('<Name> All') appearances.\n" ..
                  "Leave All Start blank to skip generating the All row.",
        inputs = {
            { name = "Color Presets (Pool 4)",           value = "1-15",           whitefilter = "0123456789- thruTHRU" },
            { name = "Active Start Appearance",          value = "5006",           whitefilter = "0123456789" },
            { name = "Inactive Start (Mode 1 only)",     value = "5024",           whitefilter = "0123456789" },
            { name = "All Start (Blank=Skip)",           value = "5042",           whitefilter = "0123456789" },
            { name = "Active Symbol Name",               value = "color_on" },
            { name = "All Symbol Name",                  value = "arrow_down_png" },
            { name = "Layout Mode (1=Blocks, 2=Pairs)",  value = "1",              whitefilter = "12" },
            { name = "Inactive Brightness % (0-100)",    value = "100",            whitefilter = "0123456789" },
            { name = "Label Appearances? (1=Yes, 0=No)", value = "1",              whitefilter = "01" }
        },
        commands = {
            { value = 1, name = "Generate" },
            { value = 0, name = "Cancel" }
        }
    })

    if not popup or popup.result ~= 1 then
        Printf("Plugin cancelled.")
        return
    end

    local p_start, p_end = parse_range(popup.inputs["Color Presets (Pool 4)"])
    local act_start = tonumber(popup.inputs["Active Start Appearance"])
    local inact_start = tonumber(popup.inputs["Inactive Start (Mode 1 only)"])
    local all_start_str = popup.inputs["All Start (Blank=Skip)"]
    local all_start = (all_start_str and all_start_str ~= "") and tonumber(all_start_str) or nil
    local symbol_name = popup.inputs["Active Symbol Name"] or "color_on"
    local all_symbol_name = popup.inputs["All Symbol Name"] or "arrow_down_png"
    local layout_mode = tonumber(popup.inputs["Layout Mode (1=Blocks, 2=Pairs)"]) or 1
    local dim_pct = tonumber(popup.inputs["Inactive Brightness % (0-100)"]) or 100
    local copy_names = (popup.inputs["Label Appearances? (1=Yes, 0=No)"] == "1")

    if not p_start or not act_start then
        ErrPrintf("Invalid input! Check your Preset range and Active Start Appearance number.")
        return
    end

    dim_pct = math.max(0, math.min(100, dim_pct))
    local dim_factor = dim_pct / 100

    local p_step = (p_end >= p_start) and 1 or -1
    local count = math.abs(p_end - p_start) + 1

    -- Check block range overlaps so none of the generated ranges overwrite each other
    if layout_mode == 1 then
        if not inact_start then
            inact_start = act_start + count
        elseif math.abs(inact_start - act_start) < count then
            ErrPrintf(
                "Overlap Warning: Active (%d..%d) overlaps Inactive Start %d!",
                act_start, act_start + count - 1, inact_start
            )
            return
        end

        if all_start then
            local act_overlaps = (all_start <= act_start + count - 1) and (act_start <= all_start + count - 1)
            local inact_overlaps = (all_start <= inact_start + count - 1) and (inact_start <= all_start + count - 1)
            if act_overlaps or inact_overlaps then
                ErrPrintf(
                    "Overlap Warning: All block (%d..%d) overlaps Active or Inactive appearances!",
                    all_start, all_start + count - 1
                )
                return
            end
        end
    elseif layout_mode == 2 and all_start then
        local pairs_end = act_start + (count * 2) - 1
        if (all_start <= pairs_end) and (act_start <= all_start + count - 1) then
            ErrPrintf(
                "Overlap Warning: All block (%d..%d) overlaps Alternating Pairs (%d..%d)!",
                all_start, all_start + count - 1, act_start, pairs_end
            )
            return
        end
    end

    local symbol_no = find_symbol_index(symbol_name)
    if symbol_name ~= "" and not symbol_no then
        Printf(
            "Note: Symbol '%s' was not found via Lua tree scan; falling back to CLI assignment Image 2.\"%s\".",
            symbol_name, symbol_name
        )
    end

    local color_pool = DataPool().PresetPools[4]
    if not color_pool then
        ErrPrintf("Could not find Color Preset Pool (Pool 4) in current DataPool.")
        return
    end

    local updated_pairs = 0
    local white_tint = {255, 255, 255}

    for i = 0, count - 1 do
        local p_idx = p_start + (i * p_step)
        local act_idx, inact_idx

        if layout_mode == 2 then
            act_idx   = act_start + (i * 2)
            inact_idx = act_idx + 1
        else
            act_idx   = act_start + i
            inact_idx = inact_start + i
        end

        local preset = color_pool[p_idx]
        if preset then
            local ok, rgb = pcall(get_rgb_from_preset, preset)
            if ok and rgb then
                local r_act = (rgb[1] / 100) * 255
                local g_act = (rgb[2] / 100) * 255
                local b_act = (rgb[3] / 100) * 255

                local r_inact = r_act * dim_factor
                local g_inact = g_act * dim_factor
                local b_inact = b_act * dim_factor

                local base_name = (preset.name and preset.name ~= "") and preset.name or ("Color " .. p_idx)
                -- Active gets "<Preset Name> Active", Inactive gets "<Preset Name>" only
                local act_label   = copy_names and (base_name .. " Active") or nil
                local inact_label = copy_names and base_name                or nil

                apply_appearance(act_idx,   r_act,   g_act,   b_act,   255, act_label,   symbol_name, symbol_no, white_tint, "Bar")
                apply_appearance(inact_idx, r_inact, g_inact, b_inact, 255, inact_label, nil,         nil,       white_tint, nil)

                Printf(
                    "Preset 4.%d (%s) -> Active App %d ('%s') | Inactive App %d ('%s')",
                    p_idx, base_name,
                    act_idx, act_label or "",
                    inact_idx, inact_label or ""
                )
                updated_pairs = updated_pairs + 1
            else
                Printf("Skipped Preset 4.%d: No ColorRGB data found.", p_idx)
            end
        else
            Printf("Skipped Preset 4.%d: Empty slot.", p_idx)
        end
    end

    -- Generate the All block if a start number was entered
    local all_created = 0
    if all_start then
        all_created = generate_all_appearances(
            color_pool, p_start, p_end, all_start, copy_names, all_symbol_name
        )
    end

    Printf(
        "Finished! Created %d Active/Inactive pair(s) and %d All Appearance(s).",
        updated_pairs, all_created
    )
end

return main

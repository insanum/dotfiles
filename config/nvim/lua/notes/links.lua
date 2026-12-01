-- Broken link checker for wiki-style markdown links

local config = require('notes.config')
local pick   = require('mini.pick')
local utils  = require('notes.utils')

-- Helper function to build file cache for link checking
local function build_file_cache()
    local cache = {}
    local files = vim.fn.systemlist(
        string.format('find %s -type f', vim.fn.shellescape(config.notes_dir))
    )

    for _, fpath in ipairs(files) do
        local relpath = fpath:gsub('^' .. vim.pesc(config.notes_dir) .. '/', '')
        local basename = vim.fn.fnamemodify(fpath, ':t')

        -- store by basename and relpath (lowercase for case-insensitive)
        cache[basename:lower()] = true
        cache[relpath:lower()] = true

        -- for .md files, also store without extension
        if relpath:match('%.md$') then
            cache[relpath:gsub('%.md$', ''):lower()] = true
            cache[basename:gsub('%.md$', ''):lower()] = true
        end
    end

    return cache
end

-- Helper function to extract clean link target from [[...]]
local function extract_link_target(link)
    -- strip alias: [[file|alias]] -> file
    local target = link:match('^([^|]+)') or link
    -- strip heading: [[file#heading]] -> file
    target = target:match('^([^#]+)') or target
    -- trim whitespace
    return target:gsub('^%s*(.-)%s*$', '%1')
end

-- Strip inline code spans from a line. A wikilink inside backticks is code,
-- not a link -- Obsidian and markdown_oxide both ignore them, and notes that
-- document link syntax would otherwise report as broken.
local function strip_inline_code(s)
    s = s:gsub('``[^`]*``', '')
    s = s:gsub('`[^`]*`', '')
    return s
end

-- Find all broken links in notes
local function find()
    pick.builtin.cli(
        {
            command = {
                'rg', '--no-heading', '--line-number', '--color=never',
                '\\[\\[[^]]+\\]\\]', '--glob', '*.md'
            },
            postprocess = function(lines)
                local broken_links = {}
                local file_cache = build_file_cache()
                local codeblock_cache = {}

                for _, line in ipairs(lines) do
                    local filepath, line_num, content =
                        line:match('^([^:]+):(%d+):(.*)$')

                    if not filepath then goto continue_line end

                    line_num = tonumber(line_num)

                    -- skip code blocks
                    if not codeblock_cache[filepath] then
                        codeblock_cache[filepath] =
                            utils.utils_get_codeblock_ranges(filepath)
                    end
                    if utils.utils_is_in_codeblock(line_num,
                                       codeblock_cache[filepath]) then
                        goto continue_line
                    end

                    -- check each link on the line, ignoring inline code
                    local scan = strip_inline_code(content)

                    for link in scan:gmatch('%[%[([^%]]+)%]%]') do
                        local target = extract_link_target(link)

                        if target ~= '' and not file_cache[target:lower()] then
                            table.insert(broken_links, {
                                path = filepath,
                                lnum = line_num,
                                link = link,
                            })
                        end
                    end

                    ::continue_line::
                end

                return broken_links
            end
        },
        {
            source = {
                cwd = config.notes_dir,
                name = 'Broken Links',
                show = function(buf_id, items, query)
                    local display_items = {}
                    for _, item in ipairs(items) do
                        table.insert(display_items,
                                     string.format('%s:%s | [[%s]]',
                                                   item.path,
                                                   item.lnum,
                                                   item.link))
                    end
                    return pick.default_show(buf_id, display_items, query,
                                             { show_icons = true })
                end,
            },
        }
    )
end

-- Follow a CAS wikilink under the cursor. The CAS mirrors live in the hidden
-- .cas/ directory so markdown_oxide never indexes them (one tree costs it
-- +2.4s startup and +230MB), which means 'gd' cannot follow these links.
-- Page names are <tree>-<node>, e.g. thor3_8p6-chip_core_roce_TAU, and the
-- page lives at .cas/<tree>/<page>.md
local function cas_open()
    local line = vim.api.nvim_get_current_line()
    local col = vim.api.nvim_win_get_cursor(0)[2] + 1
    local link
    local init = 1
    while true do
        local s, e, inner = line:find('%[%[([^%]]+)%]%]', init)
        if not s then break end
        if col >= s and col <= e then link = inner; break end
        init = e + 1
    end
    if not link then
        vim.notify('No wikilink under cursor', vim.log.levels.ERROR)
        return
    end

    -- inside a pipe table the alias separator is escaped as \|
    link = link:gsub('\\|', '|')
    local target = extract_link_target(link)
    local heading = link:match('^[^|]*#([^|]+)')
    local tree = target:match('^([%w]+_[%w]+)%-')
    local path = tree and string.format('%s/.cas/%s/%s.md',
                                        config.notes_dir, tree, target)
    -- diff extracts from cas-diff.py: <from>__<to>, e.g. thor3_8p5__thor3_8p6
    if not path and target:match('^[%w]+_[%w]+__[%w]+_[%w]+$') then
        path = string.format('%s/.cas/_diffs/%s.md', config.notes_dir, target)
    end
    if not path or vim.fn.filereadable(path) == 0 then
        vim.notify('Not a mirrored CAS page: ' .. target, vim.log.levels.ERROR)
        return
    end

    vim.cmd.edit(vim.fn.fnameescape(path))
    if heading then
        local pat = '\\V\\^#\\+ ' .. vim.fn.escape(vim.trim(heading), '\\') .. '\\$'
        if vim.fn.search(pat, 'cw') == 0 then
            vim.notify('Heading not found: ' .. heading, vim.log.levels.WARN)
        end
    end
end

-- register commands

vim.api.nvim_create_user_command('NotesBrokenLinks', find,
    { desc = 'Find all broken wiki-links in notes' })

vim.api.nvim_create_user_command('NotesCasOpen', cas_open,
    { desc = 'Open the CAS page linked under the cursor' })


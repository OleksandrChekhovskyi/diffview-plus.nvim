local actions = require("diffview.actions")
local config = require("diffview.config")
local helpers = require("diffview.tests.helpers")
local lib = require("diffview.lib")

local api = vim.api
local eq = helpers.eq

describe("api.open_commit_log", function()
  local diffview_api = require("diffview.api")
  local repo

  before_each(function()
    repo = helpers.make_repo()
    helpers.write(repo, "second.txt", { "second" })
    helpers.commit(repo, "second commit")
  end)

  after_each(function()
    vim.cmd("silent! only")
    vim.fn.delete(repo, "rf")
  end)

  ---Open the commit log of `rev` and wait until its panel is focused.
  ---@param rev string
  ---@return string[] lines
  local function open(rev)
    local commit = helpers.run({ "git", "rev-parse", rev }, repo)
    diffview_api.open_commit_log(commit, { cwd = repo })
    assert.is_true(vim.wait(5000, function()
      return api.nvim_buf_get_name(0):match("/log/commit_log$") ~= nil
        and api.nvim_buf_line_count(0) > 1
    end))
    return api.nvim_buf_get_lines(0, 0, -1, false)
  end

  ---@param lines string[]
  ---@param text string
  local function contains(lines, text)
    return vim.iter(lines):any(function(line)
      return line:find(text, 1, true) ~= nil
    end)
  end

  it("shows the commit in a float outside of any view", function()
    local origin = api.nvim_get_current_win()
    local lines = open("HEAD")

    eq(nil, lib.get_current_view())
    assert.is_true(contains(lines, "second commit"))
    assert.is_false(contains(lines, "    init"))
    assert.are_not.equal("", api.nvim_win_get_config(0).relative)
    eq("git", vim.bo.filetype)

    actions.close()
    eq(origin, api.nvim_get_current_win())
  end)

  it("reuses the panel for another commit", function()
    open("HEAD")
    local lines = open("HEAD~1")

    assert.is_true(contains(lines, "    init"))
    assert.is_false(contains(lines, "second commit"))
    eq(1, #vim.tbl_filter(function(win)
      return api.nvim_win_get_config(win).relative ~= ""
    end, api.nvim_list_wins()))

    actions.close()
  end)

  it("follows the window config set up after its first use", function()
    open("HEAD")
    actions.close()
    local user_config = config.get_config()
    local win_config = user_config.commit_log_panel.win_config
    user_config.commit_log_panel.win_config = { type = "split", position = "bottom", height = 10 }

    local ok, err = pcall(function()
      open("HEAD")
      eq("", api.nvim_win_get_config(0).relative)
      actions.close()
    end)

    user_config.commit_log_panel.win_config = win_config
    assert(ok, err)
  end)

  it("closes without closing the view of its tab page", function()
    -- As a split, closing the view's own panel would close the view.
    local win_config = config.get_config().commit_log_panel.win_config
    win_config.type, win_config.position, win_config.height = "split", "bottom", 10
    local cwd = vim.fn.getcwd()
    vim.cmd("cd " .. vim.fn.fnameescape(repo))
    local view = lib.file_history(nil, { "second.txt" })
    assert.is_not_nil(view)
    ---@cast view -?
    view:open()
    assert.is_true(vim.wait(10000, function()
      return view.ready
    end))

    local ok, err = pcall(function()
      open("HEAD")
      actions.close()
      eq(view, lib.get_current_view())
      assert.is_nil(api.nvim_buf_get_name(0):match("/log/commit_log$"))
    end)

    helpers.close_view(view)
    vim.cmd("cd " .. vim.fn.fnameescape(cwd))
    win_config.type, win_config.position, win_config.height = nil, nil, nil
    assert(ok, err)
  end)
end)

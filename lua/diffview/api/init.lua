-- Public API surface for diffview+.
--
-- Usage:
--   local api = require("diffview.api")
--   api.selections.get()
--   api.set_revs("abc123..def456")
--   api.open_commit_log("abc123", { cwd = "/path/to/repo" })

local lazy = require("diffview.lazy")

local CommitLogPanel = lazy.access("diffview.ui.panels.commit_log_panel", "CommitLogPanel") ---@type CommitLogPanel|LazyModule
local config = lazy.require("diffview.config") ---@module "diffview.config"
local lib = lazy.require("diffview.lib") ---@module "diffview.lib"
local utils = lazy.require("diffview.utils") ---@module "diffview.utils"
local vcs = lazy.require("diffview.vcs") ---@module "diffview.vcs"

local M = {}

M.selections = lazy.require("diffview.api.selections") ---@module "diffview.api.selections"

---Replace the revision range of an open DiffView in-place.
---
---The file list is refreshed to reflect the new range.  File selections
---are preserved for paths that still appear in the updated diff.
---
---@param new_rev_arg string New revision argument (e.g. "abc123..def456").
---@param opts? { cached?: boolean, imply_local?: boolean, merge_base?: boolean, view?: View }
function M.set_revs(new_rev_arg, opts)
  opts = opts or {}
  local view = opts.view or lib.get_current_view()
  if not view then
    return
  end
  ---@cast view DiffView
  if not view.set_revs then
    return
  end
  view:set_revs(new_rev_arg, opts)
end

---The commit log panel opened outside of any view, reused across calls.
---@type CommitLogPanel?
local commit_log_panel

---Show a commit in the commit log panel, without opening a view.
---
---@param commit string Commit to show (e.g. "abc123").
---@param opts? { cwd?: string, paths?: string[] } `paths` are relative to the repository root.
function M.open_commit_log(commit, opts)
  opts = opts or {}
  local err, adapter = vcs.get_adapter({ cmd_ctx = { path_args = {}, cpath = opts.cwd } })
  if err then
    utils.err(err)
    return
  end
  ---@cast adapter -?

  local name = ("diffview://%s/log/commit_log"):format(adapter.ctx.dir)
  if commit_log_panel then
    -- Reopen with a buffer named after this repository, and with the current
    -- window config.
    commit_log_panel:close()
    commit_log_panel.adapter = adapter
    commit_log_panel.bufname = name
    commit_log_panel.config_producer = config.get_config().commit_log_panel.win_config
  else
    local parent = { emitter = lib.detached_emitter }
    commit_log_panel = CommitLogPanel(parent --[[@as StandardView]], adapter, { name = name })
  end
  commit_log_panel:update(adapter.Rev.to_range(commit), opts.paths)
end

return M

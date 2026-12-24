# runway.nvim

A small task runner for Neovim.
Requires Neovim 0.11+.

## Install

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "14096/runway.nvim", opts = {} }
```

## Usage

| Keymap       | Command             | Action                       |
| ------------ | ------------------- | ---------------------------- |
| `<leader>tt` | `:Runway`           | Pick a task and run it       |
| `<leader>tl` | `:RunwayLast`       | Run the last task again      |
|              | `:Runway make:test` | Run by name (tab completion) |
|              | `:Runway test -v`   | Run with extra arguments     |
| `<leader>to` | `:RunwayToggle`     | Show or hide a task's output |
|              | `:RunwayStop`       | Stop all running tasks       |

Extra arguments are split on whitespace; quoting is not supported. For npm and
Composer scripts the `--` separator is added for you.

Press `q` in normal mode to hide the task window (in terminal mode, press
`<C-\><C-n>` first). **Hiding or closing the window does not stop the task**:
servers and watchers keep running until you stop them or quit Neovim. Quitting
stops them all, waiting up to 3 seconds before killing any that remain.

- `:RunwayToggle` brings the output back without restarting. With several tasks it
  asks which one.
- Running tasks are marked with `●` in the picker. Choosing one offers
  **Show output**, **Restart** or **Stop**.
- `:Runway <name>` and `:RunwayLast` restart a running task. The new process starts
  only after the old one and its children have exited (they are killed after 3
  seconds), so a server's port is free again.

## Supported projects

| Provider | Detected files                                   | Tasks                                                          |
| -------- | ------------------------------------------------ | -------------------------------------------------------------- |
| make     | `GNUmakefile`, `makefile`, `Makefile`            | targets (`##` comments become descriptions)                    |
| just     | `justfile`, `Justfile`, `.justfile`              | recipes (asks for required arguments)                          |
| taskfile | `Taskfile.yml`, `.yaml` and `.dist` variants     | tasks                                                          |
| node     | `package.json`                                   | install, scripts, via npm, pnpm, yarn or bun                   |
| deno     | `deno.json`, `deno.jsonc`                        | tasks                                                          |
| composer | `composer.json`                                  | install, scripts                                               |
| python   | `pyproject.toml`, `requirements.txt`, `setup.py` | scripts, poe/pdm tasks, pytest, install (uv, poetry, pdm, pip) |
| rake     | `Rakefile`, `rakefile`, `Rakefile.rb`            | tasks                                                          |
| cargo    | `Cargo.toml`                                     | build, run, test, check, clippy, fmt, release build            |
| go       | `go.mod`                                         | run (with `main.go`), build, test, vet, fmt, mod tidy          |
| mix      | `mix.exs`                                        | deps.get, compile, test, format                                |
| gradle   | `build.gradle(.kts)`, `settings.gradle(.kts)`    | build, test, clean, run, tasks                                 |
| maven    | `pom.xml`                                        | compile, test, package, verify, install, clean                 |
| cmake    | `CMakeLists.txt`                                 | configure, build, test                                         |
| dotnet   | `*.sln`, `*.slnx`, `*.csproj`, `*.fsproj`        | restore, build, test, clean, run (project files)               |
| compose  | `compose.y(a)ml`, `docker-compose.y(a)ml`        | up, up -d, down, build, logs, ps                               |

Only the first matching file of each provider is used in a directory.

Files are parsed with lightweight readers, not full interpreters: targets that
are generated dynamically or come from included files are not listed.

## Configuration

Defaults:

```lua
require("runway").setup({
  keys = { pick = "<leader>tt", last = "<leader>tl", toggle = "<leader>to" }, -- false disables
  terminal = {
    position = "bottom", -- "bottom" | "right" | "float" | "tab"
    size = 0.3,          -- fraction of the editor, or rows/columns if >= 1
    focus = false,       -- floats are always focused
    notify = true,       -- notify when a task exits
  },
  root_markers = { ".git", ".hg", ".jj", ".svn" },
  disabled = {},         -- e.g. { "compose" }
  providers = {},        -- custom providers
})
```

### Custom providers

```lua
require("runway").setup({
  providers = {
    scripts = {
      files = { ".scripts" }, -- or function(filename) return boolean end
      parse = function(path, dir, root)
        return { { name = "hello", cmd = { "echo", "hello" }, desc = "Say hello" } }
      end,
    },
  },
})
```

A provider with a built-in name replaces the built-in one.

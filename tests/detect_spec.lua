local detect = require("runway.detect")

local function tasks(files, sub)
  local dir = project(files)
  local found, errors = detect.tasks(sub and dir .. "/" .. sub or dir)
  return found, errors, dir
end

local function names(list)
  return vim.tbl_map(function(t)
    return t.name
  end, list)
end

local function by_name(list, name)
  for _, t in ipairs(list) do
    if t.name == name then
      return t
    end
  end
  error("no task " .. name)
end

test("make: targets and descriptions, ignoring assignments and special rules", function()
  local found = tasks({
    Makefile = table.concat({
      "CC := gcc",
      "X ::= 1",
      "URL = http://example.com",
      ".PHONY: build test",
      "## Build it",
      "build: main.o",
      "\t$(CC) a.c: b",
      "test lint: build ## Check",
      "%.o: %.c",
      "$(OUT): x",
      "debug: CFLAGS += -g",
      "define TPL",
      "fake: x",
      "endef",
    }, "\n"),
  })
  eq({ "build", "test", "lint" }, names(found))
  eq("Build it", found[1].desc)
  eq("Check", found[2].desc)
  eq({ "make", "build" }, found[1].cmd)
end)

test("node: scripts, and the manager from a lockfile", function()
  local found = tasks({
    ["package.json"] = '{"scripts":{"test":"jest","dev":"vite"}}',
    ["pnpm-lock.yaml"] = "",
  })
  eq({ "install", "dev", "test" }, names(found))
  eq({ "pnpm", "run", "dev" }, found[2].cmd)
end)

test("node: monorepo package uses the root lockfile", function()
  local found = tasks({
    ["yarn.lock"] = "",
    ["packages/a/package.json"] = '{"scripts":{"a":"x"}}',
  }, "packages/a")
  eq({ "yarn", "run", "a" }, by_name(found, "a").cmd)
  eq("packages/a", by_name(found, "a").relative)
end)

test("node: packageManager wins over lockfiles", function()
  local found = tasks({ ["package.json"] = '{"packageManager":"bun@1.0.0"}', ["yarn.lock"] = "" })
  eq({ "bun", "install" }, found[1].cmd)
end)

test("invalid files are reported without hiding other tasks", function()
  local found, errors = tasks({ ["package.json"] = "{ nope", Makefile = "all:\n" })
  eq({ "all" }, names(found))
  eq(1, #errors)
end)

test("deno: jsonc with comments, trailing commas and // inside strings", function()
  local found = tasks({
    ["deno.jsonc"] = '{ // c\n "tasks": { "dev": "curl http://x", /* b */ }, }',
  })
  eq({ "dev" }, names(found))
  eq("curl http://x", found[1].desc)
end)

test("just: recipes, private ones and required parameters", function()
  local found = tasks({
    justfile = table.concat({
      "set shell := ['sh']",
      "version := '1'",
      "# Build it",
      "build:",
      "  echo hi",
      "greet name:",
      "opt a='1' *rest: build",
      "_hidden:",
      "[private]",
      "secret:",
    }, "\n"),
  })
  eq({ "build", "greet", "opt" }, names(found))
  eq("Build it", found[1].desc)
  eq(true, found[2].args_required)
  eq(false, found[3].args_required)
end)

test("taskfile: tasks and descriptions, without internal or wildcard ones", function()
  local found = tasks({
    ["Taskfile.yml"] = table.concat({
      "version: '3'",
      "tasks:",
      "  build:",
      "    desc: 'Build it'",
      "    cmds:",
      "      - go build",
      "  helper:",
      "    internal: true",
      "  start:*:",
      "  docs:serve: mkdocs",
      "vars:",
      "  A: 1",
    }, "\n"),
  })
  eq({ "build", "docs:serve" }, names(found))
  eq("Build it", found[1].desc)
end)

test("python: scripts, poe tasks and uv", function()
  local found = tasks({
    ["pyproject.toml"] = table.concat({
      "[project]",
      'name = "x"',
      "[project.scripts]",
      'serve = "x:main"',
      "[tool.poe.tasks]",
      "lint = { shell = 'ruff', env = {",
      "  A = '1' } }",
      "[tool.poe.tasks.docs]",
      'cmd = "mkdocs"',
    }, "\n"),
    ["uv.lock"] = "",
  })
  eq({ "install", "serve", "lint", "docs" }, names(found))
  eq({ "uv", "run", "poe", "lint" }, by_name(found, "lint").cmd)
end)

test("rake: namespaces and descriptions", function()
  local found = tasks({
    Rakefile = 'namespace :db do\n  desc "Migrate"\n  task :migrate do\n  end\nend\ntask :default\n',
  })
  eq({ "db:migrate", "default" }, names(found))
  eq("Migrate", found[1].desc)
end)

test("stacks with conventional commands", function()
  for file, provider in pairs({
    ["Cargo.toml"] = "cargo",
    ["go.mod"] = "go",
    ["mix.exs"] = "mix",
    ["build.gradle.kts"] = "gradle",
    ["pom.xml"] = "maven",
    ["CMakeLists.txt"] = "cmake",
    ["App.csproj"] = "dotnet",
    ["compose.yaml"] = "compose",
    ["composer.json"] = "composer",
  }) do
    local found = tasks({ [file] = "{}" })
    assert(#found > 0, file)
    eq(provider, found[1].provider)
  end
end)

test("nearest directory comes first and the search stops at the root", function()
  local outer = project({
    Makefile = "outer:\n",
    ["repo/.git/HEAD"] = "",
    ["repo/Makefile"] = "root:\n",
    ["repo/sub/Makefile"] = "sub:\n",
  })
  eq({ "sub", "root" }, names((detect.tasks(outer .. "/repo/sub"))))
end)

test("disabled and custom providers", function()
  require("runway.config").setup({
    disabled = { "make" },
    providers = {
      hello = {
        files = { "hello.txt" },
        parse = function()
          return { { name = "hi", cmd = { "echo", "hi" } } }
        end,
      },
    },
  })
  eq({ "hi" }, names((tasks({ Makefile = "all:\n", ["hello.txt"] = "" }))))
end)

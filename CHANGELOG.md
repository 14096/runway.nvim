# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-12-24

First release.

### Added

- Task detection for Make, just, Taskfile, Node (npm, pnpm, yarn, bun), Deno,
  Composer, Python (uv, Poetry, PDM, pip), Rake, Cargo, Go, Mix, Gradle, Maven,
  CMake, .NET and Docker Compose.
- Task picker based on `vim.ui.select`.
- Terminal runner in a bottom split, right split, float or tab.
- Commands `:Runway`, `:RunwayLast`, `:RunwayToggle` and `:RunwayStop`, with
  default and `<Plug>` mappings.
- Running tasks are marked in the picker, where they can be shown, restarted or
  stopped.
- Custom providers, and the option to disable built-in ones.
- `:checkhealth runway` and `:help runway`.

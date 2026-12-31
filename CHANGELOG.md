# Changelog

## Unreleased

- Needs Ruby 3.4 or later. Ruby 3.2 has reached the end of its life, and 3.3 does in March 2027.

## 0.1.1 - 2026-12-31

- The gem's files have no `# frozen_string_literal: true`: run Ruby with `--enable-frozen-string-literal` to freeze string literals, as Spinel does.

## 0.1.0 - 2026-12-29

- `SpinDoctor.check` looks at a gem or a Road app without running any of it, and says what is missing and what to do. `SpinDoctor.probe` compiles one file of it.

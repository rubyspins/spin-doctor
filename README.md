# spin-doctor

Says why a [Spinel](https://github.com/matz/spinel) gem or a [Road](https://github.com/rubyspins/spin-road) app can't build on this machine, and what to do about it. For development, on CRuby.

```ruby
gem "spin-doctor", group: :development
```

In a Road app, `road doctor` shows these checks too, from the first Road release after 0.17.1. Anywhere else:

```sh
bundle exec ruby -rspin_doctor -e 'puts report = SpinDoctor.check; exit report.exit_code'
```

```
pass     Project         a gem
pass     Required Ruby   4.0.10
pass     Version         0.1.0 in spin.toml and in Ruby
failure  Loader          missing spin-slug.rb. Add it, with one require_relative line
skipped  Gems            no Gemfile.lock
failure  Spinel          2026.11.29 (1a2e31e8db) from PATH, and .spinel-version asks for 2026.12.22.1. Install 2026.12.22.1
pass     C compiler      cc on PATH
skipped  RBS             no sig/
2 failed
```

## Checks

| ID | Fails or warns when |
| --- | --- |
| `project.kind` | there is no gemspec, `spin.toml` or Gemfile with `spin-road` |
| `project.ruby` | this Ruby isn't what the gemspec or `.ruby-version` asks for |
| `project.version` | `spin.toml` and `VERSION` differ |
| `project.loader` | a gem lacks a file that `Bundler.require` or `spin` looks for |
| `bundle.gems` | gems of `Gemfile.lock` aren't installed, or the file has a merge conflict |
| `spinel.compiler` | there is no compiler, or it isn't the one in `.spinel-version` |
| `tools.cc`, `tools.rbs` | no C compiler, or no `rbs` for `sig/` |
| `probe.compile` | the compiler refuses the file you name |

The compiler is the one in `SPINEL_ROOT`, else `SPINEL`, else on `PATH`.

**Only a build proves that a project compiles.** The other checks can all pass on code that Spinel refuses. To find out, name a file:

```ruby
puts SpinDoctor.probe("test/slug_test.rb", timeout: 120)
```

It is compiled in a temporary directory and never run.

## API

`SpinDoctor.check(dir = Dir.pwd, runtime: :native, env: ENV, skip: [])`

- `runtime: :ruby` asks for no compiler.
- `skip:` takes the IDs of checks that you make yourself.

`SpinDoctor.probe(file, dir: Dir.pwd, env: ENV, timeout: 60)` gives a report with `probe.compile` alone.

A report has `results`, `[id]`, `ok?`, `exit_code` (0, or 1 after a failure), `to_s` and `to_json`. A result has an `id`, a `status` (`pass`, `warning`, `failure` or `skipped`), a `title`, the `evidence` and a `remedy`. The JSON has a `schema` number, now 1.

## Safe to run, safe to share

- Nothing of the project is run: no Gemfile, gemspec, Rakefile or script. Nothing is written, and nothing is fetched.
- The only program it starts is the compiler: `--version`, and the build you ask for.
- A report leaves out your home directory, where the project is, and environment variables named like secrets. Read a probe's message before you post it: it may quote your code.

## License

MIT

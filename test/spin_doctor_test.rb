# frozen_string_literal: true

require "minitest/autorun"
require "fileutils"
require "tmpdir"
require_relative "../lib/spin-doctor"

class SpinDoctorTest < Minitest::Test
  GEM = {
    "spin-slug.gemspec" => "Gem::Specification.new do |spec|\n  spec.name = \"spin-slug\"\n  spec.required_ruby_version = \">= 3.2\"\nend\n",
    "spin.toml" => "[package]\nname = \"spin-slug\"\nversion = \"0.1.0\"\n", ".spinel-version" => "2026.12.22.1\n",
    "lib/spin_slug/version.rb" => "module SpinSlug\n  VERSION = \"0.1.0\"\nend\n",
    "lib/spin_slug.rb" => "", "lib/spin-slug.rb" => "", "spin_slug.rb" => "", "spin-slug.rb" => ""
  }.freeze
  APP = { "Gemfile" => "gem \"spin-road\"\n", "config.ru" => "" }.freeze
  RELEASE = "spinel 2026.12.22.1 (955e161b4b) [cc]"

  def setup
    @dir = File.realpath(Dir.mktmpdir("spin doctor "))
    @bin = File.join(@dir, "tools")
    tool("cc")
    tool("rbs")
    compiler
  end

  def teardown = FileUtils.rm_rf(@dir)

  # A tool that prints something. It is not on the real PATH.
  def tool(name, script = "exit 0")
    path = File.join(@bin, name)
    write(path, "#!/bin/sh\n#{script}\n")
    File.chmod(0o755, path)
  end

  def compiler(version = RELEASE, build: "exit 0") = tool("spinel", "if [ \"$1\" = --version ]; then echo '#{version}'; exit 0; fi\n#{build}")

  def write(path, text)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, text)
  end

  def place = File.join(@dir, "my project")

  # Only these files, whatever an earlier check had there.
  def project(files)
    FileUtils.rm_rf(place)
    files.each { |name, text| write(File.join(place, name), text) }
    place
  end

  def env(more = {}) = { "PATH" => @bin, "HOME" => @dir }.merge(more)
  def check(files = GEM, more = {}, **options) = SpinDoctor.check(project(files), env: env(more), **options)

  def probe(files = GEM, more = {}, file: "lib/spin_slug.rb", **options)
    SpinDoctor.probe(file, dir: project(files), env: env(more), **options)["probe.compile"]
  end

  def assert_result(status, words, result)
    assert_equal status, result.status, result.to_s
    assert_includes result.to_s, words
    refute_nil result.remedy if %i[warning failure].include?(status)
  end

  def test_a_gem_and_an_app_pass
    { "a Road app" => APP, "a gem" => GEM }.each do |kind, files|
      report = check(files)
      assert_equal [], report.results.select(&:remedy)
      assert_equal [kind, 0], [report["project.kind"].evidence, report.exit_code]
    end
  end

  def test_an_unsupported_project_fails
    report = check({ "notes.txt" => "" })
    assert_result(:failure, "no gemspec", report["project.kind"])
    assert_equal 1, report.exit_code
  end

  def test_nothing_of_the_project_is_run
    marker = File.join(@dir, "marker")
    touch = "File.write(#{marker.inspect}, \"\")\n"
    files = GEM.merge("Gemfile" => touch, "Rakefile" => touch, "bin/verify" => "#!/usr/bin/env ruby\n#{touch}", "config.ru" => touch,
      "spin-slug.gemspec" => touch + GEM["spin-slug.gemspec"], "lib/spin_slug.rb" => touch, ".rubocop.yml" => "require: ./x.rb")
    before = files.keys.sort
    assert check(files).ok?
    refute_path_exists marker
    assert_equal before, Dir.glob("**/*", File::FNM_DOTMATCH, base: place).select { |path| File.file?(File.join(place, path)) }.sort
  end

  def test_the_compiler_is_compared_with_the_pin
    assert_result(:pass, "as .spinel-version asks", check["spinel.compiler"])
    assert_result(:failure, "asks for 2026.11.1", check(GEM.merge(".spinel-version" => "2026.11.1\n"))["spinel.compiler"])
    assert_result(:pass, "as .spinel", check(GEM.merge(".spinel-version" => "955e161b4b#{"0" * 30}"))["spinel.compiler"])
    assert_result(:failure, "asks for", check(GEM.merge(".spinel-version" => "a" * 40))["spinel.compiler"])
    assert_result(:skipped, "edge, which can't be compared", check(GEM.merge(".spinel-version" => "edge"))["spinel.compiler"])
  end

  def test_an_absent_or_broken_compiler_fails_and_is_not_needed_on_cruby
    compiler("not a compiler")
    assert_result(:failure, "doesn't say its version", check["spinel.compiler"])
    FileUtils.rm(File.join(@bin, "spinel"))
    assert_result(:failure, "Install 2026.12.22.1", check["spinel.compiler"])
    assert check(runtime: :ruby).ok?
  end

  def test_spinel_root_is_never_passed_over
    report = check(GEM, { "SPINEL_ROOT" => File.join(@dir, "nowhere") })
    assert_result(:failure, "SPINEL_ROOT is set, but there is no compiler", report["spinel.compiler"])
    refute_includes report.to_s, "nowhere"
  end

  def test_missing_loaders_and_versions_that_differ
    assert_result(:failure, "missing spin-slug.rb", check(GEM.except("spin-slug.rb"))["project.loader"])
    changed = GEM.merge("spin.toml" => GEM["spin.toml"].sub("0.1.0", "0.2.0"))
    assert_result(:failure, "spin.toml says 0.2.0, and VERSION in lib/ says 0.1.0", check(changed)["project.version"])
    assert_result(:failure, "no version", check(GEM.merge("spin.toml" => "name = \"x\"\n"))["project.version"])
  end

  def test_the_ruby_that_the_project_asks_for
    assert_result(:failure, "asks for >= 99", check(GEM.merge("spin-slug.gemspec" => GEM["spin-slug.gemspec"].sub("3.2", "99")))["project.ruby"])
    assert_result(:warning, ".ruby-version says 1.8.7", check(APP.merge(".ruby-version" => "ruby-1.8.7\n"))["project.ruby"])
    assert_result(:pass, RUBY_VERSION, check(APP.merge(".ruby-version" => RUBY_VERSION[/\A\d+\.\d+/]))["project.ruby"])
  end

  def test_locked_gems
    minitest = Gem.loaded_specs["minitest"].version
    lock = "GEM\n  remote: https://user:pass@gems.example/\n  specs:\n    minitest (#{minitest})\n    absent (1.0-arm64-darwin)\n      minitest\n\n" \
           "PATH\n  remote: .\n  specs:\n    local (1)\n\nPLATFORMS\n  ruby\n"
    report = check(APP.merge("Gemfile.lock" => lock))
    assert_equal "not installed: absent 1.0", report["bundle.gems"].evidence
    refute_includes report.to_json, "pass@"
    assert_result(:failure, "merge conflict", check(APP.merge("Gemfile.lock" => "<<<<<<< HEAD\n"))["bundle.gems"])
  end

  def test_a_lock_can_not_name_a_gemspec_outside
    marker = File.join(@dir, "marker")
    write(File.join(@dir, "evil-1.gemspec"), "File.write(#{marker.inspect}, \"\")")
    dir = project(APP.merge("Gemfile.lock" => "GEM\n  specs:\n    #{"../" * 30}#{@dir.delete_prefix("/")}/evil (1)\n"))
    # In a new process: here RubyGems has read its list already, and looks for no more files.
    library = File.expand_path("../lib/spin_doctor.rb", __dir__)
    assert system(RbConfig.ruby, "-e", "require ARGV[0]; SpinDoctor.check(ARGV[1])", library, dir)
    refute_path_exists marker
  end

  def test_a_link_out_of_the_project_is_not_read
    write(File.join(@dir, "private"), "hush\n")
    project(APP)
    File.symlink(File.join(@dir, "private"), File.join(place, ".spinel-version"))
    refute_includes SpinDoctor.check(place, env:).to_json, "hush"
    assert_result(:failure, "no file ../private", SpinDoctor.probe("../private", dir: place, env:)["probe.compile"])
  end

  def test_missing_tools
    FileUtils.rm(%w[cc rbs].map { |name| File.join(@bin, name) })
    report = check(GEM.merge("sig/a.rbs" => ""))
    assert_result(:failure, "none of cc", report["tools.cc"])
    assert_result(:warning, "gem install rbs", report["tools.rbs"])
  end

  def test_skipped_checks_do_not_run
    tool("spinel", "touch '#{@dir}/asked'")
    ids = check(skip: %w[spinel.compiler tools.cc]).results.map(&:id)
    assert_equal %w[project.kind project.ruby project.version project.loader bundle.gems tools.rbs], ids
    refute_path_exists File.join(@dir, "asked")
  end

  def test_a_probe_compiles_elsewhere_and_only_when_asked
    compiler(build: "pwd > '#{@dir}/built'")
    check
    refute_path_exists File.join(@dir, "built")
    assert_result(:pass, "It was not run", probe)
    refute_includes File.read(File.join(@dir, "built")), "my project"
    refute_path_exists File.read(File.join(@dir, "built")).chomp
  end

  def test_a_probe_reports_the_refusal_without_paths_or_secrets
    compiler(build: "echo \"note\"; echo \"spinel: #{@dir}/my project/a.rb:3: no eval of sk-12345678 in #{@dir}/other\"; exit 1")
    result = probe(GEM.merge("a.rb" => ""), { "API_KEY" => "sk-12345678" }, file: "a.rb")
    assert_equal "a.rb was refused: spinel: ./a.rb:3: no eval of [hidden] in ~/other", result.evidence
  end

  def test_a_probe_needs_a_compiler_and_a_file
    assert_result(:failure, "no file absent.rb", probe(file: "absent.rb"))
    FileUtils.rm(File.join(@bin, "spinel"))
    assert_result(:failure, "no compiler", probe)
  end

  def test_a_probe_is_stopped_with_its_children
    compiler(build: "sleep 30 & echo $! > '#{@dir}/child'; wait")
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    assert_result(:failure, "more than 0.5 seconds", probe(timeout: 0.5))
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 5
    child = Integer(File.read(File.join(@dir, "child")))
    sleep 0.1
    assert_raises(Errno::ESRCH) { Process.kill(0, child) }
  end

  def test_an_interrupted_probe_leaves_nothing_running
    compiler(build: "echo $$ > '#{@dir}/child'; exec sleep 30")
    Thread.new(Thread.current) do |main|
      sleep 0.05 until File.size?(File.join(@dir, "child"))
      main.raise(Interrupt)
    end
    assert_raises(Interrupt) { probe }
    assert_raises(Errno::ESRCH) { Process.kill(0, Integer(File.read(File.join(@dir, "child")))) }
  end

  def test_the_json_is_versioned_and_the_same_every_time
    first = check.to_json
    assert_equal first, check.to_json
    parsed = JSON.parse(first)
    assert_equal [1, true], parsed.values_at("schema", "ok")
    assert_equal({ "id" => "project.kind", "status" => "pass", "title" => "Project", "evidence" => "a gem", "remedy" => nil }, parsed["results"].first)
  end

  def test_wrong_use
    assert_raises(ArgumentError) { check(runtime: :jruby) }
    assert_raises(ArgumentError) { SpinDoctor.check(File.join(@dir, "nowhere"), env:) }
  end
end

# frozen_string_literal: true

require "rubygems"

module SpinDoctor
  # The checks that only read. Each method is one check and returns its result.
  class Checks
    ALL = {
      "project.kind" => :kind, "project.ruby" => :ruby, "project.version" => :version, "project.loader" => :loader,
      "bundle.gems" => :gems, "spinel.compiler" => :compiler, "tools.cc" => :c_compiler, "tools.rbs" => :rbs
    }.freeze
    KINDS = { gem: "a gem", road: "a Road app", package: "a spin package" }.freeze
    LOCKED = /^ {4}([a-zA-Z0-9_][\w.-]*) \(([^-)]+)[^)]*\)$/ # a name, and its version without the platform
    C_COMPILERS = %w[cc clang gcc].freeze

    def initialize(project, compiler, runtime)
      @project = project
      @compiler = compiler
      @native = runtime == :native
    end

    def run(skip) = ALL.except(*skip).map { |id, check| send(check, id) }

    private

    def kind(id)
      kind = @project.kind
      return Result.pass(id, "Project", KINDS.fetch(kind)) if kind

      Result.failure(id, "Project", "no gemspec, no spin.toml and no Gemfile with spin-road here", "Run this in the root of a gem or a Road app")
    end

    def ruby(id)
      wanted = @project.required_ruby
      return chosen_ruby(id) if wanted.nil? || wanted.empty?
      return chosen_ruby(id) if Gem::Requirement.new(wanted).satisfied_by?(Gem::Version.new(RUBY_VERSION))

      Result.failure(id, "Required Ruby", "this is #{RUBY_VERSION}, and the gemspec asks for #{wanted.join(", ")}", "Switch to a Ruby that fits")
    rescue Gem::Requirement::BadRequirementError
      Result.skipped(id, "Required Ruby", "can't read required_ruby_version in the gemspec")
    end

    def chosen_ruby(id)
      chosen = @project.chosen_ruby
      return Result.pass(id, "Required Ruby", RUBY_VERSION) if chosen.nil? || "#{RUBY_VERSION}.".start_with?("#{chosen}.")

      Result.warning(id, "Required Ruby", "this is #{RUBY_VERSION}, and .ruby-version says #{chosen}", "Switch to #{chosen}, or update the file")
    end

    def version(id)
      return Result.skipped(id, "Version", "no spin.toml") unless @project.manifest

      declared = @project.package("version")
      return Result.failure(id, "Version", "spin.toml has no version under [package]", "Add version = \"0.1.0\"") unless declared

      written = @project.version
      return Result.skipped(id, "Version", "#{declared} in spin.toml, and no VERSION to compare it with") unless written
      return Result.pass(id, "Version", "#{declared} in spin.toml and in Ruby") if same?(declared, written)

      Result.failure(id, "Version", "spin.toml says #{declared}, and VERSION in lib/ says #{written}", "Make them the same")
    end

    # spin.toml may write a prerelease with a hyphen.
    def same?(declared, written) = declared.tr("-", ".") == written.tr("-", ".")

    # Bundler requires the name of the gem, and spin looks for that file beside spin.toml.
    def loader(id)
      return Result.skipped(id, "Loader", "only gems with a spin.toml need one") unless @project.kind == :gem && @project.manifest && @project.name

      missing = loaders.reject { |file| @project.file?(file) }
      return Result.pass(id, "Loader", loaders.join(", ")) if missing.empty?

      Result.failure(id, "Loader", "missing #{missing.join(", ")}", "Add #{missing.size == 1 ? "it" : "them"}, with one require_relative line")
    end

    def loaders = [@project.name, @project.feature].uniq.flat_map { |name| ["lib/#{name}.rb", "#{name}.rb"] }

    def gems(id)
      lock = @project.read("Gemfile.lock")
      return Result.skipped(id, "Gems", "no Gemfile.lock") unless lock
      return Result.failure(id, "Gems", "Gemfile.lock has a merge conflict", "Resolve it, or run bundle lock") if lock.match?(/^<{7} /)

      missing = locked(lock).reject { |name, version| installed?(name, version) }.map { |pair| pair.join(" ") }
      return Result.pass(id, "Gems", "all of Gemfile.lock is installed") if missing.empty?

      Result.warning(id, "Gems", "not installed: #{missing.join(", ")}", "Run bundle install")
    end

    # From gem servers only: gems from Git or a path are Bundler's own business. One gem may be there for several platforms.
    # A name becomes part of a path in RubyGems, which may run the file it finds there: so no slashes.
    # Bundler's parser is no help: it wants to run in the project's directory.
    def locked(lock)
      servers = lock.scan(/^GEM\n(.*?)(?=^\S|\z)/m).join
      servers.scan(LOCKED).uniq.sort
    end

    def installed?(name, version) = Gem::Specification.stubs_for(name).any? { |stub| stub.version.to_s == version }

    def compiler(id)
      return Result.skipped(id, "Spinel", "not needed on CRuby") unless @native
      return no_compiler(id) unless @compiler.found?

      release, revision = @compiler.version
      return silent_compiler(id) unless release

      pinned(id, "#{release} (#{revision}) from #{@compiler.source}")
    end

    def no_compiler(id)
      source = @compiler.source
      remedy = "Install #{@project.pin || "Spinel"} and put its bin directory on PATH"
      return Result.failure(id, "Spinel", "not on PATH", remedy) if source == "PATH"

      Result.failure(id, "Spinel", "#{source} is set, but there is no compiler at it", "Build it there, or unset #{source}")
    end

    def silent_compiler(id) = Result.failure(id, "Spinel", "the compiler from #{@compiler.source} doesn't say its version", "Build it again")

    # The right compiler doesn't mean that the project compiles.
    def pinned(id, found)
      pin = @project.pin
      return Result.pass(id, "Spinel", "#{found}, and the project pins none") unless pin

      case @compiler.matches?(pin)
      when true then Result.pass(id, "Spinel", "#{found}, as .spinel-version asks")
      when false then Result.failure(id, "Spinel", "#{found}, and .spinel-version asks for #{pin}", "Install #{pin}")
      else Result.skipped(id, "Spinel", "#{found}. .spinel-version says #{pin}, which can't be compared offline")
      end
    end

    def c_compiler(id)
      return Result.skipped(id, "C compiler", "not needed on CRuby") unless @native

      found = C_COMPILERS.find { |name| @compiler.tool(name) }
      return Result.pass(id, "C compiler", "#{found} on PATH") if found

      Result.failure(id, "C compiler", "none of #{C_COMPILERS.join(", ")} on PATH", "Install one: Spinel compiles through C")
    end

    def rbs(id)
      return Result.skipped(id, "RBS", "no sig/") unless @project.directory?("sig")
      return Result.pass(id, "RBS", "rbs on PATH") if @compiler.tool("rbs")

      Result.warning(id, "RBS", "sig/ can't be validated without rbs", "Run gem install rbs")
    end
  end
end

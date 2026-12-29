# frozen_string_literal: true

module SpinDoctor
  # What a project's files say, read as text: a Gemfile and a gemspec are programs, and those are not run.
  class Project
    ROAD = /^\s*gem\s*\(?\s*["']spin-road["']/

    attr_reader :dir

    def initialize(dir)
      raise ArgumentError, "no such directory" unless File.directory?(dir)

      @dir = File.realpath(dir)
    end

    # :gem, :road (an app), :package (spin.toml alone) or nil
    def kind
      return :gem if gemspec
      return :road if read("Gemfile")&.match?(ROAD)

      :package if manifest
    end

    def gemspec = @gemspec ||= Dir.glob("*.gemspec", base: @dir).min
    def name = literal(gemspec, /\.name\s*=\s*["'](?<value>[^"'#]+)["']/) || package("name")
    def feature = name&.tr("-", "_")

    # As the gemspec writes it: ">= 3.2", or several of them.
    def required_ruby
      line = read(gemspec)&.slice(/^[^#\n]*\.required_ruby_version\s*=\s*(.+)$/, 1)
      line&.scan(/["']([^"']+)["']/)&.flatten
    end

    def chosen_ruby = first_line(".ruby-version")&.delete_prefix("ruby-")
    def pin = first_line(".spinel-version")
    def manifest = read("spin.toml")

    # A string of the [package] table.
    def package(key) = manifest&.slice(/^\[package\]\s*$(.*?)(?=^\[|\z)/m, 1)&.slice(/^\s*#{key}\s*=\s*"([^"]*)"/, 1)

    def version
      files = ["lib/#{feature}/version.rb", "lib/#{feature}.rb"]
      files.filter_map { |file| literal(file, /^\s*VERSION\s*=\s*["'](?<value>[^"'#]+)["']/) }.first
    end

    # Not a file that a link or ".." finds outside the project: its text could end up in the report.
    def file?(path)
      full = File.join(@dir, path)
      File.file?(full) && File.realpath(full).start_with?("#{@dir}/")
    end

    def directory?(path) = File.directory?(File.join(@dir, path))

    def read(path)
      File.read(File.join(@dir, path), encoding: "UTF-8").scrub if path && file?(path)
    end

    private

    def literal(path, pattern) = read(path)&.match(pattern)&.[](:value)
    def first_line(path) = read(path)&.lines&.first&.strip&.then { |line| line unless line.empty? }
  end
end

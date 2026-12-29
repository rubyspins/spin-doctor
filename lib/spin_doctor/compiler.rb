# frozen_string_literal: true

module SpinDoctor
  # The Spinel that a build would use: SPINEL_ROOT, else SPINEL, else the one on PATH. The first that is set decides, even if it is broken.
  class Compiler
    VERSION = /^spinel (\S+) \((\h+)/

    def initialize(env) = @env = env

    def source = %w[SPINEL_ROOT SPINEL].find { |name| !@env[name].to_s.empty? } || "PATH"

    def path
      return File.join(@env["SPINEL_ROOT"], "bin", "spinel") if source == "SPINEL_ROOT"

      named = source == "SPINEL" ? @env["SPINEL"] : "spinel"
      named.include?("/") ? named : tool(named)
    end

    def found? = !path.nil? && File.file?(path) && File.executable?(path)

    # [release, revision], or nil when it doesn't answer.
    def version = @version ||= found? ? Command.run([path, "--version"], timeout: 10).output.match(VERSION)&.captures : nil

    # A release tag or a commit. nil when the pin is neither, such as a branch.
    def matches?(pin)
      release, revision = version
      return revision.start_with?(pin[0, revision.length]) if pin.match?(/\A\h{7,40}\z/)

      release == pin if pin.match?(/\A\d+(\.\d+)+\z/)
    end

    def tool(name)
      @env.fetch("PATH", "").split(File::PATH_SEPARATOR).reject(&:empty?).map { |dir| File.join(dir, name) }
        .find { |path| File.file?(path) && File.executable?(path) }
    end
  end
end

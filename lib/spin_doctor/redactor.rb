# frozen_string_literal: true

module SpinDoctor
  # Makes a report safe to share: no home directory, no place of the project, no secret from the environment.
  class Redactor
    SECRET = /KEY|TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL|_URL\z|_DSN\z/i
    SHORT = 6 # a shorter value would also match ordinary words

    def initialize(dir, env)
      places = { dir => ".", env["SPINEL_ROOT"] => "$SPINEL_ROOT", env["HOME"] => "~" }
      secrets = env.to_h.select { |name, value| name.match?(SECRET) && value.length >= SHORT }.values
      @hidden = [*secrets.to_h { |value| [value, "[hidden]"] }, *spellings(places)].sort_by { |text, _| -text.length }
    end

    def clean(result) = result.with(evidence: hide(result.evidence), remedy: hide(result.remedy))

    private

    # macOS has /tmp and /var behind links, and a compiler prints the real path.
    def spellings(places)
      places.reject { |path, _| path.to_s.length < 2 }.flat_map do |path, name|
        [path, File.exist?(path) ? File.realpath(path) : path].uniq.map { |spelling| [spelling.chomp("/"), name] }
      end
    end

    def hide(text) = text && @hidden.reduce(text) { |left, (value, name)| left.gsub(value, name) }
  end
end

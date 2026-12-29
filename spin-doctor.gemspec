# frozen_string_literal: true

require_relative "lib/spin_doctor/version"

Gem::Specification.new do |spec|
  spec.name = "spin-doctor"
  spec.version = SpinDoctor::VERSION
  spec.authors = ["Ruby Spins contributors"]
  spec.homepage = "https://github.com/rubyspins/spin-doctor"
  spec.summary = "Says why a Spinel gem or a Road app can't build on this machine."
  spec.description = "Read-only checks of a project and the tools it needs, with a next step for each problem. Development only, on CRuby."
  spec.license = "MIT"
  spec.metadata = {
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "source_code_uri" => spec.homepage,
    "rubygems_mfa_required" => "true"
  }
  spec.required_ruby_version = ">= 3.4"
  spec.files = Dir.glob("{lib,sig}/**/*.{rb,rbs}", base: __dir__).sort + %w[CHANGELOG.md LICENSE README.md]
end

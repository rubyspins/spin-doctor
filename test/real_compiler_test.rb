# frozen_string_literal: true

require "minitest/autorun"
require "tmpdir"
require_relative "../lib/spin_doctor"

# Needs Spinel on PATH, or SPINEL.
class RealCompilerTest < Minitest::Test
  # A project that is refused, the change that the report asks for, and the real build after it.
  def test_a_refusal_before_and_after_the_change
    Dir.mktmpdir do |dir|
      File.write(File.join(dir, "spin.toml"), "[package]\nname = \"shout\"\nversion = \"0.1.0\"\n")
      app = File.join(dir, "shout.rb")
      File.write(app, "module Loud\n  refine(String) { def shout = upcase + \"!\" }\nend\nusing Loud\nputs \"hi\".shout\n")
      assert SpinDoctor.check(dir).ok?, "only the compiler can tell"
      report = SpinDoctor.probe("shout.rb", dir:)
      assert_match(/shout\.rb:\d+: Refinements are not supported.*Reopen the class/, report["probe.compile"].evidence)
      refute_includes report.to_json, File.realpath(dir)

      File.write(app, "class String\n  def shout = upcase + \"!\"\nend\nputs \"hi\".shout\n")
      assert_equal 0, SpinDoctor.probe("shout.rb", dir:).exit_code
      assert_equal %w[shout.rb spin.toml], Dir.children(dir).sort
      built = File.join(dir, "shout")
      assert system(SpinDoctor::Compiler.new(ENV).path, app, "-o", built, out: File::NULL)
      assert_equal "HI!\n", IO.popen([built], &:read)
    end
  end
end

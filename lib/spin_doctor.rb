# frozen_string_literal: true

require_relative "spin_doctor/version"
require_relative "spin_doctor/result"
require_relative "spin_doctor/report"
require_relative "spin_doctor/redactor"
require_relative "spin_doctor/command"
require_relative "spin_doctor/project"
require_relative "spin_doctor/compiler"
require_relative "spin_doctor/checks"
require_relative "spin_doctor/probe"

# Says why a gem or an app can't build on this machine, and what to do about it. It reads the project's files and never runs them.
module SpinDoctor
  RUNTIMES = %i[native ruby].freeze

  extend self

  # runtime: :ruby doesn't ask for a compiler. skip: the IDs of checks that the caller has made itself.
  def check(dir = Dir.pwd, runtime: :native, env: ENV, skip: [])
    raise ArgumentError, "runtime is :native or :ruby, not #{runtime.inspect}" unless RUNTIMES.include?(runtime)

    project = Project.new(dir)
    report(project, env, Checks.new(project, Compiler.new(env), runtime).run(skip))
  end

  # Compiles a Ruby file of the project, which is the only way to know that it compiles.
  def probe(file, dir: Dir.pwd, env: ENV, timeout: 60)
    project = Project.new(dir)
    report(project, env, [Probe.new(project, Compiler.new(env), timeout).run(file)])
  end

  private

  def report(project, env, results)
    redactor = Redactor.new(project.dir, env)
    Report.new(results.map { |result| redactor.clean(result) })
  end
end

# frozen_string_literal: true

require "tmpdir"

module SpinDoctor
  # Compiles one program into a temporary directory. It never runs the program.
  class Probe
    ID = "probe.compile"
    TITLE = "Compile"
    LINES = 5

    def initialize(project, compiler, timeout)
      @project = project
      @compiler = compiler
      @timeout = timeout
    end

    def run(entry)
      return Result.failure(ID, TITLE, "there is no compiler to try it with", "See spinel.compiler in the checks") unless @compiler.found?
      return Result.failure(ID, TITLE, "no file #{entry}", "Name a Ruby file of the project") unless @project.file?(entry)

      answer = compile(entry)
      case answer.status
      when :ok then Result.pass(ID, TITLE, "#{entry} compiles. It was not run")
      when :timeout then Result.failure(ID, TITLE, "#{entry} took more than #{@timeout} seconds", "Allow it more time")
      else Result.failure(ID, TITLE, "#{entry} was refused: #{reason(answer.output)}", "Change the line it names, then try again")
      end
    end

    private

    def compile(entry)
      command = [@compiler.path, "--strict-require", "-I", File.join(@project.dir, "lib"), File.join(@project.dir, entry)]
      Dir.mktmpdir("spin-doctor") { |dir| Command.run([*command, "-o", File.join(dir, "probe")], timeout: @timeout, dir:) }
    end

    def reason(output)
      lines = output.lines(chomp: true).reject { |line| line.strip.empty? }
      told = lines.grep(/^spinel:|error/)
      (told.empty? ? lines : told).first(LINES).join(" ")
    end
  end
end

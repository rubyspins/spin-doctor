# frozen_string_literal: true

require "tempfile"

module SpinDoctor
  # Runs a tool for a limited time. Never through a shell.
  module Command
    Answer = Data.define(:status, :output) do
      def ok? = status == :ok
    end

    extend self

    # status: :ok, :failed, :timeout or :missing
    def run(command, timeout:, dir: nil)
      Tempfile.create("spin-doctor") do |file|
        options = { in: File::NULL, out: file.path, err: %i[child out], pgroup: true }
        options[:chdir] = dir if dir
        pid = Process.spawn(*command, options)
        Answer.new(finish(pid, timeout), File.read(file.path, encoding: "UTF-8").scrub)
      end
    rescue SystemCallError
      Answer.new(:missing, "")
    end

    private

    def finish(pid, timeout)
      deadline = now + timeout
      until (ended = Process.wait2(pid, Process::WNOHANG))
        return stop(pid) if now > deadline

        sleep 0.01
      end
      ended.last.success? ? :ok : :failed
    rescue Interrupt # it has its own process group, so Ctrl-C reaches only us
      stop(pid)
      raise
    end

    # With everything it started.
    def stop(pid)
      Process.kill(:KILL, -pid)
      Process.wait(pid)
      :timeout
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end

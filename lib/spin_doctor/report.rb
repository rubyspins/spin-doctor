# frozen_string_literal: true

require "json"

module SpinDoctor
  # The results in a fixed order. The same project on the same machine gives the same text and JSON.
  class Report
    SCHEMA = 1

    attr_reader :results

    def initialize(results) = @results = results

    def [](id) = @results.find { |result| result.id == id }
    def ok? = @results.none?(&:failure?)
    def exit_code = ok? ? 0 : 1
    def to_h = { schema: SCHEMA, ok: ok?, results: @results.map(&:to_h) }
    def to_json(*) = to_h.to_json(*)

    def to_s
      failed = @results.count(&:failure?)
      [*@results, failed.zero? ? "no failures" : "#{failed} failed"].join("\n")
    end
  end
end

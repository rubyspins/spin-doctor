# frozen_string_literal: true

module SpinDoctor
  # One check. id never changes between versions, so that a tool can merge or look for it.
  # evidence: what was found. remedy: what to do, or nil.
  Result = Data.define(:id, :status, :title, :evidence, :remedy) do
    def self.pass(id, title, evidence) = new(id, :pass, title, evidence, nil)
    def self.warning(id, title, evidence, remedy) = new(id, :warning, title, evidence, remedy)
    def self.failure(id, title, evidence, remedy) = new(id, :failure, title, evidence, remedy)

    # Not checked, or there was nothing to tell it from.
    def self.skipped(id, title, evidence, remedy = nil) = new(id, :skipped, title, evidence, remedy)

    def failure? = status == :failure
    def to_h = super.merge(status: status.to_s)
    def to_s = format("%-8s %-15s %s", status, title, [evidence, remedy].compact.join(". "))
  end
end

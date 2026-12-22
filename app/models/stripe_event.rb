# One row per Stripe event we've handled.
#
# Stripe delivers events at least once and retries anything that doesn't get
# a 2xx, so the same event can arrive more than once. The unique stripe_id
# turns a repeat into a no-op. The row is written in the same transaction as
# the work it records: if handling fails, neither is saved, we answer 500,
# and Stripe's retry gets a clean second attempt.
class StripeEvent < ApplicationRecord
  def self.process(event)
    transaction do
      create!(stripe_id: event.id, event_type: event.type)
      yield
    end
    true
  rescue ActiveRecord::RecordNotUnique
    false
  end
end

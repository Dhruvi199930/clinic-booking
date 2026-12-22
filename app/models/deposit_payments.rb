# Stripe deposits for bookings patients make themselves (test mode).
#
# A patient's booking starts as a hold ("pending_payment") that blocks the
# slot like any other booking. Paying the deposit confirms it. If they don't
# pay in time the hold expires and the slot is free again.
module DepositPayments
  AMOUNT_CENTS = 25_00
  CURRENCY = "cad".freeze
  # Stripe's shortest checkout lifetime is 30 minutes; the extra minute covers
  # the gap between our clock and Stripe's.
  CHECKOUT_WINDOW = 31.minutes
  # The hold outlives the checkout page a little, so a payment made in the
  # last second still finds its slot waiting.
  HOLD = CHECKOUT_WINDOW + 5.minutes

  module_function

  def enabled?
    ENV["STRIPE_SECRET_KEY"].present?
  end

  def amount_label
    format("$%.2f %s", AMOUNT_CENTS / 100.0, CURRENCY.upcase)
  end

  # Returns the Stripe-hosted page to send the patient to.
  def start_checkout(appointment, return_url:)
    session = Stripe::Checkout::Session.create(
      mode: "payment",
      # Cards settle immediately, so "completed" always means "paid".
      payment_method_types: [ "card" ],
      customer_email: appointment.patient.email,
      client_reference_id: appointment.id.to_s,
      metadata: { appointment_id: appointment.id },
      line_items: [ {
        quantity: 1,
        price_data: {
          currency: CURRENCY,
          unit_amount: AMOUNT_CENTS,
          product_data: {
            name: "Booking deposit",
            description: "#{appointment.practitioner.name}, #{appointment.starts_at.strftime('%a %b %-d at %-l:%M %p')}"
          }
        }
      } ],
      expires_at: CHECKOUT_WINDOW.from_now.to_i,
      success_url: "#{return_url}?checkout_session_id={CHECKOUT_SESSION_ID}",
      cancel_url: return_url
    )
    appointment.update_columns(stripe_checkout_session_id: session.id, stripe_checkout_url: session.url)
    session.url
  end

  # A finished checkout. Called by the webhook and when the patient returns
  # from Stripe, so it must be safe to run any number of times.
  def settle(session)
    return unless session.payment_status == "paid"

    appointment = Appointment.find_by(stripe_checkout_session_id: session.id)
    return if appointment&.confirm_deposit!(session.payment_intent)

    # The booking was cancelled, or its hold ran out and someone else took the
    # slot before the payment reached us. Give the money back.
    Stripe::Refund.create(
      { payment_intent: session.payment_intent },
      { idempotency_key: "deposit-refund-#{session.id}" }
    )
  end

  # A checkout that timed out without payment.
  def release(session)
    Appointment.where(stripe_checkout_session_id: session.id, status: "pending_payment")
      .update_all(status: "expired", updated_at: Time.current)
  end

  # The patient cancelled before paying: close the payment page too.
  def cancel_checkout(appointment)
    return unless enabled? && appointment.pending_payment? && appointment.stripe_checkout_session_id

    Stripe::Checkout::Session.expire(appointment.stripe_checkout_session_id)
  rescue Stripe::StripeError
    # Already closed or paid. A payment that slips through is refunded by settle.
  end
end

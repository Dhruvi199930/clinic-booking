class StripeWebhooksController < ApplicationController
  skip_before_action :require_login
  # Stripe can't send our CSRF token; the signature check below replaces it.
  skip_forgery_protection

  def create
    event = Stripe::Webhook.construct_event(
      request.raw_post, request.headers["Stripe-Signature"].to_s, ENV.fetch("STRIPE_WEBHOOK_SECRET")
    )
  rescue JSON::ParserError, Stripe::SignatureVerificationError
    head :bad_request
  else
    StripeEvent.process(event) do
      case event.type
      when "checkout.session.completed" then DepositPayments.settle(event.data.object)
      when "checkout.session.expired" then DepositPayments.release(event.data.object)
      end
    end
    head :ok
  end
end

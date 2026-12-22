require "test_helper"

class StripeWebhooksControllerTest < ActionDispatch::IntegrationTest
  SECRET = "whsec_test_secret".freeze

  setup do
    ENV["STRIPE_WEBHOOK_SECRET"] = SECRET
    @held = appointments(:ana_morning)
    @held.update_columns(status: "pending_payment", hold_expires_at: 20.minutes.from_now,
                         stripe_checkout_session_id: "cs_test_1")
  end

  teardown do
    ENV.delete("STRIPE_WEBHOOK_SECRET")
  end

  def paid_session(id = "cs_test_1")
    { id: id, object: "checkout.session", payment_status: "paid", payment_intent: "pi_test_1" }
  end

  def deliver(type, object, event_id: "evt_#{SecureRandom.hex(6)}", secret: SECRET)
    payload = { id: event_id, object: "event", type: type, data: { object: object } }.to_json
    timestamp = Time.now
    signature = Stripe::Webhook::Signature.compute_signature(timestamp, payload, secret)
    header = Stripe::Webhook::Signature.generate_header(timestamp, signature)

    post stripe_webhooks_path, params: payload,
      headers: { "Stripe-Signature" => header, "Content-Type" => "application/json" }
  end

  test "a paid checkout confirms the booking" do
    deliver "checkout.session.completed", paid_session

    assert_response :ok
    @held.reload
    assert @held.confirmed?
    assert @held.paid_at
    assert_equal "pi_test_1", @held.stripe_payment_intent_id
  end

  test "rejects a payload that isn't signed with our secret" do
    deliver "checkout.session.completed", paid_session, secret: "whsec_someone_else"

    assert_response :bad_request
    assert @held.reload.pending_payment?
  end

  test "the same event delivered twice is handled once" do
    2.times { deliver "checkout.session.completed", paid_session, event_id: "evt_repeat" }

    assert_response :ok
    assert_equal 1, StripeEvent.where(stripe_id: "evt_repeat").count
    assert @held.reload.confirmed?
  end

  test "a failure is not recorded, so Stripe's retry gets another go" do
    DepositPayments.stub(:settle, ->(_) { raise "database hiccup" }) do
      assert_raises(RuntimeError) { deliver "checkout.session.completed", paid_session, event_id: "evt_retry" }
    end
    assert_not StripeEvent.exists?(stripe_id: "evt_retry")

    deliver "checkout.session.completed", paid_session, event_id: "evt_retry"
    assert @held.reload.confirmed?
  end

  test "an expired checkout frees the slot" do
    deliver "checkout.session.expired", { id: "cs_test_1", object: "checkout.session", payment_status: "unpaid" }

    assert_equal "expired", @held.reload.status
    rival = Appointment.new(practitioner: @held.practitioner, patient: patients(:priya),
                            starts_at: @held.starts_at, duration_minutes: 30)
    assert rival.save, rival.errors.full_messages.to_sentence
  end

  test "a late payment still confirms if the slot is free" do
    @held.update_columns(status: "expired")

    deliver "checkout.session.completed", paid_session

    assert @held.reload.confirmed?
  end

  test "a late payment for a slot someone else took is refunded" do
    @held.update_columns(status: "expired")
    Appointment.create!(practitioner: @held.practitioner, patient: patients(:priya),
                        starts_at: @held.starts_at, duration_minutes: 30)
    refunds = []

    Stripe::Refund.stub(:create, ->(params, opts) { refunds << [ params, opts ] }) do
      deliver "checkout.session.completed", paid_session
    end

    assert_response :ok
    assert_equal "expired", @held.reload.status
    assert_equal [ [ { payment_intent: "pi_test_1" }, { idempotency_key: "deposit-refund-cs_test_1" } ] ], refunds
  end
end

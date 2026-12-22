require "test_helper"

module My
  class AppointmentsControllerTest < ActionDispatch::IntegrationTest
    setup do
      sign_in_as users(:sam_account)
    end

    test "shows only the patient's own appointments" do
      priyas = Appointment.create!(practitioner: practitioners(:ben), patient: patients(:priya),
        starts_at: appointments(:ana_morning).starts_at, duration_minutes: 30)

      get my_appointments_path

      assert_response :success
      assert_select "td", text: /Dr. Ana Reyes/
      assert_select "td", text: /#{priyas.practitioner.name}/, count: 0
    end

    test "books for themselves, with a reason" do
      starts_at = appointments(:ana_morning).ends_at + 1.hour

      assert_difference "patients(:sam).appointments.count", 1 do
        post my_appointments_path, params: { appointment: {
          practitioner_id: practitioners(:ana).id, starts_at: starts_at,
          duration_minutes: 30, reason: "Sore shoulder after a fall"
        } }
      end

      assert_redirected_to my_appointments_path
      assert_equal "Sore shoulder after a fall", patients(:sam).appointments.order(:created_at).last.reason
    end

    test "can't book a slot someone else has" do
      taken = appointments(:ana_morning)

      assert_no_difference "Appointment.count" do
        post my_appointments_path, params: { appointment: {
          practitioner_id: taken.practitioner_id, starts_at: taken.starts_at, duration_minutes: 30
        } }
      end

      assert_response :unprocessable_entity
    end

    test "can't cancel another patient's appointment" do
      priyas = Appointment.create!(practitioner: practitioners(:ben), patient: patients(:priya),
        starts_at: appointments(:ana_morning).starts_at, duration_minutes: 30)

      assert_no_difference "Appointment.count" do
        delete my_appointment_path(priyas)
      end

      assert_response :not_found
    end

    test "patients are kept out of the staff pages" do
      [ appointments_path, patients_path, practitioners_path ].each do |path|
        get path
        assert_redirected_to my_appointments_path
      end
    end

    test "staff don't use the patient pages" do
      delete session_path
      sign_in_as users(:desk)

      get my_appointments_path

      assert_redirected_to appointments_path
    end

    test "with deposits on, booking holds the slot and sends the patient to Stripe" do
      checkout = Struct.new(:id, :url).new("cs_test_new", "https://checkout.stripe.com/c/pay/cs_test_new")

      DepositPayments.stub(:enabled?, true) do
        Stripe::Checkout::Session.stub(:create, checkout) do
          post my_appointments_path, params: { appointment: {
            practitioner_id: practitioners(:ana).id,
            starts_at: appointments(:ana_morning).ends_at + 1.hour, duration_minutes: 30
          } }
        end
      end

      assert_redirected_to checkout.url
      booking = patients(:sam).appointments.order(:created_at).last
      assert booking.pending_payment?
      assert_equal "cs_test_new", booking.stripe_checkout_session_id
      assert_in_delta DepositPayments::HOLD.from_now, booking.hold_expires_at, 5.seconds
    end

    test "coming back from Stripe confirms the booking without waiting for the webhook" do
      booking = appointments(:ana_morning)
      booking.update_columns(status: "pending_payment", hold_expires_at: 20.minutes.from_now,
                             stripe_checkout_session_id: "cs_test_back")
      paid = Struct.new(:id, :payment_status, :payment_intent).new("cs_test_back", "paid", "pi_back")

      DepositPayments.stub(:enabled?, true) do
        Stripe::Checkout::Session.stub(:retrieve, paid) do
          get my_appointments_path(checkout_session_id: "cs_test_back")
        end
      end

      assert booking.reload.confirmed?
      assert_select ".notice", /deposit is paid/
    end
  end
end

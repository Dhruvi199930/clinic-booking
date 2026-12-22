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
  end
end

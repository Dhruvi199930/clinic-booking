require "test_helper"

class DemosControllerTest < ActionDispatch::IntegrationTest
  test "logs in as the demo front desk" do
    post demo_path(as: "staff")

    assert_redirected_to appointments_path
    follow_redirect!
    assert_response :success
  end

  test "logs in as the demo patient, creating the account if it's missing" do
    assert_difference "User.where(role: 'patient').count", 1 do
      post demo_path(as: "patient")
    end

    assert_redirected_to my_appointments_path
    assert User.find_by(email: Demo::PATIENT_EMAIL).patient.present?
  end

  test "tops the schedule up so the demo never looks empty" do
    Appointment.delete_all
    post demo_path(as: "staff")

    assert_operator Appointment.upcoming.count, :>=, Demo::MIN_UPCOMING
  end

  test "can be run again without duplicating anything" do
    Demo.ensure_ready!

    assert_no_difference [ "User.count", "Patient.count", "Practitioner.count", "Appointment.count" ] do
      Demo.ensure_ready!
    end
  end
end

require "test_helper"

class SignupsControllerTest < ActionDispatch::IntegrationTest
  test "a new patient signs up and is logged in" do
    assert_difference [ "User.count", "Patient.count" ], 1 do
      post signup_path, params: {
        user: { name: "Jo Park", email: "jo@example.com", password: "long enough" },
        browser_time_zone: "America/Toronto"
      }
    end

    assert_redirected_to my_appointments_path
    user = User.find_by(email: "jo@example.com")
    assert user.patient_account?
    assert_equal "jo@example.com", user.patient.email
    assert_equal "Eastern Time (US & Canada)", user.time_zone
  end

  test "a browser zone Rails names directly is used as is" do
    post signup_path, params: {
      user: { name: "Jo Park", email: "jo@example.com", password: "long enough" },
      browser_time_zone: "America/Halifax"
    }

    assert_equal "Atlantic Time (Canada)", User.find_by(email: "jo@example.com").time_zone
  end

  test "an unknown browser time zone falls back to the clinic's" do
    post signup_path, params: {
      user: { name: "Jo Park", email: "jo@example.com", password: "long enough" },
      browser_time_zone: "Not/AZone"
    }

    assert_equal "Pacific Time (US & Canada)", User.find_by(email: "jo@example.com").time_zone
  end

  test "can't claim a patient record the clinic already has" do
    assert_no_difference [ "User.count", "Patient.count" ] do
      post signup_path, params: { user: { name: "Priya", email: "priya@example.com", password: "long enough" } }
    end

    assert_response :unprocessable_entity
    assert_select ".errors", /already on file at the clinic/
  end

  test "passwords need at least 8 characters" do
    post signup_path, params: { user: { name: "Jo Park", email: "jo@example.com", password: "short" } }

    assert_response :unprocessable_entity
  end
end

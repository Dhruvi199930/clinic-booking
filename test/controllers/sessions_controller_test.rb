require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "pages need a login" do
    get appointments_path

    assert_redirected_to new_session_path
  end

  test "logs in with the right password" do
    sign_in_as users(:desk)

    assert_redirected_to appointments_path
    follow_redirect!
    assert_response :success
  end

  test "patients land on their own appointments" do
    sign_in_as users(:sam_account)

    assert_redirected_to my_appointments_path
  end

  test "an expired form sends you back instead of a blank error page" do
    ActionController::Base.allow_forgery_protection = true
    post session_path, params: { email: "desk@clinic.test", password: "password" }

    assert_redirected_to root_path
    assert_equal "That form had expired, so nothing was saved. Please try again.", flash[:alert]
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  test "wrong password" do
    sign_in_as users(:desk), password: "nope"

    assert_response 422
    assert_select ".errors", /Wrong email or password/
  end

  test "logs out" do
    sign_in_as users(:desk)
    delete session_path

    get appointments_path
    assert_redirected_to new_session_path
  end
end

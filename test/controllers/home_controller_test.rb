require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "visitors see the landing page with the demo logins" do
    get root_path

    assert_response :success
    assert_select "h1", /double-booking/
    assert_select ".creds", text: /desk@clinic.test/
    assert_select ".creds", text: /patient@clinic.test/
  end

  test "logged-in staff go straight to the schedule" do
    sign_in_as users(:desk)
    get root_path

    assert_redirected_to appointments_path
  end
end

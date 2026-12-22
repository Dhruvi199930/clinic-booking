ENV["RAILS_ENV"] ||= "test"
# Tests wipe and reload their database. Never let them follow DATABASE_URL,
# which points at production (it's in Infisical's Production environment),
# so they always use clinic_booking_test from config/database.yml.
ENV.delete("DATABASE_URL")
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    parallelize(workers: :number_of_processors)

    fixtures :all
  end
end

class ActionDispatch::IntegrationTest
  def sign_in_as(user, password: "password")
    post session_path, params: { email: user.email, password: password }
  end
end

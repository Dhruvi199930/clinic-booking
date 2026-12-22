# "Try the demo" buttons on the landing page. Each one logs into a shared
# sample account, so nobody has to type the credentials.
class DemosController < ApplicationController
  skip_before_action :require_login

  rate_limit to: 20, within: 1.minute, only: :create,
    with: -> { redirect_to root_path, alert: "Too many demo logins. Try again in a minute." }

  def create
    Demo.ensure_ready!
    email = params[:as] == "patient" ? Demo::PATIENT_EMAIL : Demo::STAFF_EMAIL
    user = User.find_by!(email: email)

    sign_in(user)
    redirect_to home_path_for(user), notice: "You're in the demo clinic as #{user.name}. Anyone can use this account, so things may change while you look around."
  end
end

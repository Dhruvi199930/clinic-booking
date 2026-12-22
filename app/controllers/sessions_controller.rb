class SessionsController < ApplicationController
  skip_before_action :require_login, only: %i[new create]

  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_session_path, alert: "Too many attempts. Try again in a few minutes." }

  def new
    redirect_to home_path_for(current_user) if current_user
  end

  def create
    user = User.authenticate_by(email: params[:email].to_s, password: params[:password].to_s)

    if user
      sign_in(user)
      redirect_to home_path_for(user)
    else
      flash.now[:alert] = "Wrong email or password."
      render :new, status: 422
    end
  end

  def destroy
    reset_session
    redirect_to root_path, notice: "Logged out."
  end
end

class ApplicationController < ActionController::Base
  before_action :require_login
  around_action :use_staff_time_zone

  helper_method :current_user

  # A form left open across a deploy or a long break carries an old token.
  # Send the person back to try again instead of showing a bare 422 page.
  rescue_from ActionController::InvalidAuthenticityToken do
    redirect_back fallback_location: root_path,
      alert: "That form had expired, so nothing was saved. Please try again."
  end

  private

  def current_user
    return if session[:user_id].blank?

    @current_user ||= User.find_by(id: session[:user_id])
  end

  def require_login
    redirect_to new_session_path, alert: "Please log in." unless current_user
  end

  def require_staff
    redirect_to my_appointments_path, alert: "That page is for clinic staff." unless current_user.staff?
  end

  def require_patient
    redirect_to appointments_path unless current_user.patient_account?
  end

  def sign_in(user)
    reset_session
    session[:user_id] = user.id
  end

  def home_path_for(user)
    user.staff? ? appointments_path : my_appointments_path
  end

  # Times are stored in UTC. Each person sees them in their own zone.
  def use_staff_time_zone(&)
    Time.use_zone(current_user&.time_zone || Time.zone, &)
  end
end

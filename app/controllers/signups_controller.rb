# Patients make their own account and book for themselves. Staff accounts are
# only created by the clinic.
class SignupsController < ApplicationController
  skip_before_action :require_login

  rate_limit to: 5, within: 10.minutes, only: :create,
    with: -> { redirect_to new_signup_path, alert: "Too many sign-ups from here. Try again later." }

  def new
    return redirect_to home_path_for(current_user) if current_user

    @user = User.new
  end

  def create
    @user = User.new(signup_params.merge(role: "patient", time_zone: zone_from_browser))
    @user.build_patient(name: @user.name, email: @user.email)

    if @user.save
      sign_in(@user)
      redirect_to my_appointments_path, notice: "Welcome, #{@user.name}. Your account is ready."
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def signup_params
    params.expect(user: [ :name, :email, :password ])
  end

  # The form sends the browser's IANA zone, e.g. "America/Toronto". Rails only
  # names one zone per region ("Eastern Time" is America/New_York), so when
  # there's no exact match, pick the named zone whose clocks agree in both
  # winter and summer. Unknown or missing zones fall back to the clinic's.
  def zone_from_browser
    browser = TZInfo::Timezone.get(params[:browser_time_zone].to_s)
    january = Time.utc(Time.current.year, 1, 15)
    july = Time.utc(Time.current.year, 7, 15)
    same_clocks = ->(zone) { [ january, july ].all? { |t| zone.tzinfo.observed_utc_offset(t) == browser.observed_utc_offset(t) } }

    zone = ActiveSupport::TimeZone.all.find { |z| z.tzinfo.identifier == browser.identifier } ||
           ActiveSupport::TimeZone.all.find(&same_clocks)
    zone&.name || "Pacific Time (US & Canada)"
  rescue TZInfo::InvalidTimezoneIdentifier
    "Pacific Time (US & Canada)"
  end
end

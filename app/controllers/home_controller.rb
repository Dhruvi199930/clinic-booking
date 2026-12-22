class HomeController < ApplicationController
  skip_before_action :require_login

  def show
    return redirect_to home_path_for(current_user) if current_user

    render layout: "landing"
  end
end

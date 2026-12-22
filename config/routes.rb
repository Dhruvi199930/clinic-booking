Rails.application.routes.draw do
  root "home#show"

  # Clinic staff
  resources :appointments, only: %i[index new create destroy]
  resources :practitioners, except: :destroy
  resources :patients, only: %i[index new create]

  # Patients booking for themselves
  namespace :my do
    resources :appointments, only: %i[index new create destroy]
  end

  # Stripe calls this; it's authenticated by the signature, not a login.
  post "stripe/webhooks" => "stripe_webhooks#create", as: :stripe_webhooks

  resource :signup, only: %i[new create]
  resource :demo, only: :create
  resource :session, only: %i[new create destroy]
  resource :account, only: %i[edit update]

  get "up" => "rails/health#show", as: :rails_health_check
end

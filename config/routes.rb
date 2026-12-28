Rails.application.routes.draw do
  root "home#show"

  get    "login",  to: "sessions#new"
  post   "login",  to: "sessions#create"
  delete "logout", to: "sessions#destroy"

  resources :subscriptions, only: %i[new create show destroy]

  resource :email_link, only: :create
  resource :password_reset, only: %i[new create]
  resource :password, only: %i[edit update]

  # Railway's health check: 200 if the app booted.
  get "up" => "rails/health#show", as: :rails_health_check
end

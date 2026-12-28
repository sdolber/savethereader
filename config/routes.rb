Rails.application.routes.draw do
  root "stories#index"

  get    "login",  to: "sessions#new"
  post   "login",  to: "sessions#create"
  delete "logout", to: "sessions#destroy"

  resources :subscriptions, only: %i[index new create update destroy] do
    resources :stories, only: :index
  end
  resources :groups, only: %i[create update destroy] do
    patch :reorder, on: :collection
  end
  resource :opml, only: %i[show create], controller: :opml

  resources :stories, only: :index
  resources :entry_reads, only: :create
  resource :catch_up, only: :create
  resource :unread_counts, only: :show

  resource :email_link, only: :create
  resource :password_reset, only: %i[new create]
  resource :password, only: %i[edit update]

  # Railway's health check: 200 if the app booted.
  get "up" => "rails/health#show", as: :rails_health_check
end

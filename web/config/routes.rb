Rails.application.routes.draw do
  root "projects#index"
  resource :authentication, only: %i[ new create destroy ], controller: "authentication" do
    resource :confirmation, only: %i[ new create ], module: :authentications
  end
  resources :access_codes, only: %i[ index new create destroy ] do
    get :current, on: :collection, defaults: { format: :json }
  end

  resources :webhooks, only: %i[ index new create destroy ]
  post "webhooks/:code", to: "webhook_intakes#create", as: :webhook_intake,
    constraints: { code: /wh_[A-Za-z0-9]+/ }, defaults: { format: :json }

  resource :onboarding, only: %i[ show update ]
  resource :profile, only: %i[ show edit update ] do
    resource :wallpaper, only: :update, module: :profiles
  end
  resources :favorites, only: :index
  resources :activities, only: :index
  resource :upcoming, only: :show, controller: "upcoming"
  resource :incoming, only: :show, controller: "incoming"
  resources :notifications, only: :index do
    resource :reading, only: %i[ create destroy ], module: :notifications
  end
  namespace :notifications do
    resource :bulk_reading, only: :create
  end
  resources :push_subscriptions, only: %i[ index create destroy ]
  resource :search, only: :show, controller: "searches" do
    resource :selection, only: :create, module: :searches
  end
  resources :users, only: [] do
    resource :avatar, only: %i[ show destroy ], module: :users
  end

  resources :tasks, only: :create, controller: "projects/tasks"
  resources :notes, only: :create, controller: "projects/notes"
  resources :posts, only: :create, controller: "projects/posts"

  namespace :composer do
    resource :task, only: :show
    resource :note, only: :show
    resource :post, only: :show
  end

  resources :projects do
    scope module: :projects do
      resource :dashboard, only: :show
      resource :avatar, only: %i[ show destroy ]
      resources :tasks do
        resources :subtasks, module: :tasks
        collection do
          get :inbox
          get :all
          get :completed
          resources :lists, as: :task_lists
        end
      end
      resources :notes
      resources :posts, only: %i[ index show create edit update destroy ]
      resources :people, only: :index
      resources :mentions, only: :index
      resources :records, only: [] do
        resources :messages, only: %i[ index create edit update destroy ]
        resource :favorite, only: %i[ create destroy ]
      end
      resources :memberships, only: %i[ update destroy ]
      resources :invitations, only: %i[ index new create destroy ]
      resource :following, only: %i[ create destroy ]
    end
  end

  get "invitations/:code", to: "invitation_acceptances#show", as: :invitation
  post "invitations/:code/acceptance", to: "invitation_acceptances#create", as: :invitation_acceptance

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  get "manifest" => "pwa#manifest", as: :pwa_manifest, defaults: { format: :json }
  get "service-worker" => "pwa#service_worker", as: :pwa_service_worker, defaults: { format: :js }
end

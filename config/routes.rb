# config/routes.rb

Rails.application.routes.draw do
  # User-wise training assignment routes (HOD only)
  resources :user_training_assignments, only: [ :index, :show, :edit, :update ], param: :employee_detail_id do
    collection do
      get :export_xlsx
    end
  end

  resources :trainings do
    member do
      patch :toggle_status
      get  :preview
      post :start_training
      post :update_progress
      post :complete_training
      get  :certificate
      get  :assessment
      post :submit_assessment
    end
    collection do
      get "monthly_certificate/:year/:month", to: "trainings#monthly_certificate", as: :monthly_certificate
      get :download_assessment_template
    end
  end

  resources :employee_trainings, only: [ :index, :show, :new, :create ]

  resources :employee_training_thematics, only: [ :index, :create, :destroy ]

  resources :employee_training_topics, only: [ :index, :create, :destroy ]

  resources :user_quizzes, only: [ :index, :create, :update, :destroy ] do
    collection do
      post :import
      get :export
      get :download_template
    end
  end

  resources :quizzes do
    collection do
      post :import
      get :export
      get :download_template
    end
  end

  resources :target_submissions do
    member do
      patch :approve
      patch :reject
    end
    collection do
      get :show
    end
  end

  resources :user_details do
    collection do
      get :get_activities
      post :bulk_create
      get :get_user_detail
      post :submit_achievements
      get :export
      post :import
      get :download_template
      post :bulk_upload
      get :quarterly_edit_all
      patch :update_quarterly_achievements
      get :test_sms
      get :clear_sms_tracking
      get :view_sms_logs
      get :export_department_activity_data
      get :submitted_achievements
    end
  end

  resources :departments do
    member do
      get :edit_data
      patch :update_employee_activity_data
      post :delete_user_activities  # Changed from delete to post for JSON data
      delete :delete_user_from_department  # New route for deleting user from specific department
    end
    collection do
      post :import
      get :export
      delete :delete_employee_activities
    end
    resources :activities, except: [ :show ]
  end

  # Custom route for updating employee activities
  post "departments/update_employee_activities", to: "departments#update_employee_activities"

  # Custom route for deleting individual activities
  delete "departments/delete_activity/:activity_id", to: "departments#delete_activity"

  # Test route to verify routing is working
  get "departments/test_route", to: "departments#test_route"
  # This makes the employee list the home page.

  resources :employee_details do
    collection do
      get :export_xlsx
      get :export_quarterly_xlsx  # Export quarterly L1 L2 data
      post :import
      get "l1"
      get "l2"  # ➤ this is your sidebar L1 view
    end
     member do
      patch :approve
      patch :return
      patch :l2_approve  # L2 approve
      patch :l2_return
      patch :edit_l1  # Edit L1 remarks and percentage
      patch :edit_l2  # Edit L2 remarks and percentage
      get :show_l2  # This maps to /employee_details/:id/show_l2
    end
  end

  devise_for :users, controllers: {
    sessions: "users/sessions",
    registrations: "users/registrations",
    passwords: "users/passwords"
  }
  # Add a specific route for the dashboard
  root to: "home#dashboard"  # 👈 now root goes to dashboard
  get "dashboard", to: "home#dashboard"
  get "dashboard/export_xlsx", to: "home#export_dashboard_xlsx", as: :export_dashboard_xlsx
  get "dashboard/export_section_xlsx/:section", to: "home#export_dashboard_section_xlsx", as: :export_dashboard_section_xlsx
  get "l1_pulse_360", to: "home#l1_pulse_360"
  patch "l1_pulse_360/save", to: "home#save_l1_pulse_360", as: :save_l1_pulse_360


  # Settings routes
  get "settings", to: "settings#show"
  patch "settings", to: "settings#update"
  patch "settings/password", to: "settings#update_password"

  # Keep your other routes
  devise_scope :user do
    delete "/users/sign_out", to: "devise/sessions#destroy"
    # ESS → IT Tools (Guest House / Help Desk / Training) signed one-click login
    get "/users/sign_in/:employee_code", to: "users/sessions#employee_code_sign_in", as: :employee_code_user_session
  end


  resources :help_desk_tickets, path: "help-desk", only: [ :index, :create ] do
  collection do
    get "assigned", action: :assigned_queue, as: :assigned_queue
  end

  member do
    patch :respond
    patch :finalize_resolution
  end
end

resources :help_desk_reports, path: "helpdesk-report", only: [ :index ]
resources :help_desk_question_masters, path: "helpdesk-question-master", except: [ :show, :new ] do
  collection { post :import }
end
resources :helpdesk_escalation_matrices, path: "helpdesk-escalation-matrix", except: [ :show, :new ]

resources :guest_houses, path: "guest-house-master", except: [ :new, :edit ]
  resources :guest_house_facilities, path: "guest-house-facilities", only: [ :create, :update, :destroy ]
  resources :guest_house_notifications, path: "guest-house-notifications", only: :index do
    member do
      patch :open
    end
    collection do
      patch :mark_all_read
    end
  end
  resources :guest_house_booking_guests, path: "guest-house-occupants", only: [] do
    member do
      patch :accept
      patch :reject
      patch :check_in
      patch :check_out
      patch :generate_bill
      get :bill
      get :receipt
      patch :upload_payment
    end
  end
  # Guest houses of partner companies (separate portals on other servers)
  get "guest-house/partners/:code", to: "guest_house_partner_links#show", as: :guest_house_partner
  post "partner-sign-in", to: "partner_sessions#create", as: :partner_sign_in
  post "partner-bookings", to: "partner_bookings#index", as: :partner_bookings

  resources :guest_house_bookings, path: "guest-house", only: [ :index, :create, :show, :destroy ] do
    collection do
      get :admin, path: "admin-bookings", as: :admin
      get :records, path: "booking-records", as: :records
    end
    member do
      patch :accept
      patch :reject
      patch :cancel
      patch :check_in
      patch :checkout
      patch :submit_complaint
      patch :submit_feedback
      patch :generate_payment
      patch :upload_payment
      get :receipt
    end
  end

end

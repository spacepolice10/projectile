module ProjectAuthorization
  extend ActiveSupport::Concern

  included do
    helper_method :current_project_membership
  end

  private
    def current_project_membership
      return @current_project_membership if defined?(@current_project_membership)

      @current_project_membership = @project.project_memberships.find_by(user: Current.user)
    end

    def require_project_member
      raise ActiveRecord::RecordNotFound unless current_project_membership
    end

    def require_project_update
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_update_project?
    end

    def require_project_destroy
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_destroy_project?
    end

    def require_record_create
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_create_record?
    end

    def require_record_update
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_update_record?(@record)
    end

    def require_record_destroy
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_destroy_record?(@record)
    end

    def require_message_create
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_create_message?(@record)
    end

    def require_message_update
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_update_message?(@message)
    end

    def require_message_destroy
      raise ActiveRecord::RecordNotFound unless current_project_membership&.allowed_destroy_message?(@message)
    end
end

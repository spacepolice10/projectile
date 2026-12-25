module Projects::TaskWorkspace
  extend ActiveSupport::Concern

  private
    def set_task_counts
      @inbox_count = @project.records.open_tasks.count
      @favorites_count = @project.records.tasks.joins(:favorites).where(favorites: { user_id: Current.user.id }).count
      @completed_count = @project.records.completed_tasks.count
      @all_count = @inbox_count + @completed_count
    end

    def render_task_list_view(scope:, active_list:, heading:, next_path:, show_composer: true, empty_message: "No tasks yet.")
      @active_list = active_list
      @heading = heading
      @show_composer = show_composer
      @next_path = next_path
      @empty_message = empty_message
      @collection_id = helpers.dom_id(@project, :"#{active_list}_tasks")
      @empty_id = "#{@collection_id}-empty"

      set_record_page scope
      ActiveRecord::Associations::Preloader.new(records: @page.records.map(&:recordable), associations: :rich_text_note).call unless request.format.json?
      set_task_counts unless request.format.json? || (request.format.turbo_stream? && params[:page].present?)

      respond_to do |format|
        format.turbo_stream { render "projects/tasks/page" } if params[:page].present?
        format.html { render "projects/tasks/list" }
        format.json { render "projects/tasks/index" }
      end
    end
end

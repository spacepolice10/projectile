class UpcomingController < ApplicationController
  def show
    range = Date.current..(Date.current + 5.days)
    @records = Current.user.records
      .where(recordable_type: "Task", project_id: Project.joined_by(Current.user).select(:id))
      .joins("INNER JOIN tasks ON records.recordable_id = tasks.id")
      .where(tasks: { completed: false, deadline: range })
      .order("tasks.deadline ASC", "records.id ASC")
      .preload(:project, :favorites, user: :avatar_attachment, recordable: :rich_text_body)

    unless request.format.json?
      @memberships = Current.user.project_memberships
        .where(project_id: @records.map(&:project_id).uniq)
        .index_by(&:project_id)
    end
  end
end

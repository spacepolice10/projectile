class UpcomingController < ApplicationController
  def show
    range = Date.current..(Date.current + 5.days)
    @records = Record
      .where(recordable_type: "Task", project_id: Project.joined_by(Current.user).select(:id))
      .joins("INNER JOIN tasks ON records.recordable_id = tasks.id")
      .where(tasks: { completed: false, deadline: range })
      .where("records.user_id = :user_id OR tasks.assignee_id = :user_id", user_id: Current.user.id)
      .order("tasks.deadline ASC", "records.id ASC")
      .preload(:project, :favorites, user: :avatar_attachment, recordable: [ :rich_text_body, { assignee: :avatar_attachment } ])

    unless request.format.json?
      records = @records.to_a
      @memberships = Current.user.project_memberships
        .where(project_id: records.map(&:project_id).uniq)
        .index_by(&:project_id)
      @message_counts = Message.where(discussable: records).group(:discussable_id).count
    end
  end
end

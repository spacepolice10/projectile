class WebhookIntakesController < ApplicationController
  allow_unauthenticated_access
  skip_forgery_protection

  rate_limit to: 60, within: 1.minute, only: :create, with: -> { head :too_many_requests }

  def create
    webhook = Webhook.authenticate(params[:code])
    return head :not_found unless webhook
    return head :forbidden unless webhook.allowed_create_record?

    intake = params.permit(:type, :body)
    record = webhook.create_record!(type: intake[:type], body: intake[:body])
    location = record.task? ? project_task_url(record.project, record) : project_note_url(record.project, record)
    response.set_header("Location", location)
    render json: { id: record.id, project_id: record.project_id, type: record.recordable_type.downcase }, status: :created
  rescue ActiveRecord::RecordInvalid => e
    render json: { errors: e.record.errors.to_hash }, status: :unprocessable_entity
  end
end

require "test_helper"

class MentionWorkflowsTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @owner.update!(name: "Alex")
    @member = users(:two)
    @member.update!(name: "Sam")
    @outsider = User.create!(email_address: "outsider@example.com", name: "Jordan", onboarding_finished_at: Time.current)
    @project = @owner.projects.create!(name: "Launch")
    @membership = @project.project_memberships.create!(user: @member, role: :contributor)
    @record = @project.records.create!(user: @owner, recordable: Task.new(body: "Ship mentions"))
    @discussion_path = project_record_messages_path(@project, @record)
  end

  test "project members mention each other in discussions and see them in Incoming" do
    get incoming_path
    assert_redirected_to new_authentication_path

    get incoming_path, headers: { "Accept" => "application/json" }
    assert_response :unauthorized

    sign_in_as @outsider
    get project_mentions_path(@project)
    assert_response :not_found

    sign_in_as @owner
    get project_mentions_path(@project)
    assert_response :success
    assert_select "lexxy-prompt-item[search='Alex'][sgid=?]", @owner.attachable_sgid
    assert_select "lexxy-prompt-item[search='Sam'][sgid=?]", @member.attachable_sgid
    assert_select "lexxy-prompt-item[search='Jordan']", count: 0

    get project_mentions_path(@project), headers: { "Accept" => "application/json" }
    assert_response :success
    mention_candidates = JSON.parse(response.body)
    assert_equal [ "Alex", "Sam" ], mention_candidates.map { |u| u["name"] }
    assert mention_candidates.all? { |u| u["sgid"].present? && !u.key?("email_address") }

    body_html = <<~HTML
      <p>
        Hey #{mention_tag(@member)} and #{mention_tag(@member)},
        cc #{mention_tag(@owner)} and #{mention_tag(@outsider)} please check this.
      </p>
    HTML

    perform_enqueued_jobs(only: NotifyRecipientsJob) do
      post @discussion_path, params: { message: { body: body_html } }
    end
    assert_redirected_to @discussion_path
    message = @record.messages.sole

    assert_equal [ @member.id ], message.mentions.pluck(:mentionee_id)

    sign_in_as @outsider
    get incoming_path, headers: { "Accept" => "application/json" }
    assert_response :success
    assert_equal [], JSON.parse(response.body)

    sign_in_as @member
    get incoming_path
    assert_response :success
    assert_select "nav.tabbar a[href=?][data-tray-dialog='true'][data-tray-dialog-label='Incoming']", incoming_path
    assert_select "#tray_dialog turbo-frame#tray_dialog_wrap"
    assert_select "#incoming li", count: 1
    assert_select "#incoming li", text: /Alex mentioned you in Ship mentions/
    assert_select "#incoming_badge", text: "1"

    get incoming_path, headers: { "Turbo-Frame" => "tray_dialog_wrap" }
    assert_response :success
    assert_select "turbo-frame#tray_dialog_wrap header.tray-dialog-header h2", text: "Incoming"
    assert_select "turbo-frame#tray_dialog_wrap #incoming li", count: 1

    get incoming_path, headers: { "Accept" => "application/json" }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 1, payload.size
    item = payload.first
    assert_equal "mention", item["source_type"]
    assert_equal false, item["read"]
    assert_equal @project.id, item.dig("project", "id")
    assert_equal "Alex", item.dig("creator", "name")
    assert_not item["creator"].key?("email_address")
    assert_equal message.id, item.dig("message", "id")
    assert_includes item.dig("message", "body"), "@Sam"
    assert_not_includes item.dig("message", "body"), @member.email_address

    sign_in_as @owner
    perform_enqueued_jobs(only: NotifyRecipientsJob) do
      patch project_record_message_path(@project, @record, message), params: { message: { body: "<p>Never mind</p>" } }
    end
    assert_redirected_to @discussion_path
    assert_empty message.reload.mentions
    assert_empty @member.notifications

    perform_enqueued_jobs(only: NotifyRecipientsJob) do
      patch project_record_message_path(@project, @record, message), params: { message: { body: "<p>Back to #{mention_tag(@member)}</p>" } }
    end
    assert_redirected_to @discussion_path
    assert_equal [ @member.id ], message.reload.mentions.pluck(:mentionee_id)
    assert_equal 1, @member.notifications.count

    @membership.destroy!
    sign_in_as @member
    get incoming_path, headers: { "Accept" => "application/json" }
    assert_response :success
    assert_equal [], JSON.parse(response.body)

    sign_in_as @owner
    delete project_record_message_path(@project, @record, message)
    assert_redirected_to @discussion_path
    assert_equal 0, Mention.count
    assert_equal 0, Notification.count
  end

  private
    def mention_tag(user)
      %(<action-text-attachment sgid="#{user.attachable_sgid}" content-type="application/vnd.actiontext.mention"></action-text-attachment>)
    end
end

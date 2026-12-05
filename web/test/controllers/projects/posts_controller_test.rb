require "test_helper"

class Projects::PostsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @owner = users(:one)
    @member = users(:two)
    @project = Project.create!(name: "Projectile", user: @owner, visibility: :public)
    sign_in_as @owner
  end

  test "publishes posts on the dashboard via turbo stream with discussion and delete" do
    get project_path(@project)
    assert_response :success
    assert_select "form.post-composer[action=?]", project_posts_path(@project)
    assert_select "#posts-empty", text: "No updates yet."

    assert_no_difference [ "Record.count", "Post.count" ] do
      post project_posts_path(@project), params: { post: { body: "<p>   </p>" } }, as: :turbo_stream
      assert_response :unprocessable_entity
    end

    assert_difference [ "Record.count", "Post.count" ], 1 do
      post project_posts_path(@project), params: { post: { body: "<p>Launch update</p>" } }, as: :turbo_stream
    end

    record = @project.records.posts.sole
    assert_response :success
    assert_equal Mime[:turbo_stream].to_s, response.media_type
    assert_select "turbo-stream[action='prepend'][target='posts']" do
      assert_select "li##{dom_id(record)}[data-list-item].post-card" do
        assert_select ".post-body p", text: "Launch update"
        assert_select "a.post-discussion[href=?][aria-label='Discussion']", project_record_messages_path(@project, record)
        assert_select "turbo-frame##{dom_id(record, :favorite)}"
      end
    end
    assert_select "turbo-stream[action='remove'][target='posts-empty']"

    post project_record_messages_path(@project, record), params: { message: { body: "<p>Nice!</p>" } }
    get project_path(@project)
    assert_select "a.post-discussion[href=?][aria-label='Discussion, 1'] .post-discussion-count", project_record_messages_path(@project, record), text: "1"

    assert_difference [ "Record.count", "Post.count" ], -1 do
      delete project_post_path(@project, record), as: :turbo_stream
    end
    assert_response :success
    assert_select "turbo-stream[action='remove'][target=?]", dom_id(record)
  end

  test "enforces role permissions and project boundaries for posts" do
    record = @project.records.create!(user: @owner, recordable: Post.new(body: "<p>Owner update</p>"))
    membership = @project.project_memberships.create!(user: @member, role: :follower)

    sign_in_as @member
    get project_path(@project)
    assert_response :success
    assert_select "form.post-composer", count: 0
    assert_select "li##{dom_id(record)} .post-body p", text: "Owner update"

    assert_no_difference [ "Record.count", "Post.count" ] do
      post project_posts_path(@project), params: { post: { body: "<p>Forbidden</p>" } }, as: :turbo_stream
      assert_response :forbidden
    end

    delete project_post_path(@project, record), as: :turbo_stream
    assert_response :forbidden

    membership.update!(role: :contributor)
    assert_difference [ "Record.count", "Post.count" ], 1 do
      post project_posts_path(@project), params: { post: { body: "<p>Contributor post</p>" } }, as: :json
      assert_response :created
    end
    contributor_record = @project.records.posts.find_by!(user: @member)

    delete project_post_path(@project, record), as: :json
    assert_response :forbidden

    delete project_post_path(@project, contributor_record), as: :json
    assert_response :no_content

    other_project = Project.create!(name: "Other", user: @owner)
    sign_in_as @owner
    delete project_post_path(other_project, record), as: :turbo_stream
    assert_response :not_found
  end
end

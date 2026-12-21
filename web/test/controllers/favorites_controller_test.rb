require "test_helper"

class FavoritesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @other = users(:two)
    @project = @user.projects.create!(name: "My project")
    @task = @project.records.create!(user: @user, recordable: Task.new(body: "Favorite task"))
  end

  test "requires authentication" do
    get favorites_path
    assert_redirected_to new_authentication_path
  end

  test "lists only current user's favorites across joined projects in reverse favorite order" do
    shared = @other.projects.create!(name: "Shared project", visibility: :public)
    shared.project_memberships.create!(user: @user, role: :follower)
    note = shared.records.create!(user: @other, recordable: Note.new(body: "Favorite note"))
    post = shared.records.create!(user: @other, recordable: Post.new(body: "Favorite post"))
    other_task = shared.records.create!(user: @other, recordable: Task.new(body: "Other favorite"))
    plain_task = @project.records.create!(user: @user, recordable: Task.new(body: "Not a favorite"))

    @task.favorites.create!(user: @user, created_at: 3.days.ago)
    note.favorites.create!(user: @user, created_at: 2.days.ago)
    post.favorites.create!(user: @user, created_at: 1.day.ago)
    other_task.favorites.create!(user: @other)

    sign_in_as @user
    get favorites_path
    assert_response :success
    assert_select ".project-layout[data-mobile-view='content']"
    assert_select ".project-sidebar > nav.tabbar a[href=?][aria-current='page']", favorites_path
    assert_select "#favorites > li", count: 3
    assert_select "#favorites > li:nth-child(1)[id=?] a[href=?]", dom_id(post), project_record_messages_path(shared, post)
    assert_select "#favorites > li:nth-child(1) .post-delete-form", count: 0
    assert_select "#favorites > li:nth-child(2)[id=?] a[href=?]", dom_id(note), project_note_path(shared, note)
    assert_select "#favorites > li:nth-child(3)[id=?] a[href=?]", dom_id(@task), project_task_path(@project, @task)
    assert_select "#favorites > li[id=?]", dom_id(other_task), count: 0
    assert_select "#favorites > li[id=?]", dom_id(plain_task), count: 0

    shared.project_memberships.find_by!(user: @user).destroy!
    get favorites_path
    assert_response :success
    assert_select "#favorites > li", count: 1
    assert_select "#favorites", text: /Favorite task/
    assert_select "#favorites", text: /Favorite note/, count: 0
  end

  test "shows an empty list and keeps unfavorited records in place to be refavorited" do
    sign_in_as @user
    get favorites_path
    assert_response :success
    assert_select "#favorites > li", count: 0
    assert_select "#favorites-empty", text: "No favorites yet."

    @task.favorites.create!(user: @user)
    get favorites_path
    assert_select "#favorites > li[id=?] button[aria-label='Remove from favorites']", dom_id(@task), count: 1

    delete project_record_favorite_path(@project, @task), as: :turbo_stream
    assert_response :success
    assert_select "turbo-stream[action='replace'][targets=?]", "##{dom_id(@task, :favorite)}"
    assert_select "turbo-stream[action='remove'][target=?]", dom_id(@task), count: 0

    get favorites_path
    assert_select "#favorites > li", count: 0
  end

  test "returns favorites over JSON with canonical URLs and without leaking emails" do
    get favorites_path, headers: { "Accept" => "application/json" }
    assert_response :unauthorized

    shared = @other.projects.create!(name: "Shared project", visibility: :public)
    membership = shared.project_memberships.create!(user: @user, role: :follower)
    note = shared.records.create!(user: @other, recordable: Note.new(body: "Favorite note"))
    post_record = shared.records.create!(user: @other, recordable: Post.new(body: "Favorite post"))

    @task.favorites.create!(user: @user, created_at: 3.days.ago)
    note.favorites.create!(user: @user, created_at: 2.days.ago)
    post_record.favorites.create!(user: @user, created_at: 1.day.ago)

    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{@user.access_codes.create!.code}" }
    get favorites_path, headers: headers
    assert_response :ok
    items = response.parsed_body
    assert_equal [ post_record.id, note.id, @task.id ], items.pluck("id")
    assert_equal %w[ post note task ], items.pluck("type")
    assert_equal project_post_url(shared, post_record), items[0]["url"]
    assert_equal project_note_url(shared, note), items[1]["url"]
    assert_equal project_task_url(@project, @task), items[2]["url"]
    assert_equal "Favorite note", items[1]["body"]
    assert_predicate items[1]["body_html"], :present?
    assert_nil items[0].dig("user", "email_address")

    membership.destroy!
    get favorites_path, headers: headers
    assert_response :ok
    assert_equal [ @task.id ], response.parsed_body.pluck("id")
  end
end

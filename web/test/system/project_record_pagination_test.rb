require "test_helper"
require "action_dispatch/system_test_case"

class ProjectRecordPaginationTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "scrolling loads older dashboard posts, tasks, and notes without leaving the list" do
    owner = users(:one)
    project = owner.projects.create!(name: "Paged workspace")

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    {
      "posts" => [ Post, project_dashboard_path(project) ],
      dom_id(project, :inbox_tasks) => [ Task, project_tasks_path(project) ],
      "notes" => [ Note, project_notes_path(project) ]
    }.each do |list_id, (type, path)|
      records = Array.new(type == Post ? 46 : 16) do |index|
        project.records.create!(user: owner, recordable: type.new(body: "#{type} #{index}"))
      end
      records.first.messages.create!(user: owner, body: "Older post discussion") if type == Post

      visit path
      assert_selector "##{list_id} > li", count: 15
      assert_no_selector "#record_#{records.first.id}"
      link = find_link("Load more…")
      next_page = link[:href]
      assert_operator page.evaluate_script("arguments[0].getBoundingClientRect().top - window.innerHeight", link), :>, 0
      scroll_to link

      if type == Post
        assert_selector "#posts > li", count: 45
        scroll_to find_link("Load more…", href: project_posts_path(project, page: 3))
      end

      assert_selector "##{list_id} > li", count: records.size
      assert_selector "##{list_id} > li:last-child#record_#{records.first.id}"
      assert_selector "#record_#{records.first.id} .post-discussion-count", text: "1" if type == Post
      assert_no_link "Load more…"
      assert_current_path path

      visit next_page
      assert_selector "##{list_id} > li", count: [ records.size - 15, 30 ].min
    end
  end
end

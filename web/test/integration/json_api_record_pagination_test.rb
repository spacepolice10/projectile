require "test_helper"

class JsonApiRecordPaginationTest < ActionDispatch::IntegrationTest
  test "a project member follows collection links and loses access to saved pages when removed" do
    owner = users(:one)
    member = users(:two)
    project = owner.projects.create!(name: "Private backlog", visibility: :private)
    membership = project.project_memberships.create!(user: member, role: :viewer)
    headers = { "Accept" => "application/json", "Authorization" => "Bearer #{member.access_codes.create!.code}" }
    saved_links = []

    { Task => project_tasks_path(project), Note => project_notes_path(project), Post => project_posts_path(project) }.each do |type, path|
      created_at = 1.day.ago
      records = Array.new(46) do |index|
        project.records.create!(user: owner, created_at: created_at, recordable: type.new(body: "#{type} #{index}"))
      end
      owner.ensure_personal_project!.records.create!(user: owner, recordable: type.new(body: "Another project's record"))
      ids = records.reverse.map(&:id)
      get path, headers: headers

      [ ids.take(15), ids.drop(15).take(30), ids.last(1) ].each_with_index do |expected, index|
        assert_response :ok
        assert_equal expected, response.parsed_body.pluck("id")
        assert_equal "46", response.headers["X-Total-Count"]
        assert_nil response.parsed_body.first.dig("user", "email_address")

        if index < 2
          next_url = response.headers["Link"]&.match(/<([^>]+)>; rel="next"/)&.captures&.first
          assert next_url, "Expected a next page for #{path}"
          saved_links << next_url
          get next_url, headers: headers
        else
          assert_nil response.headers["Link"]
        end
      end
    end

    membership.destroy!
    saved_links.each do |url|
      get url, headers: headers
      assert_response :not_found
      assert_nil response.headers["Link"]
    end
  end
end

require "test_helper"

class ControllerFoundationsTest < ActionDispatch::IntegrationTest
  class ProbeController < ApplicationController
    allow_unauthenticated_access
    include ReturnToPath

    return_to_from :param, :referer, only: :show

    def show
      render json: {
        timezone: Time.zone.tzinfo.name,
        variant: request.variant.to_a,
        return_to: @return_to
      }
    end

    def cacheable
      fresh_when etag: "probe", template: false
      render plain: "probe" unless performed?
    end
  end

  with_routing do |routes|
    routes.draw do
      get "probe" => "controller_foundations_test/probe#show"
      get "cacheable" => "controller_foundations_test/probe#cacheable"
    end
  end

  setup { host! "test.host" }

  test "uses the timezone cookie and restores the zone after the request" do
    original_zone = Time.zone
    cookies[:timezone] = "Asia/Ho_Chi_Minh"

    get "/probe"

    assert_equal "Asia/Ho_Chi_Minh", response.parsed_body["timezone"]
    assert_equal original_zone, Time.zone
  end

  test "invalid timezone falls back to the application default" do
    cookies[:timezone] = "Not/A/Timezone"

    get "/probe"

    assert_equal Time.zone_default.tzinfo.name, response.parsed_body["timezone"]
  end

  test "mobile user agents select the mobile variant" do
    get "/probe", headers: { "User-Agent" => "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0) Mobile" }

    assert_equal [ "mobile" ], response.parsed_body["variant"]
  end

  test "desktop requests have no mobile variant" do
    get "/probe"

    assert_empty response.parsed_body["variant"]
  end

  test "return path prefers a valid parameter over the referer" do
    get "/probe", params: { return_to: "/projects?sort=name" },
      headers: { "Referer" => "http://test.host/fallback" }

    assert_equal "/projects?sort=name", response.parsed_body["return_to"]
  end

  test "return path falls back to the same-origin referer" do
    get "/probe", params: { return_to: "https://evil.example/" },
      headers: { "Referer" => "http://test.host/projects?sort=name" }

    assert_equal "/projects?sort=name", response.parsed_body["return_to"]
  end

  test "rejects external, ambiguous and cross-origin return paths" do
    [
      "//evil.example/path",
      "//test.host/path",
      "http://test.host//evil.example/path",
      "https://test.host/path",
      "http://test.host:8080/path",
      "/%5cevil.example",
      "javascript:alert(1)"
    ].each do |path|
      get "/probe", params: { return_to: path }
      assert_nil response.parsed_body["return_to"], path
    end
  end

  test "timezone changes the conditional response etag" do
    cookies[:timezone] = "America/New_York"
    get "/cacheable"
    original_etag = response.headers.fetch("ETag")

    conditional_headers = { "If-None-Match" => original_etag }
    get "/cacheable", headers: conditional_headers
    assert_response :not_modified

    cookies[:timezone] = "America/Los_Angeles"
    get "/cacheable", headers: conditional_headers
    assert_response :success
    assert_not_equal original_etag, response.headers.fetch("ETag")
  end
end

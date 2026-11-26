require "test_helper"

class ControllerFoundationsTest < ActionController::TestCase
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

  tests ProbeController

  setup do
    @routes = ActionDispatch::Routing::RouteSet.new
    @routes.draw do
      get "probe" => "controller_foundations_test/probe#show"
      get "cacheable" => "controller_foundations_test/probe#cacheable"
    end
    @request.host = "test.host"
  end

  test "uses the timezone cookie and restores the zone after the request" do
    original_zone = Time.zone
    cookies[:timezone] = "Asia/Ho_Chi_Minh"

    get :show

    assert_equal "Asia/Ho_Chi_Minh", response.parsed_body["timezone"]
    assert_equal original_zone, Time.zone
  end

  test "invalid timezone falls back to the application default" do
    cookies[:timezone] = "Not/A/Timezone"

    get :show

    assert_equal Time.zone_default.tzinfo.name, response.parsed_body["timezone"]
  end

  test "mobile user agents select the mobile variant" do
    @request.env["HTTP_USER_AGENT"] = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0) Mobile"

    get :show

    assert_equal [ "mobile" ], response.parsed_body["variant"]
  end

  test "desktop requests have no mobile variant" do
    get :show

    assert_empty response.parsed_body["variant"]
  end

  test "return path prefers a valid parameter over the referer" do
    @request.env["HTTP_REFERER"] = "http://test.host/fallback"

    get :show, params: { return_to: "/projects?sort=name" }

    assert_equal "/projects?sort=name", response.parsed_body["return_to"]
  end

  test "return path falls back to the same-origin referer" do
    @request.env["HTTP_REFERER"] = "http://test.host/projects?sort=name"

    get :show, params: { return_to: "https://evil.example/" }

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
      get :show, params: { return_to: path }
      assert_nil response.parsed_body["return_to"], path
    end
  end

  test "timezone changes the conditional response etag" do
    cookies[:timezone] = "America/New_York"
    get :cacheable
    original_etag = response.headers.fetch("ETag")

    @request.headers["If-None-Match"] = original_etag
    get :cacheable
    assert_response :not_modified

    cookies[:timezone] = "America/Los_Angeles"
    get :cacheable
    assert_response :success
    assert_not_equal original_etag, response.headers.fetch("ETag")
  end
end

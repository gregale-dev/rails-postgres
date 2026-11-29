require "test_helper"

class NotesApiTest < ActionDispatch::IntegrationTest
  setup { ActionController::Base.allow_forgery_protection = true }
  teardown { ActionController::Base.allow_forgery_protection = false }

  test "health check answers without the database" do
    get "/up"
    assert_response :success
  end

  test "JSON clients create notes without a CSRF token" do
    post "/notes.json", params: { body: "from curl" }, as: :json
    assert_response :created
    assert_equal "from curl", response.parsed_body["body"]
  end

  test "JSON create rejects a blank note" do
    post "/notes.json", params: { body: " " }, as: :json
    assert_response :unprocessable_entity
  end

  test "JSON list is newest first and capped at 50" do
    Note.delete_all
    55.times { |i| Note.create!(body: "n#{i}", created_at: i.minutes.from_now) }
    get "/notes.json"
    notes = response.parsed_body
    assert_equal 50, notes.size
    assert_equal "n54", notes.first["body"]
  end

  test "a form post to the .json URL still needs the CSRF token" do
    assert_no_difference("Note.count") do
      post "/notes.json", params: { note: { body: "forged" } }
    end
    assert_response :unprocessable_entity
  end

  test "HTML forms still need the CSRF token" do
    assert_no_difference("Note.count") do
      post "/notes", params: { note: { body: "forged" } }
    end
    assert_response :unprocessable_entity
  end
end

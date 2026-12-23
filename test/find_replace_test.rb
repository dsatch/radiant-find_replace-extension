require "test_helper"

class FindReplaceTest < ActionDispatch::IntegrationTest
  ALL = RadiantFindReplace::Search::PLACES.map(&:name)

  setup do
    @home = page("Home", body: "Welcome to the Old Name site")
    @about = page("About", parent: @home, body: "The Old Name began. old name, Old Name.", sidebar: "50% off (a.b)")
    @about.fields.create!(name: "Description", content: "About Old Name")
    @plain = page("Plain", parent: @home, body: "Nothing here")
    @layout = Layout.create!(name: "Main", content: "<title>Old Name</title>")
    @snippet = Snippet.create!(name: "footer", content: "Old Name 2026")
    @css = page("site.css", parent: @home, slug: "site.css", class_name: "StylesheetPage", body: "/* Old Name */")
  end

  def places(*names) = names.to_h { ["include_#{_1}", "on"] }
  def contents = %w[page_part_contents page_field_contents layout_contents snippet_contents]
  def find(query, *names, **options) = get("/admin/search", params: { query: }.merge(places(*names), options))
  def replace(query, with, results, *names, **options)
    post "/admin/search", params: { query:, replace: with, results: results.map { key(_1) } }.merge(places(*names), options)
  end

  def key(record) = "#{record.is_a?(Page) ? 'page' : record.class.name.downcase}_#{record.id}"
  def found = css_select("#results tbody tr").to_h { |row| [row["id"], row.css("td").last.text.strip] }
  def body(page, part = "body") = page.parts.reload.find_by(name: part).content

  test "for administrators and designers" do
    get "/admin/search"
    assert_redirected_to "/admin/login"
    admin_sign_in("editor", admin: false)
    get "/admin/search"
    assert_redirected_to "/admin/pages"
    assert_no_changes(-> { body(@home) }) { replace("Old Name", "New", [@home], *contents) }
    admin_sign_in("designer", designer: true)
    get "/admin/search"
    assert_response :success
    assert_select "a[href='/admin/search']", "Find/Replace"
    assert_select "#results", 0
    assert_equal ALL.select { |name| name.end_with?("contents") || name == "page_title_fields" },
                 css_select("fieldset input[checked]").map { _1["name"].delete_prefix("include_") }
  end

  test "finding shows what matches and where" do
    admin_sign_in
    find "Old Name", *contents
    assert_equal({ key(@home) => "body", key(@about) => "body (2), Description", key(@css) => "body",
                   key(@layout) => "content", key(@snippet) => "content" }, found)
    assert_select "tr##{key(@about)} a[href=?]", "/admin/pages/#{@about.id}/edit"
    assert_select "tr##{key(@css)} a[href=?]", "/admin/styles/#{@css.id}/edit"
    assert_select "tr##{key(@layout)} a[href=?]", "/admin/layouts/#{@layout.id}/edit"
    assert_select "tr##{key(@snippet)} a[href=?]", "/admin/snippets/#{@snippet.id}/edit"
    find "old name", *contents
    assert_equal [key(@about)], found.keys
    find "old name", "page_part_contents", case_insensitive: "on"
    assert_equal "body (3)", found[key(@about)]
    find "Old Name", "layout_names"
    assert_select "p.empty", "No results for “Old Name”."
    find "sidebar", "page_part_names"
    assert_equal({ key(@about) => "sidebar" }, found)
  end

  test "what's typed is found as it is, unless it's a regular expression" do
    admin_sign_in
    find "50%", "page_part_contents"
    assert_equal [key(@about)], found.keys
    find "5%f", "page_part_contents"
    assert_empty found
    find "(a.b)", "page_part_contents"
    assert_equal [key(@about)], found.keys
    find "\\(a\\Wb\\)", "page_part_contents", regex_mode: "on", case_insensitive: "on"
    assert_equal [key(@about)], found.keys
  end

  test "replacing in the chosen results only" do
    admin_sign_in
    replace "Old Name", "New \\1 & <b>", [@about, @layout, @snippet], *contents
    assert_redirected_to(/\A[^?]+\/admin\/search\?/)
    follow_redirect!
    assert_includes css_select("#error, #notice, .flash, body").text, "Replaced 5 matches in 3 items."
    assert_equal "The New \\1 & <b> began. old name, New \\1 & <b>.", body(@about)
    assert_equal "About New \\1 & <b>", @about.fields.reload.sole.content
    assert_equal "<title>New \\1 & <b></title>", @layout.reload.content
    assert_equal "New \\1 & <b> 2026", @snippet.reload.content
    assert_equal "Welcome to the Old Name site", body(@home)
    assert_equal [key(@home), key(@css)].sort, found.keys.sort, "what's left is listed again"
  end

  test "replacing marks the page as changed, for anyone who has it open" do
    admin_sign_in
    assert_changes(-> { @about.reload.lock_version }) { replace("Old Name", "New", [@about], *contents) }
    assert_equal User.find_by!(login: "admin").id, @about.reload.updated_by_id
  end

  test "a regular expression's replacement can use what it matched, and can be blank" do
    admin_sign_in
    replace "(Old) (Name)", "\\2 \\1", [@home], "page_part_contents", regex_mode: "on"
    assert_equal "Welcome to the Name Old site", body(@home)
    replace " site", "", [@home], "page_part_contents"
    assert_equal "Welcome to the Name Old", body(@home)
  end

  test "a match in a slug is marked, but never the home page's" do
    admin_sign_in
    find "about", "page_title_fields"
    assert_equal({ key(@about) => "slug" }, found)
    assert_select "p.warning", /Pages marked with !/
    replace "about", "who-we-are", [@about], "page_title_fields"
    assert_equal ["About", "who-we-are"], [@about.reload.title, @about.slug]
    find "/", "page_title_fields"
    assert_empty found
  end

  test "nothing is replaced if one item can't be saved" do
    admin_sign_in
    replace "a", "a b", [@about, @plain], "page_title_fields", case_insensitive: "on"
    assert_response :unprocessable_entity
    assert_includes response.body, "Nothing was replaced, as “"
    assert_equal %w[about plain], [@about.reload.slug, @plain.reload.slug]
    assert_select "tr##{key(@about)} input[checked]"
  end

  test "nothing chosen, a broken expression and a slow one" do
    admin_sign_in
    replace "Old Name", "New", [], *contents
    follow_redirect!
    assert_includes response.body, "Nothing was replaced. Tick the results to replace first."
    find "(", "page_part_contents", regex_mode: "on"
    assert_response :unprocessable_entity
    assert_includes response.body, "That regular expression doesn&#39;t work"
    @plain.parts.first.update!(content: "a" * 40 + "!")
    find "^(a|a)*\\1$", "page_part_contents", regex_mode: "on"
    assert_response :unprocessable_entity
    assert_includes response.body, "takes too long"
  end

  test "a plain address never replaces" do
    admin_sign_in
    find "Old Name", *contents, replace: "New", doReplace: "1", results: [key(@home)], "page_#{@home.id}": "on"
    assert_equal "Welcome to the Old Name site", body(@home)
  end

  test "text is shown as typed" do
    admin_sign_in
    find "<i>x</i>", *contents
    assert_no_match "<i>x</i>", response.body
  end
end

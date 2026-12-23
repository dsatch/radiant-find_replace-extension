module RadiantFindReplace
  module ResultsHelper
    SHEETS = { "StylesheetPage" => ["stylesheet", :edit_admin_style_path], "JavascriptPage" => ["javascript", :edit_admin_script_path] }.freeze

    def result_link(result)
      record = result.record
      icon, path = result.kind == "page" ? SHEETS.fetch(record.class_name, ["page", :edit_admin_page_path]) : [result.kind, :"edit_admin_#{result.kind}_path"]
      path = :edit_admin_page_path if result.kind == "page" && !respond_to?(path)
      name = result.kind == "page" ? record.path : record.name
      link_to safe_join([image(icon, class: "icon", alt: "", title: result.kind == "page" ? record.class.name : result.kind.capitalize), " ", name]),
              public_send(path, record)
    end

    # Such as "body (2), title".
    def match_places(result)
      result.matches.map { |place, count| count > 1 ? "#{place} (#{count})" : place }.join(", ")
    end
  end
end

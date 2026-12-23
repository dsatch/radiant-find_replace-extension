require "radiant/extension"

module RadiantFindReplace
  # Find and replace as a Radiant extension (Rails engine), under Content,
  # for administrators and designers.
  class Engine < Rails::Engine
    include Radiant::Extension

    extension_name "Find and Replace"
    description    "Finds text in pages, layouts and snippets, and replaces it in the ones you choose."
    version        RadiantFindReplace::VERSION
    url            "https://github.com/dsatch/radiant-find_replace-extension"

    nav "Content" do |tab|
      tab.add_item "Find/Replace", "/admin/search", after: "Pages"
    end

    # The old address, ahead of Radiant's last route, which takes every one.
    initializer "radiant_find_replace.routes" do |app|
      app.routes.prepend do
        get  "admin/search", to: "radiant_find_replace/admin/searches#show", as: :admin_search
        post "admin/search", to: "radiant_find_replace/admin/searches#replace"
      end
    end
  end
end

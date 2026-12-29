require_relative "lib/radiant_find_replace/version"

Gem::Specification.new do |spec|
  spec.name        = "radiant_find_replace"
  spec.version     = RadiantFindReplace::VERSION
  spec.authors     = [ "Benny Degezelle", "Dean Satchell" ]
  spec.license     = "MIT"
  spec.homepage    = "https://github.com/dsatch/radiant-find_replace-extension"
  spec.summary     = "Find and replace text across a Radiant CMS site"
  spec.description = "Radiant CMS extension to find text in pages, layouts and snippets, and replace it in the ones you choose."

  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage

  spec.add_dependency "radiant"

  spec.files = Dir.chdir(File.expand_path(__dir__)) do
    Dir["{app,config,db}/**/*", "lib/**/*", "LICENSE", "README.md"]
  end
end

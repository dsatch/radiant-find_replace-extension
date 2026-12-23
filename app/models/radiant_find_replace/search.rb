module RadiantFindReplace
  # A search of the site's pages, layouts and snippets, and the replacing of
  # what it finds. Finding and replacing use the same pattern, so what's
  # replaced is what was shown. (The old extension found with the database's
  # patterns and replaced with Ruby's, which differ.)
  class Search
    # What can be searched: each is a set of columns of one kind of record.
    Place = Struct.new(:name, :kind, :columns, :association, :default, keyword_init: true)
    PLACES = [
      Place.new(name: "page_title_fields", kind: "page", columns: %w[title slug breadcrumb], default: true),
      Place.new(name: "page_part_names", kind: "page", columns: %w[name], association: :parts),
      Place.new(name: "page_part_contents", kind: "page", columns: %w[content], association: :parts, default: true),
      Place.new(name: "page_field_names", kind: "page", columns: %w[name], association: :fields),
      Place.new(name: "page_field_contents", kind: "page", columns: %w[content], association: :fields, default: true),
      Place.new(name: "layout_names", kind: "layout", columns: %w[name]),
      Place.new(name: "layout_contents", kind: "layout", columns: %w[content], default: true),
      Place.new(name: "snippet_names", kind: "snippet", columns: %w[name]),
      Place.new(name: "snippet_contents", kind: "snippet", columns: %w[content], default: true)
    ].freeze

    # A record with matches: how many there are in each place, such as
    # ["body", 2], and whether its address would change.
    Result = Struct.new(:kind, :record, :matches, :slug, keyword_init: true) do
      def key = "#{kind}_#{record.id}"
      def count = matches.sum(&:last)
    end

    # Seconds a pattern may take on one text, as a badly made one could
    # otherwise keep the site busy for hours.
    TIMEOUT = 2

    # Snippets are an extension of their own.
    def self.places
      PLACES.select { |place| place.kind != "snippet" || defined?(::Snippet) }
    end

    attr_reader :query, :places, :regex, :ignore_case

    def initialize(query:, places:, regex: false, ignore_case: false)
      @query, @regex, @ignore_case = query.to_s, regex, ignore_case
      @places = self.class.places.select { places.include?(_1.name) }
    end

    # Raises RegexpError for a regular expression that isn't one.
    def pattern
      @pattern ||= Regexp.new(regex ? query : Regexp.escape(query), ignore_case ? Regexp::IGNORECASE : 0, timeout: TIMEOUT)
    end

    # Pages by address, then layouts and snippets by name.
    def results
      return [] if query.empty?

      kinds = places.group_by(&:kind)
      %w[page layout snippet].flat_map { |kind| kinds[kind] ? find(kind, kinds[kind]) : [] }
    end

    # Replaces every match in the results with these keys, or none if one of
    # them can't be saved. Gives the results replaced.
    def replace(keys, with:, user: nil)
      chosen = results.select { keys.include?(_1.key) }
      ::ActiveRecord::Base.transaction { chosen.each { replace_in(_1, with.to_s, user) } }
      chosen
    end

    private

    def find(kind, places)
      records(kind, places).filter_map do |record|
        texts = texts(record, places)
        matches = texts.map { |owner, column, label| [label, owner[column].to_s.scan(pattern).size] }.reject { _1.last.zero? }
        next if matches.empty?

        slug = texts.any? { |owner, column, _| column == "slug" && owner.slug.match?(pattern) }
        Result.new(kind:, record:, matches:, slug:)
      end.sort_by { |result| kind == "page" ? result.record.path.to_s : result.record.name.to_s }
    end

    def records(kind, places)
      return kind.camelize.constantize.all if kind != "page"

      associations = places.filter_map(&:association).uniq
      associations.empty? ? ::Page.all : ::Page.includes(associations)
    end

    # [record, column, what to call it] for each text searched.
    def texts(record, places)
      places.flat_map do |place|
        owners = place.association ? record.public_send(place.association) : [record]
        owners.flat_map do |owner|
          columns = place.columns
          columns -= ["slug"] if record.is_a?(::Page) && record.parent_id.nil? # the home page's is always /
          columns.map { |column| [owner, column, place.association ? owner.name : I18n.t(column, scope: "radiant_find_replace.columns")] }
        end
      end
    end

    def replace_in(result, with, user)
      record = result.record
      texts(record, places.select { _1.kind == result.kind }).each do |owner, column, _|
        text = owner[column]
        next unless text.is_a?(String) && text.match?(pattern)

        # Only a regular expression's replacement has \1 and the like.
        owner[column] = regex ? text.gsub(pattern, with) : text.gsub(pattern) { with }
        owner.save! unless owner.equal?(record)
      end
      # Always saved, so it's marked as changed, and by whom, and anyone who
      # has it open is told so when they save.
      record.assign_attributes(updated_at: Time.current, updated_by: user)
      record.save!
    end
  end
end
